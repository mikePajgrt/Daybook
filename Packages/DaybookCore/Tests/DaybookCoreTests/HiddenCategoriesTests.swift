import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct HiddenCategoriesTests {
    private let meeting = Category(name: "Porady", symbol: "person.2", order: 0)
    private let children = Category(name: "Děti", symbol: "figure.and.child.holdinghands", order: 1, isHidden: true)
    private let health = Category(name: "Zdraví", symbol: "heart", order: 2)
    private var all: [Category] { [meeting, children, health] }
    var order: [UUID] { all.map(\.id) }

    private let start = TestCalendar.date(2026, 11, 17, 9)

    private func event(_ id: String, _ calendarID: String = "home") -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: calendarID, title: id,
                  start: start, end: start.addingTimeInterval(3600), isAllDay: false)
    }

    @Test func aCategoryIsNotHiddenByDefault() {
        #expect(!Category(name: "Sport", symbol: "dumbbell", order: 0).isHidden)
        #expect(HiddenCategories([meeting, health]).isEmpty)
        #expect(!HiddenCategories([meeting, health]).isConcealing)
    }

    @Test func collectsTheHiddenOnes() {
        let hidden = HiddenCategories(all)
        #expect(hidden.ids == [children.id])
        #expect(!hidden.isEmpty)
        #expect(hidden.isConcealing)
        #expect(!hidden.isRevealed)
    }

    @Test func aHiddenCategoryConcealsItsEvents() {
        let hidden = HiddenCategories(all)
        #expect(hidden.conceals(categoryID: children.id))
        #expect(!hidden.conceals(categoryID: meeting.id))
        #expect(!hidden.conceals(categoryID: nil))
    }

    @Test func revealingShowsEverything() {
        var hidden = HiddenCategories(all)
        hidden.isRevealed = true
        #expect(!hidden.isConcealing)
        #expect(!hidden.conceals(categoryID: children.id))
        #expect(!hidden.isEmpty)
    }

    @Test func filtersEventsByTheirAssignments() {
        var assignments = CategoryAssignments()
        assignments.assign(children.id, to: event("swim").key, scope: .series)
        assignments.assign(meeting.id, to: event("standup").key, scope: .series)
        assignments.assign(children.id, to: event("both").key, scope: .series)
        assignments.assign(meeting.id, to: event("both").key, scope: .series)
        let events = [event("swim"), event("standup"), event("both"), event("lunch")]
        // "both" is older data with two categories: Porady comes first in the sidebar, so it is not concealed.
        #expect(HiddenCategories(all).visibleEvents(events, assignments: assignments, order: order).map(\.title)
                == ["standup", "both", "lunch"])
        #expect(HiddenCategories(all, isRevealed: true).visibleEvents(events, assignments: assignments, order: order).count == 4)
        #expect(HiddenCategories([meeting]).visibleEvents(events, assignments: assignments, order: order).count == 4)
    }

    @Test func anOccurrenceAssignmentConcealsOnlyThatOccurrence() {
        let later = start.addingTimeInterval(7 * 86_400)
        let first = EventKey(externalID: "series", occurrenceStart: start)
        let second = EventKey(externalID: "series", occurrenceStart: later)
        var assignments = CategoryAssignments()
        assignments.assign(children.id, to: second, scope: .occurrence)
        let events = [first, second].map {
            EventInfo(key: $0, calendarID: "home", title: "series", start: $0.occurrenceStart,
                      end: $0.occurrenceStart.addingTimeInterval(3600), isAllDay: false)
        }
        #expect(HiddenCategories(all).visibleEvents(events, assignments: assignments, order: order).map(\.key) == [first])
    }

    @Test func combinesWithTheCalendarAndCategoryFilters() {
        var assignments = CategoryAssignments()
        assignments.assign(children.id, to: event("swim").key, scope: .series)
        assignments.assign(meeting.id, to: event("standup", "work").key, scope: .series)
        assignments.assign(health.id, to: event("dentist").key, scope: .series)
        let events = [event("swim"), event("standup", "work"), event("dentist"), event("lunch"), event("call", "work")]
        var categories = CategoryFilter()
        categories.toggle(health.id)
        let calendars = VisibilityFilter(hiddenIDs: ["work"])
        let shown = calendars.visibleEvents(events, categories: categories, hidden: HiddenCategories(all),
                                            assignments: assignments, order: order)
        #expect(shown.map(\.title) == ["lunch"])
        let revealed = calendars.visibleEvents(events, categories: categories, hidden: HiddenCategories(all, isRevealed: true),
                                               assignments: assignments, order: order)
        #expect(revealed.map(\.title) == ["swim", "lunch"])
        // Without `hidden` (search) the mark changes nothing.
        let searched = calendars.visibleEvents(events, categories: categories, assignments: assignments, order: order)
        #expect(searched.map(\.title) == ["swim", "lunch"])
    }

    @Test func decodesCategoriesFromBeforeTheFlagAsNotHidden() throws {
        let id = UUID()
        let old = Data(#"{"id":"\#(id.uuidString)","name":"Porady","symbol":"person.2","order":3}"#.utf8)
        let decoded = try JSONDecoder().decode(Category.self, from: old)
        #expect(decoded == Category(id: id, name: "Porady", symbol: "person.2", order: 3))
        #expect(!decoded.isHidden)
        let hidden = Category(id: id, name: "Děti", symbol: "house", order: 1, isHidden: true)
        #expect(try JSONDecoder().decode(Category.self, from: JSONEncoder().encode(hidden)) == hidden)
    }

    @Test func theInMemoryStoreKeepsTheMark() throws {
        let store = InMemoryCategoryStore()
        let made = try store.createCategory(name: "Děti", symbol: "house")
        #expect(!made.isHidden)
        let before = store.emittedChanges
        try store.setHidden(true, ofCategory: made.id)
        #expect(store.categories().first?.isHidden == true)
        #expect(store.emittedChanges == before + 1)
        try store.setHidden(false, ofCategory: made.id)
        #expect(store.categories().first?.isHidden == false)
        #expect(throws: CategoryStoreError.categoryNotFound) { try store.setHidden(true, ofCategory: UUID()) }
    }

    @Test func theWideBarMakesRoomForTheEye() {
        let titles = ["Úterý 17. listopadu 2026", "17. 11."]
        let texts: [String: Double] = [WideBarLayout.todayKey: 39.5, WideBarLayout.referenceKey: 39.5,
                                       WideBarLayout.segmentedKey: 190, WideBarLayout.modeNameKey: 48,
                                       WideBarLayout.modeMenuKey: 62, titles[0]: 220, titles[1]: 60]
        let m = WideBarMetrics(detailMinX: 0, detailWidth: 900, texts: texts)
        let without = WideBarLayout.choose(titles: titles, filtering: true, railHidden: false, metrics: m)
        let with = WideBarLayout.choose(titles: titles, filtering: true, revealButton: true, railHidden: false, metrics: m)
        #expect(without.title == with.title)
        #expect((without.slotWidth ?? 0) - (with.slotWidth ?? 0) == WideBarLayout.filterInGroup)
    }
}
