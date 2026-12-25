import Flutter

final class LocaleBridge {
  private static let key = "AppleLanguages"
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "onset/locale", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "set":
        let tag = call.arguments as? String ?? ""
        if tag.isEmpty {
          UserDefaults.standard.removeObject(forKey: LocaleBridge.key)
        } else {
          UserDefaults.standard.set([tag], forKey: LocaleBridge.key)
        }
        result(nil)
      case "get":
        result(LocaleBridge.languages(kCFPreferencesCurrentApplication).first ?? "")
      case "systemLocales":
        result(LocaleBridge.languages(kCFPreferencesAnyApplication).joined(separator: ","))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func languages(_ application: CFString) -> [String] {
    CFPreferencesCopyValue(
      key as CFString, application, kCFPreferencesCurrentUser, kCFPreferencesAnyHost
    ) as? [String] ?? []
  }
}
