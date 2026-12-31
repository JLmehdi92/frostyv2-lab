import Flutter
import UIKit

final class ScreenLevelsBridge {
  private let channel: FlutterMethodChannel
  private var original: CGFloat?
  private var wanted: CGFloat?
  private var observers: [NSObjectProtocol] = []

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/screen-levels", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "get":
        result(["volume": NSNull(), "brightness": self?.level ?? NSNull()] as [String: Any])
      case "setVolume":
        result(nil)
      case "setBrightness":
        if let value = call.arguments as? Double { self?.show(CGFloat(value)) }
        result(nil)
      case "releaseBrightness":
        self?.wanted = nil
        self?.restore()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    let center = NotificationCenter.default
    observers = [
      center.addObserver(
        forName: UIApplication.willResignActiveNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.restore() },
      center.addObserver(
        forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.resume() },
    ]
  }

  private var screen: UIScreen? {
    UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen }.first
  }

  private var level: Any? {
    screen.map { Double($0.brightness) }
  }

  private func show(_ value: CGFloat) {
    guard let screen = screen else { return }
    if original == nil { original = screen.brightness }
    wanted = min(max(value, 0), 1)
    screen.brightness = min(max(value, 0), 1)
  }

  private func restore() {
    guard let original = original else { return }
    screen?.brightness = original
    self.original = nil
  }

  private func resume() {
    if let wanted = wanted { show(wanted) }
  }
}
