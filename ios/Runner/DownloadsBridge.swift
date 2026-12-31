import Flutter
import UIKit

final class DownloadsBridge {
  private let channel: FlutterMethodChannel
  private var running = false
  private var observers: [NSObjectProtocol] = []
  private var task = UIBackgroundTaskIdentifier.invalid

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/downloads", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "start":
        self?.running = true
        self?.keepOutOfBackup()
      case "update":
        break
      case "stop":
        self?.running = false
        self?.endTask()
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      result(nil)
    }
    let center = NotificationCenter.default
    observers = [
      center.addObserver(
        forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.left() },
      center.addObserver(
        forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.endTask() },
    ]
  }

  private func keepOutOfBackup() {
    let support = FileManager.default.urls(
      for: .applicationSupportDirectory, in: .userDomainMask
    ).first
    guard var folder = support?.appendingPathComponent("vod_downloads", isDirectory: true) else {
      return
    }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? folder.setResourceValues(values)
  }

  private func left() {
    guard running, task == .invalid else { return }
    task = UIApplication.shared.beginBackgroundTask(withName: "onset.downloads") { [weak self] in
      self?.endTask()
    }
  }

  private func endTask() {
    guard task != .invalid else { return }
    UIApplication.shared.endBackgroundTask(task)
    task = .invalid
  }
}
