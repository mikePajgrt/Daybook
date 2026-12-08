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

    @Test func aFailedWriteIsTriedAgain() throws {
        let missing = FileManager.default.temporaryDirectory.appending(path: "SnapshotWriterTests-\(UUID().uuidString)")
        let writer = VisibilitySnapshotWriter(file: VisibilitySnapshotFile(directory: missing))
        #expect(!writer.publish(snapshot()))
        try FileManager.default.createDirectory(at: missing, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: missing) }
        #expect(writer.publish(snapshot()))
    }
}
