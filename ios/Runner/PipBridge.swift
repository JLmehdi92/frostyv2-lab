import AVKit
import AmazonIVSPlayer
import Flutter
import UIKit

protocol PipSource: CALayer {
  var pipPlayer: AnyObject? { get }
  var pipRunning: Bool { get }
  var pipAudible: Bool { get }
  func makePipController() -> AVPictureInPictureController?
}

extension IVSPlayerLayer: PipSource {
  var pipPlayer: AnyObject? { player }
  var pipRunning: Bool { player?.state == .playing || player?.state == .buffering }
  var pipAudible: Bool { player?.muted == false }
  func makePipController() -> AVPictureInPictureController? {
    AVPictureInPictureController(ivsPlayerLayer: self)
  }
}

extension AVPlayerLayer: PipSource {
  var pipPlayer: AnyObject? { player }
  var pipRunning: Bool { player.map { $0.timeControlStatus != .paused } ?? false }
  var pipAudible: Bool { player.map { $0.volume > 0 } ?? false }
  func makePipController() -> AVPictureInPictureController? {
    AVPictureInPictureController(playerLayer: self)
  }
}

class PipVideoView: UIView {
  private let pip: PipBridge

  init(pip: PipBridge) {
    self.pip = pip
    super.init(frame: .zero)
    backgroundColor = .black
  }

  required init?(coder: NSCoder) {
    nil
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    guard let video = layer as? PipSource else { return }
    if window == nil {
      pip.disappeared(video)
    } else {
      pip.appeared(video)
    }
  }
}

final class PipBridge: NSObject, AVPictureInPictureControllerDelegate {
  var listeners: [(AnyObject, Bool) -> Void] = []
  private let channel: FlutterMethodChannel
  private var layers: [PipSource] = []
  private var source: PipSource?
  private var controller: AVPictureInPictureController?
  private var automatic = false
  private var left = false

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "puntito.simple_pip_mode", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      result(self?.handle(call) ?? FlutterMethodNotImplemented)
    }
    let center = NotificationCenter.default
    center.addObserver(
      forName: UIScene.didEnterBackgroundNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.left = true }
    center.addObserver(
      forName: UIScene.didActivateNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.returned() }
  }

  private func returned() {
    guard left else { return }
    left = false
    controller?.stopPictureInPicture()
  }

  private var active: Bool {
    controller?.isPictureInPictureActive ?? false
  }

  private func handle(_ call: FlutterMethodCall) -> Bool? {
    switch call.method {
    case "isPipAvailable", "isAutoPipAvailable":
      return AVPictureInPictureController.isPictureInPictureSupported()
    case "isPipActivated":
      return active
    case "enterPipMode":
      if active {
        controller?.stopPictureInPicture()
      } else {
        controller?.startPictureInPicture()
      }
      return controller != nil
    case "setAutoPipMode":
      automatic = (call.arguments as? [String: Any])?["autoEnter"] as? Bool ?? false
      controller?.canStartPictureInPictureAutomaticallyFromInline = automatic
      return true
    case "setIsPlaying", "setPipLayout":
      return true
    default:
      return nil
    }
  }

  func appeared(_ layer: PipSource) {
    layers.removeAll { $0 === layer }
    layers.append(layer)
    if active, source !== layer { controller?.stopPictureInPicture() }
    followFrontLayer()
  }

  func disappeared(_ layer: PipSource) {
    layers.removeAll { $0 === layer }
    followFrontLayer()
  }

  func closed(_ player: AnyObject) {
    layers.removeAll { $0.pipPlayer === player }
    if source?.pipPlayer === player { controller?.stopPictureInPicture() }
    followFrontLayer()
  }

  func followFrontLayer() {
    let front =
      layers.last { $0.pipRunning && $0.pipAudible }
      ?? layers.last { $0.pipRunning }
      ?? layers.last { $0.pipAudible }
      ?? layers.last
    guard !active, source !== front else { return }
    source = front
    controller = front?.makePipController()
    controller?.delegate = self
    controller?.canStartPictureInPictureAutomaticallyFromInline = automatic
  }

  private func tell(_ active: Bool) {
    guard let player = source?.pipPlayer else { return }
    listeners.forEach { $0(player, active) }
  }

  func pictureInPictureControllerWillStartPictureInPicture(
    _ pictureInPictureController: AVPictureInPictureController
  ) {
    tell(true)
  }

  func pictureInPictureController(
    _ pictureInPictureController: AVPictureInPictureController,
    failedToStartPictureInPictureWithError error: Error
  ) {
    tell(false)
  }

  func pictureInPictureControllerDidStopPictureInPicture(
    _ pictureInPictureController: AVPictureInPictureController
  ) {
    tell(false)
    followFrontLayer()
  }

  func pictureInPictureController(
    _ pictureInPictureController: AVPictureInPictureController,
    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler:
      @escaping (Bool) -> Void
  ) {
    completionHandler(true)
  }
}
