import Foundation
import Testing
@testable import DaybookCore

@Suite struct CategoryFilterTests {
    let meeting = UUID()
    let health = UUID()
    var known: Set<UUID> { [meeting, health] }
    var order: [UUID] { [meeting, health] }

    @Test func everythingIsVisibleByDefault() {
        let filter = CategoryFilter()
        #expect(filter.isVisible(categoryID: nil))
        #expect(filter.isVisible(categoryID: meeting))
        #expect(!filter.isFiltering)
    }

    @Test func aNewCategoryIsVisible() {
        var filter = CategoryFilter()
        filter.toggle(meeting)
        let added = UUID()
        #expect(filter.isVisible(categoryID: added))
        #expect(filter.isOn(added))
    }

    @Test func anEventShowsWhileItsCategoryIsOn() {
        var filter = CategoryFilter()
        filter.toggle(meeting)
        #expect(!filter.isVisible(categoryID: meeting))
        #expect(filter.isVisible(categoryID: health))
        #expect(filter.isVisible(categoryID: nil))
    }

    @Test func uncategorizedOffHidesOnlyEventsWithout() {
        var filter = CategoryFilter()
        filter.toggleUncategorized()
        #expect(!filter.isVisible(categoryID: nil))
        #expect(filter.isVisible(categoryID: health))
    }

    @Test func deletedCategoriesCountAsNone() {
        var assignments = CategoryAssignments()
        let key = EventKey(externalID: "a", occurrenceStart: TestCalendar.date(2026, 11, 17, 9))
        assignments.assign(UUID(), to: key, scope: .series)
        #expect(assignments.categoryID(for: key, order: order) == nil)
    }

    /// Older data with two categories on one event: the first in sidebar order decides, for the filter too.
    @Test func aLegacyEventWithTwoCategoriesFollowsTheFirst() {
        let start = TestCalendar.date(2026, 11, 17, 9)
        let event = EventInfo(key: EventKey(externalID: "both", occurrenceStart: start), calendarID: "work",
                              title: "both", start: start, end: start.addingTimeInterval(3600), isAllDay: false)
        let assignments = CategoryAssignments([
            CategoryAssignment(categoryID: health, externalID: "both", occurrenceStart: nil),
            CategoryAssignment(categoryID: meeting, externalID: "both", occurrenceStart: nil)
        ])
        #expect(assignments.categoryID(for: event.key, order: order) == meeting)
        var filter = CategoryFilter()
        filter.toggle(meeting)
        #expect(VisibilityFilter().visibleEvents([event], categories: filter, assignments: assignments, order: order).isEmpty)
        filter.showAll()
        filter.toggle(health)
        #expect(VisibilityFilter().visibleEvents([event], categories: filter, assignments: assignments, order: order).count == 1)
    }

    @Test func showOnlyAndShowAll() {
        var filter = CategoryFilter()
        filter.showOnly(health, among: known)
        #expect(filter.isVisible(categoryID: health))
        #expect(!filter.isVisible(categoryID: meeting))
        #expect(!filter.isVisible(categoryID: nil))
        filter.showOnlyUncategorized(among: known)
        #expect(filter.isVisible(categoryID: nil))
        #expect(!filter.isVisible(categoryID: health))
        filter.showAll()
        #expect(filter == CategoryFilter())
    }

    @Test func roundTripsThroughStoredValue() {
        var filter = CategoryFilter()
        filter.toggle(meeting)
        filter.toggleUncategorized()
        #expect(CategoryFilter(storedValue: filter.storedValue) == filter)
        #expect(CategoryFilter(storedValue: ["garbage"]) == CategoryFilter())
    }

    @Test func combinesWithTheCalendarFilter() {
        let start = TestCalendar.date(2026, 11, 17, 9)
        func event(_ id: String, _ calendarID: String) -> EventInfo {
            EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: calendarID, title: id,
                      start: start, end: start.addingTimeInterval(3600), isAllDay: false)
        }
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: event("standup", "work").key, scope: .series)
        assignments.assign(health, to: event("dentist", "home").key, scope: .series)
        let events = [event("standup", "work"), event("dentist", "home"), event("lunch", "home"), event("call", "work")]
        var categories = CategoryFilter()
        categories.toggle(meeting)
        let calendars = VisibilityFilter(hiddenIDs: ["home"])
        let shown = calendars.visibleEvents(events, categories: categories, assignments: assignments, order: order)
        #expect(shown.map(\.title) == ["call"])
        let all = VisibilityFilter().visibleEvents(events, categories: CategoryFilter(), assignments: assignments, order: order)
        #expect(all.count == 4)
    }
}
