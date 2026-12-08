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
}
