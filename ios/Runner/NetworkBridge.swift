import Flutter
import Network

final class NetworkBridge: NSObject, FlutterStreamHandler {
  private let channel: FlutterMethodChannel
  private let events: FlutterEventChannel
  private let monitor = NWPathMonitor()
  private var sink: FlutterEventSink?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/network", binaryMessenger: messenger)
    events = FlutterEventChannel(name: "onset/network/metered", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      result(call.method == "isMetered" ? self?.metered : FlutterMethodNotImplemented)
    }
    events.setStreamHandler(self)
    monitor.pathUpdateHandler = { [weak self] _ in self?.send() }
    monitor.start(queue: .main)
  }

  private var metered: Bool? {
    let path = monitor.currentPath
    return path.status == .satisfied ? path.isExpensive || path.isConstrained : nil
  }

  private func send() {
    sink?(metered)
  }

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    sink = events
    send()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}
