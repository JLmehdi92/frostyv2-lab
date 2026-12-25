import Flutter
import UIKit

final class SceneDelegate: FlutterSceneDelegate {
  static var fromLauncher = true

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    SceneDelegate.fromLauncher =
      connectionOptions.notificationResponse == nil && connectionOptions.urlContexts.isEmpty
      && connectionOptions.userActivities.isEmpty
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }
}

final class LaunchBridge {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/launch", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "info" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result([
        "coldStart": true,
        "nativeTile": false,
        "fromLauncher": SceneDelegate.fromLauncher,
      ])
    }
  }
}
