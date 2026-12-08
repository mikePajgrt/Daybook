import DaybookCore
import Foundation
import Testing

@MainActor
@Suite struct VisibilitySnapshotWriterTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "SnapshotWriterTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func snapshot(hidesCanceled: Bool = false, theme: ColorTheme = .nocturne,
                          appearance: AppearanceChoice = .system) -> VisibilitySnapshot {
        VisibilitySnapshot(rule: VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(),
                                                categories: [], assignments: CategoryAssignments(),
                                                hidesCanceled: hidesCanceled),
                           categories: [], theme: theme, appearance: appearance)
    }

    @Test func writesTheFirstSnapshot() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        #expect(writer.publish(snapshot()))
        #expect(writer.file.read() == .valid(snapshot()))
    }

    /// A launch whose snapshot is the one an earlier launch left: nothing is written, nothing reported as changed
    /// (so the widgets are not reloaded at every launch).
    @Test func theSnapshotAnEarlierLaunchLeftIsNotWrittenAgain() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try VisibilitySnapshotFile(directory: folder).write(snapshot())
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        let path = writer.file.url.path
        let modified = try FileManager.default.attributesOfItem(atPath: path)[.modificationDate] as? Date
        #expect(!writer.apply(.reliable) { snapshot() })
        #expect(!writer.publish(snapshot()))
        #expect(try FileManager.default.attributesOfItem(atPath: path)[.modificationDate] as? Date == modified)
        // A change is still written.
        #expect(writer.publish(snapshot(theme: .slate)))
        #expect(writer.file.read().snapshot?.theme == .slate)
    }

    @Test func aDifferentOrUnreadableFileFromAnEarlierLaunchIsReplaced() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try VisibilitySnapshotFile(directory: folder).write(snapshot(theme: .kiss))
        #expect(VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder)).publish(snapshot()))
        #expect(VisibilitySnapshotFile(directory: folder).read() == .valid(snapshot()))
        try Data("not a snapshot".utf8).write(to: VisibilitySnapshotFile(directory: folder).url)
        #expect(VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder)).publish(snapshot()))
        #expect(VisibilitySnapshotFile(directory: folder).read() == .valid(snapshot()))
    }

    @Test func skipsAnUnchangedSnapshotAndWritesAChangedOne() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        writer.publish(snapshot())
        #expect(!writer.publish(snapshot()))
        #expect(writer.publish(snapshot(hidesCanceled: true)))
        #expect(writer.publish(snapshot(hidesCanceled: true, theme: .slate)))
        #expect(writer.file.read().snapshot?.theme == .slate)
    }

    @Test func aChangedAppearanceIsWritten() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        writer.publish(snapshot())
        #expect(writer.publish(snapshot(appearance: .dark)))
        #expect(writer.file.read().snapshot?.appearance == .dark)
        #expect(!writer.publish(snapshot(appearance: .dark)))
    }

    @Test func withholdingDeletesTheFileAndWritesNothing() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        writer.publish(snapshot())
        #expect(writer.withhold())
        #expect(writer.file.read() == .unknown(.missing))
    }

    @Test func withholdingAgainChangesNothing() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        writer.publish(snapshot())
        writer.withhold()
        #expect(!writer.withhold())
        #expect(writer.file.read() == .unknown(.missing))
        // Also when nothing was ever written in this launch, but an old file lies there.
        try VisibilitySnapshotFile(directory: folder).write(snapshot(theme: .kiss))
        let fresh = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        #expect(fresh.withhold())
        #expect(!fresh.withhold())
        #expect(fresh.file.read() == .unknown(.missing))
    }

    @Test func reliableCategoriesAgainWriteTheSameSnapshotAgain() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        writer.publish(snapshot())
        writer.withhold()
        #expect(writer.publish(snapshot()))
        #expect(writer.file.read() == .valid(snapshot()))
    }

    @Test func aFailedWriteIsTriedAgain() throws {
        let missing = FileManager.default.temporaryDirectory.appending(path: "SnapshotWriterTests-\(UUID().uuidString)")
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: missing))
        #expect(!writer.publish(snapshot()))
        try FileManager.default.createDirectory(at: missing, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: missing) }
        #expect(writer.publish(snapshot()))
    }

    @Test func anUndecidedVerdictLeavesAnOldFileAsItIs() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        // Written in an earlier launch.
        try VisibilitySnapshotFile(directory: folder).write(snapshot(theme: .kiss))
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        let modified = try FileManager.default.attributesOfItem(atPath: writer.file.url.path)[.modificationDate] as? Date
        #expect(!writer.apply(.undecided) { snapshot() })
        #expect(writer.file.read() == .valid(snapshot(theme: .kiss)))
        #expect(try FileManager.default.attributesOfItem(atPath: writer.file.url.path)[.modificationDate] as? Date == modified)
    }

    @Test func anUndecidedVerdictWritesNoNewFile() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        #expect(!writer.apply(.undecided) { snapshot() })
        #expect(writer.file.read() == .unknown(.missing))
    }

    @Test func aReliableVerdictWritesAndAnUnreliableOneDeletes() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: folder))
        #expect(writer.apply(.reliable) { snapshot() })
        #expect(writer.file.read() == .valid(snapshot()))
        #expect(!writer.apply(.undecided) { snapshot(theme: .slate) })
        #expect(writer.file.read() == .valid(snapshot()))
        #expect(writer.apply(.unreliable) { snapshot() })
        #expect(writer.file.read() == .unknown(.missing))
    }
}
