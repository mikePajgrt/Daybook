import SwiftUI
#if os(iOS)
import UIKit
#endif

/// "Upozornění Daybooku" (spec 6.4): the switch, where to allow notifications when the system refuses them, and
/// two sentences: Daybook plans its alerts itself, for the events it shows, and the system Calendar alerts too.
/// The switch names the section, so it has no header (as "Nezobrazovat zrušené schůzky").
struct AlertSettingsSection: View {
    static let id = "alerts"
    let alerts: AlertSettingsModel
    @Environment(\.scenePhase) private var scenePhase
    #if os(iOS)
    @Environment(\.openURL) private var openURL
    #endif

    var body: some View {
        Section {
            Toggle("Upozornění Daybooku", isOn: Binding(get: { alerts.isOn },
                                                        set: { on in Task { await alerts.setOn(on) } }))
                .disabled(alerts.isAsking)
                .switchTint()
                .listRowBackground(Theme.ground)
            if alerts.isBlocked {
                // Read in order: the line, then the button.
                VStack(alignment: .leading, spacing: 10) {
                    Text(AlertSettingsText.blocked)
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    #if os(iOS)
                    // Daybook's page in Settings, Notifications (public UIKit API, iOS 16+).
                    Button("Otevřít Nastavení") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.bordered)
                    .themeTint(Theme.controlInk)
                    #endif
                }
                .padding(.vertical, 4)
                .listRowBackground(Theme.ground)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text(AlertSettingsText.plansItself)
                Text(AlertSettingsText.calendarAlertsToo)
            }
        }
        .id(Self.id)
        // The user may have changed the permission in the system settings meanwhile; a switch restored from a
        // backup without permission turns itself off here.
        .task { await alerts.refreshPermission() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await alerts.refreshPermission() } }
        }
    }
}

/// The section's sentences. The Mac has no public link to an app's notification settings, so it names the way, and
/// it is never woken in the background, so it notices changes only while it runs.
enum AlertSettingsText {
    static var plansItself: String {
        #if os(macOS)
        String(localized: "Daybook upozorňuje jen na události, které nejsou vypnuté ani skryté. Plánuje je sám, takže změnu události z jiného zařízení zachytí, jen když běží.")
        #else
        String(localized: "Daybook upozorňuje jen na události, které nejsou vypnuté ani skryté. Plánuje je sám, takže změnu události z jiného zařízení zachytí až při svém příštím spuštění nebo probuzení.")
        #endif
    }

    static var calendarAlertsToo: String {
        #if os(macOS)
        String(localized: "Kalendář v systému posílá svá upozornění dál. Aby nechodila dvakrát, vypněte je v Nastavení systému, Oznámení, Kalendář.")
        #else
        String(localized: "Kalendář v systému posílá svá upozornění dál. Aby nechodila dvakrát, vypněte je v Nastavení, Oznámení, Kalendář.")
        #endif
    }

    static var blocked: String {
        #if os(macOS)
        String(localized: "Oznámení pro Daybook jsou vypnutá. Povolte je v Nastavení systému, Oznámení, Daybook.")
        #else
        String(localized: "Oznámení pro Daybook jsou vypnutá. Povolte je v Nastavení.")
        #endif
    }
}
