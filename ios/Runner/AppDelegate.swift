import AVFoundation
import Flutter
import UIKit
import UserNotifications
import workmanager_apple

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
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: "onset.goLive", earliestBeginInSeconds: 900)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.applicationRegistrar
    let messenger = registrar.messenger()
    let pip = PipBridge(messenger: messenger)
    let manager = IvsPlayerManager(messenger: messenger, pip: pip)
    let clips = ClipPlayerManager(messenger: messenger, pip: pip)
    registrar.register(IvsViewFactory(manager: manager), withId: "onset/ivs-view")
    registrar.register(clips, withId: "onset/clip-view")
    notificationSettings.attach(messenger: messenger)
    bridges = [
      manager,
      clips,
      AudioFocusBridge(messenger: messenger),
      BackgroundAudioBridge(messenger: messenger),
      CastBridge(messenger: messenger),
      DownloadsBridge(messenger: messenger),
      LaunchBridge(messenger: messenger),
      LocaleBridge(messenger: messenger),
      NetworkBridge(messenger: messenger),
      ScreenLevelsBridge(messenger: messenger),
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
