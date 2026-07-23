import UserNotifications

#if canImport(FirebaseMessaging)
import FirebaseMessaging
#endif

/// Rich-media notification service extension. Lets iOS attach images to a push
/// while the app is backgrounded/killed by handing the mutable content to
/// Firebase Messaging for population.
final class NotificationService: UNNotificationServiceExtension {
  private var deliver: ((UNNotificationContent) -> Void)?
  private var draft: UNMutableNotificationContent?

  override func didReceive(
    _ request: UNNotificationRequest,
    withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
  ) {
    deliver = contentHandler
    draft = request.content.mutableCopy() as? UNMutableNotificationContent

    guard let draft else {
      contentHandler(request.content)
      return
    }

    #if canImport(FirebaseMessaging)
    Messaging.serviceExtension().populateNotificationContent(
      draft,
      withContentHandler: contentHandler
    )
    #else
    contentHandler(draft)
    #endif
  }

  override func serviceExtensionTimeWillExpire() {
    guard let deliver, let draft else { return }
    deliver(draft)
  }
}
