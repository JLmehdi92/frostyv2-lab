import Flutter

final class NotificationSettingsBridge {
  private var channel: FlutterMethodChannel?
  private var pending = false

  func attach(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "onset/notification-settings", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "consumeLaunch" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.pending ?? false)
      self?.pending = false
    }
  }

  func open() {
    pending = true
    channel?.invokeMethod("open", arguments: nil) { [weak self] answer in
      if answer as? NSObject !== FlutterMethodNotImplemented { self?.pending = false }
    }
  }
}
