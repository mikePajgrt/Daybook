import Foundation
import OSLog
import UserNotifications

/// Where the system hands Daybook's alerts (spec 6.2). In the foreground an alert shows as a banner (and stays in
/// the list, with its sound). A tap opens the occurrence through the widgets' path: `AppModel.open(_ link:)` opens its
/// detail when it is still there and shown, otherwise only its day, so an alert planned before a change never opens a
/// hidden or deleted event. Set as the centre's delegate in `DaybookApp.init`, before launching ends, so a tap that
/// launches the app arrives. Not in demo mode.
final class AlertDelivery: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = AlertDelivery()

    @MainActor private weak var model: AppModel?

    @MainActor
    func attach(_ model: AppModel) {
        self.model = model
        UNUserNotificationCenter.current().delegate = self
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        AlertScheduler.log.notice("Alerts: presenting \(notification.request.identifier, privacy: .private) in the foreground")
        return [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              let url = AlertRequest.link(from: response.notification.request.content.userInfo) else { return }
        await MainActor.run { model?.openWhenReady(url: url) }
    }
}
