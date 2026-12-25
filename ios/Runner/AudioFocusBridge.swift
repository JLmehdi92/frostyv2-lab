import AVFoundation
import Flutter

final class AudioFocusBridge {
  private static let headphones: Set<AVAudioSession.Port> = [
    .headphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .usbAudio, .carAudio,
  ]

  private let channel: FlutterMethodChannel
  private var held = false
  private var refused = false

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/audio-focus", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "request":
        self?.held = true
        result(self?.take() ?? true)
      case "abandon":
        self?.held = false
        result(nil)
      case "headphonesConnected":
        result(AudioFocusBridge.usesHeadphones(AVAudioSession.sharedInstance().currentRoute))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    let center = NotificationCenter.default
    center.addObserver(
      forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
    ) { [weak self] note in self?.interrupted(note.userInfo) }
    center.addObserver(
      forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
    ) { [weak self] note in self?.routeChanged(note.userInfo) }
  }

  private func take() -> Bool {
    refused = (try? AVAudioSession.sharedInstance().setActive(true)) == nil
    if refused {
      DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.retry() }
    }
    return !refused
  }

  private func retry() {
    if held, refused, take() { send("gain") }
  }

  private static func usesHeadphones(_ route: AVAudioSessionRouteDescription) -> Bool {
    route.outputs.contains { headphones.contains($0.portType) }
  }

  private func interrupted(_ info: [AnyHashable: Any]?) {
    guard let raw = info?[AVAudioSessionInterruptionTypeKey] as? UInt,
      let type = AVAudioSession.InterruptionType(rawValue: raw)
    else { return }
    if type == .began {
      send("lossTransient")
      return
    }
    let options = AVAudioSession.InterruptionOptions(
      rawValue: info?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
    if options.contains(.shouldResume) {
      try? AVAudioSession.sharedInstance().setActive(true)
      send("gain")
    } else {
      send("loss")
    }
  }

  private func routeChanged(_ info: [AnyHashable: Any]?) {
    guard let raw = info?[AVAudioSessionRouteChangeReasonKey] as? UInt,
      AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable,
      let previous = info?[AVAudioSessionRouteChangePreviousRouteKey]
        as? AVAudioSessionRouteDescription,
      AudioFocusBridge.usesHeadphones(previous)
    else { return }
    send("noisy")
  }

  private func send(_ state: String) {
    if held { channel.invokeMethod("change", arguments: ["state": state]) }
  }
}
