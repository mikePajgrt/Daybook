import DaybookCore
import Foundation
import UserNotifications

/// Whether Daybook may post notifications on this device.
enum AlertPermission: Equatable, Sendable {
    case notAsked, allowed, refused
}

/// The system's notification centre as far as Daybook uses it. The scheduler and the settings talk to this, so the
/// demo can run the settings on a staged one that never reaches the system.
@MainActor
protocol AlertCenter: AnyObject {
    func permission() async -> AlertPermission
    /// Asks the user (the system's dialog) and returns the answer.
    func askPermission() async -> AlertPermission
    /// The pending requests, as `AlertChanges` compares them.
    func scheduled() async -> [AlertStamp]
    func add(_ request: UNNotificationRequest) async throws
    func remove(_ ids: [String])
    /// DEBUG probe only (`-debug-alerts-log`): one line per pending request and the delivered identifiers.
    func describe() async -> [String]
}

@MainActor
final class SystemAlertCenter: AlertCenter {
    private let center = UNUserNotificationCenter.current()
    /// DEBUG probe only (`-debug-alerts-provisional`): permission the system grants without a dialog.
    private let provisional: Bool

    init(provisional: Bool = false) {
        self.provisional = provisional
        // Shown instead of title and body when the user's preview setting hides them (the lock screen by default).
        center.setNotificationCategories([
            UNNotificationCategory(identifier: AlertRequest.categoryID, actions: [], intentIdentifiers: [],
                                   hiddenPreviewsBodyPlaceholder: AlertText.hiddenPreviewPlaceholder, options: [])
        ])
    }

    func permission() async -> AlertPermission {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .refused
        default: .allowed
        }
    }

    func askPermission() async -> AlertPermission {
        var options: UNAuthorizationOptions = [.alert, .sound]
        if provisional { options.insert(.provisional) }
        _ = try? await center.requestAuthorization(options: options)
        return await permission()
    }

    func scheduled() async -> [AlertStamp] {
        await center.pendingNotificationRequests().map(AlertRequest.stamp(of:))
    }

    func add(_ request: UNNotificationRequest) async throws { try await center.add(request) }

    func remove(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    func describe() async -> [String] {
        let pending = await center.pendingNotificationRequests().map { request in
            let fire = (request.trigger as? UNTimeIntervalNotificationTrigger)?.nextTriggerDate()
            return "pending \(request.identifier) at \(fire.map { "\($0)" } ?? "?"): \(request.content.title) | \(request.content.body)"
        }
        let delivered = await center.deliveredNotifications().map { "delivered \($0.request.identifier)" }
        return pending + delivered
    }
}

#if DEBUG
/// Demo mode only (`-demo-alerts`): the settings' states without the system. Plans nothing and posts nothing; the
/// demo has no scheduler, so `scheduled`, `add` and `remove` are never called.
@MainActor
final class StagedAlertCenter: AlertCenter {
    private var current: AlertPermission
    private let answer: AlertPermission

    init(permission: AlertPermission, answer: AlertPermission = .allowed) {
        current = permission
        self.answer = answer
    }

    func permission() async -> AlertPermission { current }
    func askPermission() async -> AlertPermission {
        current = answer
        return answer
    }
    func scheduled() async -> [AlertStamp] { [] }
    func add(_ request: UNNotificationRequest) async throws {}
    func remove(_ ids: [String]) {}
    func describe() async -> [String] { [] }
}
#endif
