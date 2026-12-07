import Foundation
import Testing
@testable import DaybookCore

@Suite struct CategoryAssignmentsTests {
    let meeting = UUID()
    let focus = UUID()
    let health = UUID()
    let travel = UUID()
    let monday = TestCalendar.date(2026, 11, 16, 8, 30)
    let nextMonday = TestCalendar.date(2026, 11, 23, 8, 30)

    var first: EventKey { EventKey(externalID: "series", occurrenceStart: monday) }
    var second: EventKey { EventKey(externalID: "series", occurrenceStart: nextMonday) }

    @Test func aSeriesAssignmentAppliesToEveryOccurrence() {
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: first, scope: .series)
        #expect(assignments.categoryIDs(for: first) == [meeting])
        #expect(assignments.categoryIDs(for: second) == [meeting])
    }

    @Test func anOccurrenceAssignmentAddsToTheSeries() {
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: first, scope: .series)
        assignments.assign(focus, to: first, scope: .occurrence)
        #expect(assignments.categoryIDs(for: first) == [meeting, focus])
        #expect(assignments.categoryIDs(for: second) == [meeting])
    }

    @Test func aSingleEventKeepsItsCategoriesWhenItMoves() {
        var assignments = CategoryAssignments()
        assignments.assign(health, to: EventKey(externalID: "dentist", occurrenceStart: monday), scope: .series)
        #expect(assignments.categoryIDs(for: EventKey(externalID: "dentist", occurrenceStart: nextMonday)) == [health])
    }

    @Test func assigningToTheSeriesDropsTheSameOccurrenceAssignments() {
        var assignments = CategoryAssignments()
        assignments.assign(focus, to: first, scope: .occurrence)
        assignments.assign(focus, to: second, scope: .series)
        #expect(assignments.all.count == 1)
        #expect(assignments.all.first?.scope == .series)
    }

    @Test func unassigningFromTheSeriesAlsoClearsItsOccurrences() {
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: first, scope: .series)
        assignments.assign(focus, to: first, scope: .occurrence)
        assignments.assign(focus, to: EventKey(externalID: "other", occurrenceStart: monday), scope: .series)
        assignments.unassign(focus, from: second, scope: .series)
        #expect(assignments.categoryIDs(for: first) == [meeting])
        #expect(assignments.categoryIDs(for: EventKey(externalID: "other", occurrenceStart: monday)) == [focus])
    }

    @Test func unassigningAnOccurrenceKeepsTheSeries() {
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: first, scope: .series)
        assignments.assign(focus, to: first, scope: .occurrence)
        assignments.unassign(meeting, from: first, scope: .occurrence)
        assignments.unassign(focus, from: first, scope: .occurrence)
        #expect(assignments.categoryIDs(for: first) == [meeting])
    }

    @Test func assigningTwiceKeepsOne() {
        var assignments = CategoryAssignments()
        let added = assignments.assign(meeting, to: first, scope: .series)
        let again = assignments.assign(meeting, to: second, scope: .series)
        let covered = assignments.assign(meeting, to: first, scope: .occurrence)
        #expect(added && !again && !covered)
        #expect(assignments.all.count == 1)
    }

    @Test func removingACategoryCountsAndKeepsTheOthers() {
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: first, scope: .series)
        assignments.assign(meeting, to: EventKey(externalID: "a", occurrenceStart: monday), scope: .series)
        assignments.assign(health, to: EventKey(externalID: "a", occurrenceStart: monday), scope: .series)
        #expect(assignments.count(of: meeting) == 2)
        let removed = assignments.remove(category: meeting)
        #expect(removed == 2)
        #expect(assignments.count(of: meeting) == 0)
        #expect(assignments.categoryIDs(for: EventKey(externalID: "a", occurrenceStart: monday)) == [health])
    }

    @Test func assignmentsOfMissingEventsAreKept() {
        let gone = CategoryAssignment(categoryID: meeting, externalID: "gone", occurrenceStart: nil)
        let assignments = CategoryAssignments([gone])
        #expect(assignments.all == [gone])
    }

    @Test func roundTripsThroughTheList() {
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: first, scope: .series)
        assignments.assign(focus, to: first, scope: .occurrence)
        #expect(CategoryAssignments(assignments.all) == assignments)
    }

    // MARK: One category per event

    @Test func anOccurrenceCategoryOverridesTheSeries() {
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: first, scope: .series)
        assignments.assign(focus, to: first, scope: .occurrence)
        let order = [meeting, focus, health]
        #expect(assignments.categoryID(for: first, order: order) == focus)
        #expect(assignments.categoryID(for: second, order: order) == meeting)
    }

    /// Older data with several categories at one level: the first in sidebar order, nothing deleted.
    @Test func severalStoredCategoriesResolveToTheFirstInSidebarOrder() {
        let assignments = CategoryAssignments([
            CategoryAssignment(categoryID: health, externalID: "series", occurrenceStart: nil),
            CategoryAssignment(categoryID: focus, externalID: "series", occurrenceStart: nil)
        ])
        #expect(assignments.categoryID(for: first, order: [meeting, focus, health]) == focus)
        #expect(assignments.categoryID(for: first, order: [health, focus]) == health)
        // A category missing from the order (deleted, not yet synced) counts as none.
        #expect(assignments.categoryID(for: first, order: [meeting]) == nil)
        #expect(assignments.all.count == 2)
        #expect(CategorySelection(assignments: assignments, key: first, order: [meeting, focus, health])
                == CategorySelection(series: focus))
    }

    @Test func choosingForTheSeriesClearsThisOccurrencesOwn() {
        var selection = CategorySelection(series: meeting, occurrence: focus)
        #expect(selection.category == focus)
        selection.choose(health, scope: .series)
        #expect(selection == CategorySelection(series: health))
        selection.toggle(health, scope: .series)
        #expect(selection.category == nil)
    }

    @Test func anOccurrenceFallsBackToTheSeriesCategory() {
        var selection = CategorySelection(series: meeting)
        #expect(selection.isInherited(meeting, scope: .occurrence))
        #expect(selection.chosen(scope: .occurrence) == meeting)
        selection.toggle(meeting, scope: .occurrence)
        #expect(selection == CategorySelection(series: meeting))
        selection.toggle(focus, scope: .occurrence)
        #expect(selection.category == focus && selection.series == meeting)
        selection.toggle(focus, scope: .occurrence)
        #expect(selection.category == meeting)
        selection.choose(focus, scope: .occurrence)
        selection.choose(meeting, scope: .occurrence)
        #expect(selection.occurrence == nil)
        #expect(CategorySelection(series: meeting, occurrence: meeting).occurrence == nil)
    }

    /// Writing a choice replaces everything older data stored for the event at both levels.
    @Test func writingAChoiceReplacesEveryStoredCategory() {
        var assignments = CategoryAssignments([
            CategoryAssignment(categoryID: meeting, externalID: "series", occurrenceStart: nil),
            CategoryAssignment(categoryID: health, externalID: "series", occurrenceStart: nil),
            CategoryAssignment(categoryID: focus, externalID: "series", occurrenceStart: monday),
            CategoryAssignment(categoryID: travel, externalID: "series", occurrenceStart: nextMonday)
        ])
        let order = [meeting, focus, health, travel]
        let chosen = CategorySelection(series: focus)
        for change in assignments.changes(to: chosen, for: first) { assignments.apply(change, to: first) }
        #expect(assignments.seriesCategoryIDs(of: "series") == [focus])
        #expect(assignments.occurrenceCategoryIDs(of: first).isEmpty)
        #expect(assignments.categoryID(for: first, order: order) == focus)
        // Another occurrence's own choice stays (unless it is a category the series write itself adds or removes,
        // which `unassign`/`assign` at series scope clear from every occurrence, as before).
        #expect(assignments.categoryID(for: second, order: order) == travel)
        #expect(assignments.changes(to: chosen, for: first).isEmpty)
        // None: nothing stays.
        for change in assignments.changes(to: CategorySelection(), for: first) { assignments.apply(change, to: first) }
        #expect(assignments.categoryID(for: first, order: order) == nil)
    }

    @Test func writingAnOccurrenceChoiceKeepsTheSeries() {
        var assignments = CategoryAssignments()
        assignments.assign(meeting, to: first, scope: .series)
        let order = [meeting, focus, health]
        var selection = CategorySelection(assignments: assignments, key: first, order: order)
        selection.choose(focus, scope: .occurrence)
        for change in assignments.changes(to: selection, for: first) { assignments.apply(change, to: first) }
        #expect(assignments.categoryID(for: first, order: order) == focus)
        #expect(assignments.categoryID(for: second, order: order) == meeting)
        #expect(CategorySelection(assignments: assignments, key: first, order: order) == selection)
    }
}
