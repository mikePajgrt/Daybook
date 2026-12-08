import DaybookCore
import Foundation
import OSLog

/// Writes the visibility snapshot into the App Group container when it changed (spec 4.2). The first snapshot
/// of a launch is always written. A failure is logged and the next change tries again; it never interrupts the
/// user. Demo mode has no writer (`DaybookApp`), so it never overwrites the user's snapshot.
@MainActor
final class VisibilitySnapshotWriter {
    private static let log = Logger(subsystem: "app.trim.daybook", category: "snapshot")

    let file: VisibilitySnapshotFile
    private var lastWritten: VisibilitySnapshot?

    init(file: VisibilitySnapshotFile) {
        self.file = file
    }

    /// The writer for this build's App Group, or `nil` when the build names none (the unsigned Mac build) or
    /// the system gives no container (the entitlement is missing).
    static func appGroup() -> VisibilitySnapshotWriter? {
        guard let folder = AppGroup.containerURL() else {
            log.notice("No App Group container; the visibility snapshot is not shared")
            return nil
        }
        return VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
    }

    /// Writes `snapshot` unless it is the one last written. Returns whether it wrote (M7 reloads the widgets then).
    @discardableResult
    func publish(_ snapshot: VisibilitySnapshot) -> Bool {
        guard snapshot != lastWritten else { return false }
        do {
            try file.write(snapshot)
            lastWritten = snapshot
            return true
        } catch {
            Self.log.error("Writing the visibility snapshot failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
