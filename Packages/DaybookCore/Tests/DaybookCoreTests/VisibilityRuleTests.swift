import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct VisibilityRuleTests {
    private let meetings = Category(name: "Porady", symbol: "person.2", order: 0)
    private let children = Category(name: "Děti", symbol: "figure.and.child.holdinghands", order: 1, isHidden: true)
    private let health = Category(name: "Zdraví", symbol: "heart", order: 2)
    private var categories: [Category] { [meetings, children, health] }
    private let start = TestCalendar.date(2026, 11, 17, 9)

    private func event(_ id: String, calendar: String = "home", title: String? = nil,
                       status: EventStatus = .none) -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: calendar, title: title ?? id,
                  start: start, end: start.addingTimeInterval(3600), isAllDay: false, status: status)
    }

    private var assignments: CategoryAssignments {
        CategoryAssignments([
            CategoryAssignment(categoryID: meetings.id, externalID: "standup", occurrenceStart: nil),
            CategoryAssignment(categoryID: children.id, externalID: "swim", occurrenceStart: nil),
            CategoryAssignment(categoryID: health.id, externalID: "run", occurrenceStart: nil),
            CategoryAssignment(categoryID: UUID(), externalID: "orphan", occurrenceStart: nil)
        ])
    }

    private func rule(calendars: VisibilityFilter = VisibilityFilter(), filter: CategoryFilter = CategoryFilter(),
                      categories: [Category]? = nil, hidesCanceled: Bool = false) -> VisibilityRule {
        VisibilityRule(calendars: calendars, categoryFilter: filter, categories: categories ?? self.categories,
                       assignments: assignments, hidesCanceled: hidesCanceled)
    }

    private var events: [EventInfo] {
        [event("standup"), event("swim"), event("run"), event("orphan"), event("free"),
         event("work", calendar: "work"),
         event("called-off", status: .canceled), event("prefixed", title: "Zrušeno: Call")]
    }

    private func visibleIDs(_ rule: VisibilityRule, revealing: Bool = false) -> [String] {
        rule.visibleEvents(events, revealingHiddenCategories: revealing).map(\.key.externalID)
    }

    @Test func withNothingSwitchedOffOnlyTheMarkedCategoryConceals() {
        #expect(visibleIDs(rule()) == ["standup", "run", "orphan", "free", "work", "called-off", "prefixed"])
    }

    @Test func aSwitchedOffCalendarHidesItsEvents() {
        #expect(!visibleIDs(rule(calendars: VisibilityFilter(hiddenIDs: ["work"]))).contains("work"))
    }

    @Test func aSwitchedOffCategoryHidesItsEvents() {
        #expect(visibleIDs(rule(filter: CategoryFilter(hiddenIDs: [meetings.id])))
                == ["run", "orphan", "free", "work", "called-off", "prefixed"])
    }

    @Test func uncategorizedOffHidesEventsWithoutACategoryAndThoseOfDeletedOnes() {
        #expect(visibleIDs(rule(filter: CategoryFilter(showsUncategorized: false))) == ["standup", "run"])
    }

    @Test func theCalledOffSwitchHidesStatusAndPrefix() {
        let ids = visibleIDs(rule(hidesCanceled: true))
        #expect(!ids.contains("called-off"))
        #expect(!ids.contains("prefixed"))
        #expect(ids.contains("free"))
    }

    @Test func aMarkedCategoryConcealsUnlessTheAppRevealsIt() {
        #expect(!rule().isVisible(event("swim")))
        #expect(rule().isVisible(event("swim"), revealingHiddenCategories: true))
        #expect(visibleIDs(rule(), revealing: true).contains("swim"))
    }

    @Test func revealingDoesNotOverrideTheSwitches() {
        let switchedOff = rule(filter: CategoryFilter(hiddenIDs: [children.id]))
        #expect(!switchedOff.isVisible(event("swim"), revealingHiddenCategories: true))
        let calendarOff = rule(calendars: VisibilityFilter(hiddenIDs: ["home"]))
        #expect(!calendarOff.isVisible(event("swim"), revealingHiddenCategories: true))
    }

    @Test func combinedInputsAllHaveToPass() {
        let combined = rule(calendars: VisibilityFilter(hiddenIDs: ["work"]),
                            filter: CategoryFilter(hiddenIDs: [health.id], showsUncategorized: false),
                            hidesCanceled: true)
        #expect(visibleIDs(combined) == ["standup"])
        #expect(visibleIDs(combined, revealing: true) == ["standup", "swim"])
    }

    @Test func theOrderResolvesOlderDataWithSeveralCategories() {
        let both = CategoryAssignments([
            CategoryAssignment(categoryID: health.id, externalID: "x", occurrenceStart: nil),
            CategoryAssignment(categoryID: children.id, externalID: "x", occurrenceStart: nil)
        ])
        let childrenFirst = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(),
                                           categories: [children, health], assignments: both, hidesCanceled: false)
        let healthFirst = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(),
                                         categories: [health, children], assignments: both, hidesCanceled: false)
        #expect(!childrenFirst.isVisible(event("x")))
        #expect(healthFirst.isVisible(event("x")))
        #expect(childrenFirst.categoryOrder == [children.id, health.id])
        #expect(childrenFirst.markedHiddenCategoryIDs == [children.id])
    }

    @Test func isVisibleAgreesWithVisibleEventsForEveryInput() {
        let rules = [rule(), rule(calendars: VisibilityFilter(hiddenIDs: ["work"])),
                     rule(filter: CategoryFilter(hiddenIDs: [meetings.id], showsUncategorized: false)),
                     rule(hidesCanceled: true), rule(categories: [meetings, health])]
        for rule in rules {
            for revealing in [false, true] {
                let listed = Set(rule.visibleEvents(events, revealingHiddenCategories: revealing).map(\.key))
                let single = Set(events.filter { rule.isVisible($0, revealingHiddenCategories: revealing) }.map(\.key))
                #expect(listed == single)
            }
            #expect(rule.visibleEvents(events).map(\.key) == events.filter { rule.isVisible($0) }.map(\.key))
        }
    }

    @Test func searchIgnoresMarkedCategoriesAndCanIncludeSwitchedOffOnes() {
        let switchedOff = rule(calendars: VisibilityFilter(hiddenIDs: ["work"]),
                               filter: CategoryFilter(hiddenIDs: [meetings.id]), hidesCanceled: true)
        let within = switchedOff.searchCandidates(events, includingSwitchedOff: false).map(\.key.externalID)
        #expect(within == ["swim", "run", "orphan", "free"])
        let all = switchedOff.searchCandidates(events, includingSwitchedOff: true).map(\.key.externalID)
        #expect(all == ["standup", "swim", "run", "orphan", "free", "work"])
    }

    @Test func switchesHideSomethingOnlyForCalendarsAndTheCategoryFilter() {
        #expect(!rule().switchesHideSomething)
        #expect(!rule(hidesCanceled: true).switchesHideSomething)
        #expect(rule(calendars: VisibilityFilter(hiddenIDs: ["work"])).switchesHideSomething)
        #expect(rule(filter: CategoryFilter(showsUncategorized: false)).switchesHideSomething)
    }
}
