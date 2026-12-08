import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

/// `VisibilityRule` gives exactly what the app computed before it existed, on the demo month and its
/// neighbours, for every combination of inputs.
@Suite struct VisibilityRuleParityTests {
    struct Inputs {
        var calendars: VisibilityFilter
        var categoryFilter: CategoryFilter
        var categories: [DaybookCore.Category]
        var hidesCanceled: Bool
        var revealed: Bool
    }

    static let calendar = TestCalendar.prague()
    static let month = TestCalendar.date(2026, 11, 17, 10)
    static let events = DemoData.events(month: month, radius: DemoData.monthRadius, calendar: calendar)
    static let assignments = CategoryAssignments(DemoData.categoryAssignments(month: month, calendar: calendar))

    /// Every combination: calendars (none off, Práce off), category filter (all, Porady off, "Bez kategorie"
    /// off, only Děti), Děti marked hidden or not, called-off hidden or not, the eye open or not.
    static var combinations: [Inputs] {
        let calendarFilters = [VisibilityFilter(), VisibilityFilter(hiddenIDs: ["demo-work"])]
        var onlyChildren = CategoryFilter()
        onlyChildren.showOnly(DemoData.childrenCategoryID, among: Set(DemoData.categories.map(\.id)))
        let categoryFilters = [CategoryFilter(), CategoryFilter(hiddenIDs: [DemoData.meetingsCategoryID]),
                               CategoryFilter(showsUncategorized: false), onlyChildren]
        let marked = DemoData.categories.map { category -> Category in
            var copy = category
            copy.isHidden = category.id == DemoData.childrenCategoryID
            return copy
        }
        var result: [Inputs] = []
        for calendars in calendarFilters {
            for filter in categoryFilters {
                for categories in [DemoData.categories, marked] {
                    for hidesCanceled in [false, true] {
                        for revealed in [false, true] {
                            result.append(Inputs(calendars: calendars, categoryFilter: filter, categories: categories,
                                                 hidesCanceled: hidesCanceled, revealed: revealed))
                        }
                    }
                }
            }
        }
        return result
    }

    static func rule(_ inputs: Inputs) -> VisibilityRule {
        VisibilityRule(calendars: inputs.calendars, categoryFilter: inputs.categoryFilter, categories: inputs.categories,
                       assignments: assignments, hidesCanceled: inputs.hidesCanceled)
    }

    /// `AppModel.visibleEvents(in:)` before M6, without the interval.
    static func referenceVisibleEvents(_ events: [EventInfo], _ inputs: Inputs) -> [EventInfo] {
        let order = inputs.categories.map(\.id)
        let hidden = HiddenCategories(inputs.categories, isRevealed: inputs.revealed)
        return inputs.calendars.visibleEvents(events.shown(hidingCanceled: inputs.hidesCanceled),
                                              categories: inputs.categoryFilter, hidden: hidden,
                                              assignments: assignments, order: order)
    }

    /// `AppModel.isVisible(_:)` before M6.
    static func referenceIsVisible(_ event: EventInfo, _ inputs: Inputs) -> Bool {
        let order = inputs.categories.map(\.id)
        let hidden = HiddenCategories(inputs.categories, isRevealed: inputs.revealed)
        let category = assignments.categoryID(for: event.key, order: order)
            .flatMap { id in inputs.categories.first { $0.id == id } }
        return !(inputs.hidesCanceled && event.isCanceled)
            && !hidden.conceals(categoryID: category?.id)
            && inputs.calendars.isVisible(event.calendarID)
            && (!inputs.categoryFilter.isFiltering || inputs.categoryFilter.isVisible(categoryID: category?.id))
    }

    /// `SearchModel`'s candidates before M6.
    static func referenceSearch(_ events: [EventInfo], _ inputs: Inputs, includesHidden: Bool) -> [EventInfo] {
        let shown = events.shown(hidingCanceled: inputs.hidesCanceled)
        return includesHidden ? shown
            : inputs.calendars.visibleEvents(shown, categories: inputs.categoryFilter, assignments: assignments,
                                             order: inputs.categories.map(\.id))
    }

    @Test func searchMatches() {
        for inputs in Self.combinations where !inputs.revealed {
            for includesHidden in [false, true] {
                let expected = Self.referenceSearch(Self.events, inputs, includesHidden: includesHidden).map(\.key)
                let actual = Self.rule(inputs).searchCandidates(Self.events, includingSwitchedOff: includesHidden).map(\.key)
                #expect(actual == expected)
            }
            #expect(Self.rule(inputs).switchesHideSomething
                    == (!inputs.calendars.hiddenIDs.isEmpty || inputs.categoryFilter.isFiltering))
        }
    }

    @Test func theDemoDataExercisesEveryInput() {
        #expect(Self.events.contains { $0.key.externalID == DemoData.canceledEventID })
        #expect(Self.events.contains { $0.calendarID == "demo-work" })
        #expect(Self.events.contains { Self.assignments.categoryID(for: $0.key, order: DemoData.categories.map(\.id))
                                       == DemoData.childrenCategoryID })
        #expect(Self.events.contains { Self.assignments.categoryID(for: $0.key, order: DemoData.categories.map(\.id)) == nil })
    }

    @Test func calendarViewsMatch() {
        for inputs in Self.combinations {
            let expected = Self.referenceVisibleEvents(Self.events, inputs).map(\.key)
            let actual = Self.rule(inputs).visibleEvents(Self.events, revealingHiddenCategories: inputs.revealed).map(\.key)
            #expect(actual == expected)
        }
    }

    @Test func singleEventsMatch() {
        for inputs in Self.combinations {
            let rule = Self.rule(inputs)
            for event in Self.events {
                #expect(rule.isVisible(event, revealingHiddenCategories: inputs.revealed)
                        == Self.referenceIsVisible(event, inputs))
            }
        }
    }

    @Test func theCombinationsAreNotVacuous() {
        let counts = Set(Self.combinations.map { Self.rule($0).visibleEvents(Self.events, revealingHiddenCategories: $0.revealed).count })
        #expect(counts.count > 5)
    }
}
