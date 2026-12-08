import Foundation
import Observation

/// "Upozornění Daybooku" (spec 6.4): per device, off by default. Switching on asks for notification permission the
/// first time; refused, it stays off. Switching off is what cancels: the model tells `AppModel`, whose scheduler then
/// finds the switch off and removes every pending Daybook alert.
@MainActor
@Observable
final class AlertSettingsModel {
    static let enabledKey = "daybookAlertsEnabled"

    private let center: AlertCenter
    private let defaults: UserDefaults
    private(set) var isOn: Bool
    private(set) var permission: AlertPermission = .notAsked
    /// While the system's dialog is up: the switch waits.
    private(set) var isAsking = false
    /// The switch changed: plan again.
    @ObservationIgnored var onChange: (() -> Void)?

    init(center: AlertCenter, defaults: UserDefaults) {
        self.center = center
        self.defaults = defaults
        isOn = defaults.bool(forKey: Self.enabledKey)
    }

    /// Notifications are off for Daybook in the system settings: the section says where to allow them.
    var isBlocked: Bool { permission == .refused }

    /// On appearing and on return to the foreground: the user may have changed it in the system settings. A switch left
    /// on whose permission was never asked (settings restored from a backup) turns itself off.
    func refreshPermission() async {
        permission = await center.permission()
        if isOn, permission == .notAsked { store(false) }
    }

    func setOn(_ on: Bool) async {
        guard on != isOn, !isAsking else { return }
        guard on else { return store(false) }
        isAsking = true
        var answer = await center.permission()
        if answer == .notAsked { answer = await center.askPermission() }
        permission = answer
        isAsking = false
        if answer == .allowed { store(true) }
    }

    private func store(_ on: Bool) {
        isOn = on
        defaults.set(on, forKey: Self.enabledKey)
        onChange?()
    }
}
