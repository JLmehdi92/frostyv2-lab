import Flutter
import WebKit

final class TwitchCookies {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/cookies", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "getCookie":
        let url = (call.arguments as? [String: Any])?["url"] as? String
        guard let host = TwitchCookies.twitchHost(url) else {
          result(
            FlutterError(
              code: "bad_args", message: "a https twitch.tv url is required", details: nil))
          return
        }
        TwitchCookies.read(for: host, result)
      case "clearCookies":
        WKWebsiteDataStore.default().removeData(
          ofTypes: [WKWebsiteDataTypeCookies], modifiedSince: .distantPast
        ) { result(nil) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func twitchHost(_ url: String?) -> String? {
    guard let url = url.flatMap(URLComponents.init(string:)), url.scheme == "https",
      let host = url.host, host == "twitch.tv" || host.hasSuffix(".twitch.tv")
    else { return nil }
    return host
  }

  private static func read(for host: String, _ result: @escaping FlutterResult) {
    WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
      let pairs =
        cookies
        .filter { cookie in
          cookie.domain.hasPrefix(".")
            ? ".\(host)".hasSuffix(cookie.domain)
            : host == cookie.domain
        }
        .map { "\($0.name)=\($0.value)" }
      result(pairs.isEmpty ? nil : pairs.joined(separator: "; "))
    }
  }
}
