import Flutter
import UIKit
import UserNotifications

class SceneDelegate: FlutterSceneDelegate {
  // MUST stay in sync with FrostTap._dartKey ('crun_launch_link') on the
  // Dart side — the `flutter.` prefix is how SharedPreferences namespaces
  // its keys inside NSUserDefaults.
  static let coldTapKey = "flutter.crun_launch_link"

  private static let candidateKeys = [
    "deep_link", "target", "url", "deeplink", "link",
  ]
  private static let containerKeys = ["payload", "data"]

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)

    guard
      let response = connectionOptions.notificationResponse,
      let destination = Self.destination(
        inside: response.notification.request.content.userInfo
      )
    else { return }

    let defaults = UserDefaults.standard
    defaults.set(destination, forKey: Self.coldTapKey)
    defaults.synchronize()

    #if DEBUG
    NSLog("[CRUN.FROST] captured cold-start notification destination")
    #endif
  }

  private static func destination(
    inside payload: [AnyHashable: Any]
  ) -> String? {
    if let direct = firstNonEmpty(in: payload) { return direct }

    for container in containerKeys {
      if let nested = payload[container] as? [AnyHashable: Any],
         let value = firstNonEmpty(in: nested) {
        return value
      }
    }
    return nil
  }

  private static func firstNonEmpty(
    in dictionary: [AnyHashable: Any]
  ) -> String? {
    for key in candidateKeys {
      guard let value = dictionary[key] as? String else { continue }
      let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
      if !trimmed.isEmpty { return trimmed }
    }
    return nil
  }
}
