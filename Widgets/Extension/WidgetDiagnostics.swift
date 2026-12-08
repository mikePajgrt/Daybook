import DaybookCore
import EventKit
import OSLog

/// One line per timeline in the unified log, subsystem `app.trim.daybook`, category `widgets`: whether the
/// snapshot was read, whether calendar access was there, how many events were read and kept. Counts only,
/// never a title or a calendar name. Read with:
/// `log show --last 15m --info --predicate 'subsystem == "app.trim.daybook" AND category == "widgets"'`
enum WidgetDiagnostics {
    private static let log = Logger(subsystem: "app.trim.daybook", category: "widgets")

    static func record(reading: SnapshotReading, container: URL?, access: EKAuthorizationStatus,
                       read: Int, visible: Int) {
        let snapshot: String
        switch reading {
        case .valid: snapshot = "valid"
        case .unknown(.missing): snapshot = "missing"
        case .unknown(.unreadable): snapshot = "unreadable"
        case .unknown(.unsupportedVersion(let version)): snapshot = "version \(version)"
        }
        let accessText: String
        switch access {
        case .fullAccess: accessText = "full"
        case .writeOnly: accessText = "write-only"
        case .denied: accessText = "denied"
        case .restricted: accessText = "restricted"
        case .notDetermined: accessText = "not determined"
        @unknown default: accessText = "unknown"
        }
        let folder = container == nil ? "no container" : "container open"
        log.notice("Widget timeline: \(folder, privacy: .public), snapshot \(snapshot, privacy: .public), calendar access \(accessText, privacy: .public), \(read) events read, \(visible) visible")
    }
}
