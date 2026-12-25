import AVFoundation
import Flutter
import UIKit

final class ClipPlayer: NSObject {
  let player = AVPlayer()
  private let channel: FlutterMethodChannel
  private let onChange: () -> Void
  private weak var view: ClipVideoView?
  private var fill = false
  private var looping = false
  private var rate: Float = 1
  private var watchers: [NSKeyValueObservation] = []
  private var itemWatcher: NSKeyValueObservation?
  private var ending: NSObjectProtocol?
  private var ticker: Any?

  init(channel: FlutterMethodChannel, onChange: @escaping () -> Void) {
    self.channel = channel
    self.onChange = onChange
    super.init()
    player.preventsDisplaySleepDuringVideoPlayback = false
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result) ?? result(FlutterMethodNotImplemented)
    }
    watchers = [
      player.observe(\.timeControlStatus) { [weak self] _, _ in
        DispatchQueue.main.async { self?.sendState() }
      }
    ]
    ticker = player.addPeriodicTimeObserver(
      forInterval: CMTime(value: 1, timescale: 5), queue: .main
    ) { [weak self] time in self?.tick(time) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "open":
      open(
        args?["url"] as? String ?? "",
        startMs: (args?["startMs"] as? NSNumber)?.int64Value ?? 0,
        play: args?["play"] as? Bool ?? true
      )
    case "play":
      player.rate = rate
    case "pause":
      player.pause()
    case "seek":
      seek((args?["ms"] as? NSNumber)?.int64Value ?? 0)
    case "setRate":
      rate = (args?["rate"] as? NSNumber)?.floatValue ?? 1
      if #available(iOS 16.0, *) { player.defaultRate = rate }
      if player.timeControlStatus != .paused { player.rate = rate }
    case "setVolume":
      player.volume = (args?["volume"] as? NSNumber)?.floatValue ?? 1
      onChange()
    case "setLooping":
      looping = args?["looping"] as? Bool ?? false
      player.actionAtItemEnd = looping ? .none : .pause
    case "setFill":
      fill = args?["fill"] as? Bool ?? false
      view?.fill(fill)
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    result(nil)
  }

  func show(on view: ClipVideoView) {
    self.view = view
    view.fill(fill)
    view.show(player)
  }

  private func open(_ address: String, startMs: Int64, play: Bool) {
    guard let url = URL(string: address) else {
      send("error", "address")
      return
    }
    let item = AVPlayerItem(url: url)
    if startMs > 0 {
      item.seek(
        to: CMTime(value: startMs, timescale: 1000),
        toleranceBefore: .zero, toleranceAfter: .zero, completionHandler: nil)
    }
    itemWatcher = item.observe(\.status) { [weak self] item, _ in
      DispatchQueue.main.async { self?.itemChanged(item) }
    }
    if let ending = ending { NotificationCenter.default.removeObserver(ending) }
    ending = NotificationCenter.default.addObserver(
      forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
    ) { [weak self] _ in self?.ended() }
    player.replaceCurrentItem(with: item)
    if play {
      player.rate = rate
    } else {
      player.pause()
    }
    sendState()
  }

  private func itemChanged(_ item: AVPlayerItem) {
    guard item === player.currentItem else { return }
    if item.status == .failed {
      let error = item.error as NSError?
      send("error", "\(error?.domain ?? "") \(error?.code ?? 0)")
    } else if item.status == .readyToPlay {
      send("duration", millis(item.duration))
    }
  }

  private func seek(_ ms: Int64) {
    player.seek(
      to: CMTime(value: max(ms, 0), timescale: 1000),
      toleranceBefore: .zero, toleranceAfter: .zero)
  }

  private func ended() {
    if looping {
      seek(0)
    } else {
      send("completed", true)
    }
  }

  private func sendState() {
    let status = player.timeControlStatus
    send("playing", status != .paused)
    send("buffering", status == .waitingToPlayAtSpecifiedRate)
    onChange()
  }

  private func tick(_ time: CMTime) {
    guard let position = millis(time) else { return }
    send("position", position)
    let ranges = player.currentItem?.loadedTimeRanges.map { $0.timeRangeValue } ?? []
    let current = ranges.first { $0.start <= time && time <= $0.end }
    send("buffer", current.flatMap { millis($0.end) } ?? position)
  }

  func pictureInPicture(_ active: Bool) {
    send("pip", active)
  }

  private func send(_ type: String, _ value: Any?) {
    channel.invokeMethod("onEvent", arguments: ["type": type, "value": value ?? NSNull()])
  }

  func dispose() {
    channel.setMethodCallHandler(nil)
    watchers = []
    itemWatcher = nil
    if let ending = ending { NotificationCenter.default.removeObserver(ending) }
    if let ticker = ticker { player.removeTimeObserver(ticker) }
    ticker = nil
    player.replaceCurrentItem(with: nil)
  }
}

final class ClipVideoView: PipVideoView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }

  func show(_ player: AVPlayer) {
    (layer as? AVPlayerLayer)?.player = player
  }

  func fill(_ fill: Bool) {
    (layer as? AVPlayerLayer)?.videoGravity = fill ? .resizeAspectFill : .resizeAspect
  }
}

final class ClipPlatformView: NSObject, FlutterPlatformView {
  private let video: ClipVideoView

  init(_ video: ClipVideoView) {
    self.video = video
    super.init()
  }

  func view() -> UIView {
    video
  }
}

final class ClipPlayerManager: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  private let channel: FlutterMethodChannel
  private let pip: PipBridge
  private var players: [Int64: ClipPlayer] = [:]
  private var nextId: Int64 = 1

  init(messenger: FlutterBinaryMessenger, pip: PipBridge) {
    self.messenger = messenger
    self.pip = pip
    channel = FlutterMethodChannel(name: "onset/clip-player-manager", binaryMessenger: messenger)
    super.init()
    pip.listeners.append { [weak self] player, active in
      self?.players.values.first { $0.player === player }?.pictureInPicture(active)
    }
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result) ?? result(FlutterMethodNotImplemented)
    }
  }

  private func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
    switch call.method {
    case "create":
      let id = nextId
      nextId += 1
      players[id] = ClipPlayer(
        channel: FlutterMethodChannel(name: "onset/clip-player/\(id)", binaryMessenger: messenger),
        onChange: { [weak self] in self?.pip.followFrontLayer() }
      )
      result(id)
    case "dispose":
      let id = ((call.arguments as? [String: Any])?["id"] as? NSNumber)?.int64Value ?? -1
      if let clip = players.removeValue(forKey: id) {
        pip.closed(clip.player)
        clip.dispose()
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let id = ((args as? [String: Any])?["id"] as? NSNumber)?.int64Value ?? -1
    let video = ClipVideoView(pip: pip)
    players[id]?.show(on: video)
    return ClipPlatformView(video)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}
