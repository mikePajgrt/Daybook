import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct VisibilitySnapshotTests {
    static let children: DaybookCore.Category = Category(name: "Děti", symbol: "figure.and.child.holdinghands", order: 0, isHidden: true,
                                   color: RGBA(hex: 0x8e5bd8), overridesCalendarColor: true, prefixes: ["Ema:"])
    static let health: DaybookCore.Category = Category(name: "Zdraví", symbol: "heart", order: 1)
    /// An occurrence start with a fraction of a second: assignments must match EventKit's keys exactly.
    static let occurrence = Date(timeIntervalSinceReferenceDate: 816_000_000.123_456)

    static var rule: VisibilityRule {
        VisibilityRule(calendars: VisibilityFilter(hiddenIDs: ["work", "holidays"]),
                       categoryFilter: CategoryFilter(hiddenIDs: [health.id], showsUncategorized: false),
                       categories: [children, health],
                       assignments: CategoryAssignments([
                           CategoryAssignment(categoryID: children.id, externalID: "swim", occurrenceStart: nil),
                           CategoryAssignment(categoryID: health.id, externalID: "weekly", occurrenceStart: occurrence)
                       ]),
                       hidesCanceled: true)
    }

    static func json(_ data: Data) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func theRuleRoundTrips() throws {
        let data = try JSONEncoder().encode(Self.rule)
        #expect(try JSONDecoder().decode(VisibilityRule.self, from: data) == Self.rule)
    }

    @Test func theRuleHasExactlyTheseKeysAndNoReveal() throws {
        let object = try Self.json(try JSONEncoder().encode(Self.rule))
        #expect(Set(object.keys) == ["switchedOffCalendarIDs", "switchedOffCategoryIDs", "showsUncategorized",
                                     "markedHiddenCategoryIDs", "categoryOrder", "assignments", "hidesCanceled"])
        #expect(object["switchedOffCalendarIDs"] as? [String] == ["holidays", "work"])
    }

    @Test func aMissingKeyFailsToDecode() throws {
        var object = try Self.json(try JSONEncoder().encode(Self.rule))
        object["markedHiddenCategoryIDs"] = nil
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(VisibilityRule.self, from: data) }
    }

    @Test func occurrenceStartsSurviveExactly() throws {
        let decoded = try JSONDecoder().decode(VisibilityRule.self, from: try JSONEncoder().encode(Self.rule))
        let key = EventKey(externalID: "weekly", occurrenceStart: Self.occurrence)
        #expect(decoded.assignments.occurrenceCategoryIDs(of: key) == [Self.health.id])
    }

    static var snapshot: VisibilitySnapshot {
        VisibilitySnapshot(rule: rule, categories: [children, health], theme: .boss, appearance: .dark)
    }

    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "VisibilitySnapshotTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func theSnapshotRoundTrips() throws {
        let reading = VisibilitySnapshot.reading(try Self.snapshot.encoded())
        #expect(reading == .valid(Self.snapshot))
        #expect(reading.snapshot?.rule == Self.rule)
        #expect(reading.snapshot?.theme == .boss)
        #expect(reading.snapshot?.appearance == .dark)
        #expect(reading.snapshot?.categories.first?.color == Self.children.color)
        #expect(reading.snapshot?.categories.first?.overridesCalendarColor == true)
    }

    @Test func theSnapshotCarriesItsVersion() throws {
        let object = try Self.json(try Self.snapshot.encoded())
        #expect(object["version"] as? Int == VisibilitySnapshot.currentVersion)
        #expect(Set(object.keys) == ["version", "rule", "categories", "theme", "appearance"])
    }

    @Test func theSameSnapshotGivesTheSameBytes() throws {
        #expect(try Self.snapshot.encoded() == Self.snapshot.encoded())
    }

    @Test func nothingReadIsMissing() {
        #expect(VisibilitySnapshot.reading(nil) == .unknown(.missing))
        #expect(VisibilitySnapshot.reading(nil).snapshot == nil)
    }

    @Test func corruptDataIsUnreadable() {
        #expect(VisibilitySnapshot.reading(Data("{\"version\": 1, \"rule\": ".utf8)) == .unknown(.unreadable))
        #expect(VisibilitySnapshot.reading(Data()) == .unknown(.unreadable))
        #expect(VisibilitySnapshot.reading(Data("{}".utf8)) == .unknown(.unreadable))
    }

    @Test func aMissingRuleIsUnreadableNotEmpty() throws {
        var object = try Self.json(try Self.snapshot.encoded())
        object["rule"] = nil
        #expect(VisibilitySnapshot.reading(try JSONSerialization.data(withJSONObject: object)) == .unknown(.unreadable))
    }

    @Test func anotherVersionIsUnsupported() throws {
        var object = try Self.json(try Self.snapshot.encoded())
        object["version"] = 2
        #expect(VisibilitySnapshot.reading(try JSONSerialization.data(withJSONObject: object))
                == .unknown(.unsupportedVersion(2)))
    }

    @Test func anUnknownThemeReadsAsTheDefault() throws {
        var object = try Self.json(try Self.snapshot.encoded())
        object["theme"] = "aurora"
        let reading = VisibilitySnapshot.reading(try JSONSerialization.data(withJSONObject: object))
        #expect(reading.snapshot?.theme == ColorTheme.default)
        #expect(reading.snapshot?.rule == Self.rule)
    }

    @Test func theAppearanceIsWrittenAsItsRawValue() throws {
        let object = try Self.json(try Self.snapshot.encoded())
        #expect(object["appearance"] as? String == "dark")
        let light = VisibilitySnapshot(rule: Self.rule, categories: [], theme: .kiss, appearance: .light)
        #expect(VisibilitySnapshot.reading(try light.encoded()).snapshot?.appearance == .light)
    }

    @Test func anUnknownAppearanceReadsAsTheSystem() throws {
        var object = try Self.json(try Self.snapshot.encoded())
        object["appearance"] = "sepia"
        let reading = VisibilitySnapshot.reading(try JSONSerialization.data(withJSONObject: object))
        #expect(reading.snapshot?.appearance == AppearanceChoice.system)
        #expect(reading.snapshot?.theme == .boss)
        #expect(reading.snapshot?.rule == Self.rule)
    }

    @Test func aMissingAppearanceIsUnreadable() throws {
        var object = try Self.json(try Self.snapshot.encoded())
        object["appearance"] = nil
        #expect(VisibilitySnapshot.reading(try JSONSerialization.data(withJSONObject: object)) == .unknown(.unreadable))
    }

    @Test func theAppearanceDefaultsToTheSystem() {
        #expect(VisibilitySnapshot(rule: Self.rule, categories: [], theme: .kiss).appearance == .system)
    }

    @Test func theFileWritesAndReads() throws {
        let folder = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = VisibilitySnapshotFile(directory: folder)
        #expect(file.url.lastPathComponent == "visibility.json")
        #expect(file.read() == .unknown(.missing))
        try file.write(Self.snapshot)
        #expect(file.read() == .valid(Self.snapshot))
        let other = VisibilitySnapshot(rule: Self.rule, categories: [], theme: .kiss)
        try file.write(other)
        #expect(file.read() == .valid(other))
    }

    @Test func aDamagedFileReadsAsUnknown() throws {
        let folder = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = VisibilitySnapshotFile(directory: folder)
        try Data("not json".utf8).write(to: file.url)
        #expect(file.read() == .unknown(.unreadable))
    }

    @Test func aMissingFolderReadsAsMissing() {
        let file = VisibilitySnapshotFile(directory: URL(filePath: "/nonexistent-\(UUID().uuidString)"))
        #expect(file.read() == .unknown(.missing))
    }
}
