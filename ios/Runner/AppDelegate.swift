import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var ivs: IvsPlayerManager?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    if let registrar = registrar(forPlugin: "OnsetIvs") {
      let manager = IvsPlayerManager(messenger: registrar.messenger())
      registrar.register(IvsViewFactory(manager: manager), withId: "onset/ivs-view")
      ivs = manager
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
