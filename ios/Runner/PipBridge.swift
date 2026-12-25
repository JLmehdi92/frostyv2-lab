import AVKit
import AmazonIVSPlayer
import Flutter
import UIKit

final class PipBridge: NSObject, AVPictureInPictureControllerDelegate {
  var onChange: ((IVSPlayer, Bool) -> Void)?
  private let channel: FlutterMethodChannel
  private var layers: [IVSPlayerLayer] = []
  private var controller: AVPictureInPictureController?
  private var automatic = false

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "puntito.simple_pip_mode", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      result(self?.handle(call) ?? FlutterMethodNotImplemented)
    }
    NotificationCenter.default.addObserver(
      forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.controller?.stopPictureInPicture() }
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

  func appeared(_ layer: IVSPlayerLayer) {
    layers.removeAll { $0 === layer }
    layers.append(layer)
    if active, controller?.ivsPlayerLayer !== layer { controller?.stopPictureInPicture() }
    followFrontLayer()
  }

  func disappeared(_ layer: IVSPlayerLayer) {
    layers.removeAll { $0 === layer }
    followFrontLayer()
  }

  func closed(_ player: IVSPlayer) {
    layers.removeAll { $0.player === player }
    if controller?.ivsPlayerLayer?.player === player { controller?.stopPictureInPicture() }
    followFrontLayer()
  }

  func followFrontLayer() {
    let front = layers.last { $0.player?.muted == false } ?? layers.last
    guard !active, controller?.ivsPlayerLayer !== front else { return }
    controller = front.flatMap { AVPictureInPictureController(ivsPlayerLayer: $0) }
    controller?.delegate = self
    controller?.canStartPictureInPictureAutomaticallyFromInline = automatic
  }

  private func tell(_ controller: AVPictureInPictureController, _ active: Bool) {
    if let player = controller.ivsPlayerLayer?.player { onChange?(player, active) }
  }

  func pictureInPictureControllerWillStartPictureInPicture(
    _ pictureInPictureController: AVPictureInPictureController
  ) {
    tell(pictureInPictureController, true)
  }

  func pictureInPictureController(
    _ pictureInPictureController: AVPictureInPictureController,
    failedToStartPictureInPictureWithError error: Error
  ) {
    tell(pictureInPictureController, false)
  }

  func pictureInPictureControllerDidStopPictureInPicture(
    _ pictureInPictureController: AVPictureInPictureController
  ) {
    tell(pictureInPictureController, false)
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
