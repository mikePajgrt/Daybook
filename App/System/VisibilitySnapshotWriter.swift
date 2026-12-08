import DaybookCore
import Foundation
import OSLog

/// Writes the visibility snapshot into the App Group container when it changed (spec 4.2). Before the first
/// write of a launch it reads the file an earlier launch left, so the same snapshot is not written again (and the
/// widgets are not reloaded at every launch). A failure is logged and the next change tries again; it never interrupts the
/// user. When the categories could not be read reliably the file is deleted instead (`withhold()`), so a reader
/// finds nothing rather than an old or incomplete rule. Demo mode has no writer (`DaybookApp`), so it never
/// writes or deletes the user's snapshot.
@MainActor
final class VisibilitySnapshotWriter {
    private static let log = Logger(subsystem: "app.trim.daybook", category: "snapshot")

    let file: VisibilitySnapshotFile
    private var lastWritten: VisibilitySnapshot?
    /// Whether `lastWritten` already stands for the file: false until the first `publish` or `withhold`.
    private var knowsFile = false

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

    /// Acts on how the categories were read: reliable writes the snapshot `make` builds, unreliable deletes the
    /// file (`withhold()`), undecided leaves the file as it is and builds nothing. Returns whether the file changed.
    @discardableResult
    func apply(_ verdict: CategoryReadVerdict, snapshot make: () -> VisibilitySnapshot) -> Bool {
        switch verdict {
        case .reliable: return publish(make())
        case .unreliable: return withhold()
        case .undecided: return false
        }
    }

    /// Writes `snapshot` unless it is the one last written. Returns whether it wrote (M7 reloads the widgets then).
    @discardableResult
    func publish(_ snapshot: VisibilitySnapshot) -> Bool {
        if !knowsFile {
            // The file an earlier launch wrote counts as written; an unreadable or old one does not.
            lastWritten = file.read().snapshot
            knowsFile = true
        }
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

    /// The categories could not be read reliably: deletes the file, so readers see `.unknown(.missing)` and show
    /// nothing, rather than a stale snapshot or one without the hidden categories. The next `publish` writes
    /// again. Returns whether it deleted a file; without one, nothing happens.
    @discardableResult
    func withhold() -> Bool {
        lastWritten = nil
        knowsFile = true
        guard FileManager.default.fileExists(atPath: file.url.path) else { return false }
        do {
            try FileManager.default.removeItem(at: file.url)
            Self.log.error("The categories could not be read reliably; the visibility snapshot was deleted")
            return true
        } catch {
            Self.log.error("Deleting the visibility snapshot failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
