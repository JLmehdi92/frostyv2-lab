import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let notificationSettings = NotificationSettingsBridge()
  private var bridges: [AnyObject] = []

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.applicationRegistrar
    let messenger = registrar.messenger()
    let manager = IvsPlayerManager(messenger: messenger)
    registrar.register(IvsViewFactory(manager: manager), withId: "onset/ivs-view")
    notificationSettings.attach(messenger: messenger)
    bridges = [
      manager,
      AudioFocusBridge(messenger: messenger),
      BackgroundAudioBridge(messenger: messenger),
      LocaleBridge(messenger: messenger),
      NetworkBridge(messenger: messenger),
      TwitchCookies(messenger: messenger),
    ]
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    openSettingsFor notification: UNNotification?
  ) {
    notificationSettings.open()
  }
}
