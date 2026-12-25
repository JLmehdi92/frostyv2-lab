import Flutter
import MediaPlayer

final class BackgroundAudioBridge {
  private let channel: FlutterMethodChannel
  private var playing = false
  private var targets: [(MPRemoteCommand, Any)] = []

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/background-audio", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "show":
        self?.show(call.arguments as? [String: Any] ?? [:])
      case "hide":
        self?.hide()
      case "labels":
        break
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      result(nil)
    }
  }

  private func show(_ args: [String: Any]) {
    playing = args["playing"] as? Bool ?? false
    MPNowPlayingInfoCenter.default().nowPlayingInfo = [
      MPMediaItemPropertyTitle: args["title"] as? String ?? "",
      MPMediaItemPropertyArtist: args["subtitle"] as? String ?? "",
      MPNowPlayingInfoPropertyIsLiveStream: args["live"] as? Bool ?? true,
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
    if targets.isEmpty { listen() }
  }

  private func listen() {
    let center = MPRemoteCommandCenter.shared()
    let actions: [(MPRemoteCommand, () -> String)] = [
      (center.playCommand, { "play" }),
      (center.pauseCommand, { "pause" }),
      (center.stopCommand, { "stop" }),
      (center.togglePlayPauseCommand, { [weak self] in self?.playing == true ? "pause" : "play" }),
    ]
    targets = actions.map { command, action in
      command.isEnabled = true
      let target = command.addTarget { [weak self] _ in
        self?.channel.invokeMethod("command", arguments: ["action": action()])
        return .success
      }
      return (command, target)
    }
  }

  private func hide() {
    for (command, target) in targets { command.removeTarget(target) }
    targets = []
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
  }
}
