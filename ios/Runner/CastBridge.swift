import Flutter
import GoogleCast

final class CastBridge: NSObject, GCKDiscoveryManagerListener, GCKSessionManagerListener {
  private let channel: FlutterMethodChannel
  private var discovering = false
  private var next: GCKDevice?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/cast", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result) ?? result(FlutterMethodNotImplemented)
    }
  }

  private var context: GCKCastContext? {
    GCKCastContext.isSharedInstanceInitialized() ? GCKCastContext.sharedInstance() : nil
  }

  private func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "start":
      start()
      result(true)
    case "stop":
      stop()
      result(nil)
    case "state":
      result(state())
    case "connect":
      result(connect(args?["id"] as? String ?? ""))
    case "disconnect":
      next = nil
      context?.sessionManager.endSessionAndStopCasting(true)
      sendState()
      result(nil)
    case "load":
      result(load(args))
    case "pause":
      context?.sessionManager.currentCastSession?.remoteMediaClient?.pause()
      result(nil)
    case "play":
      context?.sessionManager.currentCastSession?.remoteMediaClient?.play()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func prepare() -> GCKCastContext {
    if let context = context { return context }
    let options = GCKCastOptions(
      discoveryCriteria: GCKDiscoveryCriteria(
        applicationID: kGCKDefaultMediaReceiverApplicationID))
    options.disableDiscoveryAutostart = true
    options.startDiscoveryAfterFirstTapOnCastButton = false
    options.stopReceiverApplicationWhenEndingSession = true
    options.physicalVolumeButtonsWillControlDeviceVolume = true
    options.disableAnalyticsLogging = true
    GCKCastContext.setSharedInstanceWith(options)
    NotificationCenter.default.addObserver(
      forName: .gckCastStateDidChange, object: nil, queue: .main
    ) { [weak self] _ in self?.stateChanged() }
    let context = GCKCastContext.sharedInstance()
    context.sessionManager.add(self)
    return context
  }

  private func start() {
    let discovery = prepare().discoveryManager
    if !discovering {
      discovering = true
      discovery.passiveScan = false
      discovery.add(self)
      discovery.startDiscovery()
    }
    sendDevices()
    sendState()
  }

  private func stop() {
    guard discovering, let discovery = context?.discoveryManager else { return }
    discovering = false
    discovery.remove(self)
    discovery.stopDiscovery()
  }

  func didUpdateDeviceList() {
    sendDevices()
  }

  private func sendDevices() {
    guard let discovery = context?.discoveryManager else { return }
    let devices = (0..<discovery.deviceCount).map { discovery.device(at: $0) }
    channel.invokeMethod(
      "devices",
      arguments: devices.map {
        ["id": $0.uniqueID, "name": $0.friendlyName ?? $0.modelName ?? "Chromecast"]
      })
  }

  private func connect(_ id: String) -> Bool {
    guard let context = context, let device = context.discoveryManager.device(withUniqueID: id)
    else { return false }
    if context.sessionManager.currentSession != nil {
      next = device
      return context.sessionManager.endSessionAndStopCasting(true)
    }
    return context.sessionManager.startSession(with: device)
  }

  func sessionManager(
    _ sessionManager: GCKSessionManager, didEnd session: GCKSession, withError error: Error?
  ) {
    DispatchQueue.main.async { [weak self] in self?.stateChanged() }
  }

  private func stateChanged() {
    if let device = next, let sessions = context?.sessionManager, sessions.currentSession == nil {
      next = nil
      sessions.startSession(with: device)
    }
    sendState()
  }

  private func state() -> [String: Any] {
    let session = context?.sessionManager.currentSession
    let device = session?.device
    let suspended = session.map { $0.connectionState != .disconnecting } ?? false
    let name: String
    switch context?.castState {
    case _ where next != nil: name = "connecting"
    case .connected: name = "connected"
    case .connecting: name = "connecting"
    default: name = suspended ? "connecting" : "disconnected"
    }
    return [
      "state": name,
      "device": device?.friendlyName ?? NSNull(),
      "deviceId": device?.uniqueID ?? NSNull(),
    ]
  }

  private func sendState() {
    channel.invokeMethod("state", arguments: state())
  }

  private func load(_ args: [String: Any]?) -> Bool {
    guard let url = (args?["url"] as? String).flatMap(URL.init(string:)),
      let client = context?.sessionManager.currentCastSession?.remoteMediaClient
    else { return false }
    let live = args?["live"] as? Bool ?? true
    let metadata = GCKMediaMetadata(metadataType: .movie)
    if let title = args?["title"] as? String {
      metadata.setString(title, forKey: kGCKMetadataKeyTitle)
    }
    if let subtitle = args?["subtitle"] as? String {
      metadata.setString(subtitle, forKey: kGCKMetadataKeySubtitle)
    }
    if let image = (args?["imageUrl"] as? String).flatMap(URL.init(string:)) {
      metadata.addImage(GCKImage(url: image, width: 480, height: 270))
    }
    let media = GCKMediaInformationBuilder(contentURL: url)
    media.contentType = "application/x-mpegURL"
    media.streamType = live ? .live : .buffered
    media.metadata = metadata
    let request = GCKMediaLoadRequestDataBuilder()
    request.mediaInformation = media.build()
    request.autoplay = true
    if !live {
      request.startTime = ((args?["startMs"] as? NSNumber)?.doubleValue ?? 0) / 1000
    }
    client.loadMedia(with: request.build())
    return true
  }
}
