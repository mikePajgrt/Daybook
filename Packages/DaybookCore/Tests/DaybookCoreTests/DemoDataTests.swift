import Foundation
import Testing
@testable import DaybookCore

@Suite struct DemoDataTests {
    let cal = TestCalendar.prague()
    let november = TestCalendar.date(2026, 11, 17)

    @Test func calendarsCoverEveryAccountKindTheProductPromises() {
        let kinds = Set(DemoData.calendars.map(\.sourceKind))
        #expect(kinds.isSuperset(of: [.icloud, .exchange, .google]))
        #expect(DemoData.calendars.contains { $0.sourceKind == .google && $0.isShared })
        #expect(Set(DemoData.calendars.map(\.id)).count == DemoData.calendars.count)
    }

    @Test func eventsReferenceKnownCalendarsAndHavePositiveLength() {
        let ids = Set(DemoData.calendars.map(\.id))
        let events = DemoData.events(month: november, calendar: cal)
        #expect(!events.isEmpty)
        #expect(events.allSatisfy { ids.contains($0.calendarID) && $0.end > $0.start })
        #expect(Set(events.map(\.key)).count == events.count)
    }

    @Test func generationIsDeterministic() {
        #expect(DemoData.events(month: november, calendar: cal) == DemoData.events(month: november, calendar: cal))
    }

    @Test func monthIsDenseEnoughToExerciseTheLayout() {
        let weeks = MonthLayout.layout(month: november,
                                       events: DemoData.events(month: november, calendar: cal), calendar: cal)
        #expect(weeks.contains { !$0.spans.isEmpty })
        #expect(weeks.contains { $0.spans.contains { $0.continuesAfter } } ||
                weeks.contains { $0.laneCount >= 1 })
        #expect((weeks.map(\.rowCount).max() ?? 0) >= 7)
        let weekdaysInMonth = weeks.flatMap(\.days).filter { $0.isInMonth && !cal.isDateInWeekend($0.date) }
        #expect(weekdaysInMonth.allSatisfy { !$0.timed.isEmpty })
    }

    @Test func todayHasAnOverlapClusterOfThree() {
        let events = DemoData.events(month: november, calendar: cal)
        let placements = TimeGridLayout.layout(day: november, events: events, calendar: cal)
        let cluster = placements.filter { $0.columnCount == 3 }
        #expect(cluster.count == 3)
        #expect(Set(cluster.map(\.column)) == [0, 1, 2])
        #expect(cluster.contains { $0.event.location != nil })
    }

    @Test func anEventCrossesMidnightInTheWeekOfToday() {
        let events = DemoData.events(month: november, calendar: cal)
        let next = TimeGridLayout.layout(day: TestCalendar.date(2026, 11, 20), events: events, calendar: cal)
        #expect(next.contains { $0.continuesBefore })
    }

    @Test func theWeekOfTodayNeedsTwoAllDayLanes() {
        let events = DemoData.events(month: november, calendar: cal)
        let week = Period.days(in: Period.interval(.week, containing: november, calendar: cal), calendar: cal)
        let segments = TimeGridLayout.allDaySegments(days: week, events: events, calendar: cal)
        #expect(Set(segments.map(\.lane)) == [0, 1])
    }

    @Test func theDesignReviewEventCarriesEveryDetail() throws {
        let event = try #require(DemoData.events(month: november, calendar: cal).first { $0.key.externalID == "demo-api" })
        #expect(event.url != nil && event.notes != nil && event.location != nil)
        #expect(event.alert == AlertOffset(minutesBefore: 15))
        #expect(event.attendees.count == 4)
        #expect(Set(event.attendees.map(\.status)).isSuperset(of: [.accepted, .declined, .tentative, .pending]))
        #expect(event.attendees.contains { $0.isOrganizer })
    }

    @Test func aWeeklySeriesRunsThroughTheMonth() {
        let store = DemoData.store(month: november, calendar: cal)
        let interval = DateInterval(start: TestCalendar.date(2026, 11, 1), end: TestCalendar.date(2026, 12, 1))
        let plan = store.events(in: interval, calendarIDs: Set(DemoData.calendars.map(\.id)))
            .filter { $0.key.externalID == DemoData.seriesID }
        #expect(plan.map { cal.component(.day, from: $0.start) } == [2, 9, 16, 23, 30])
        #expect(plan.allSatisfy { $0.isRecurring && $0.title == "Týdenní plán" && !$0.attendees.isEmpty })
    }

    @Test func theStoreOffersSourcesAndADefaultCalendar() {
        let store = DemoData.store(month: november, calendar: cal)
        #expect(Set(store.sources().map(\.kind)) == [.icloud, .exchange, .google])
        #expect(store.defaultCalendarID() == "demo-work")
    }

    @Test func readOnlyDemoCalendarsGiveReadOnlyEvents() {
        let store = DemoData.store(month: november, calendar: cal)
        let interval = DateInterval(start: TestCalendar.date(2026, 11, 17), end: TestCalendar.date(2026, 11, 18))
        let holiday = store.events(in: interval, calendarIDs: ["demo-holidays"])
        #expect(!holiday.isEmpty && holiday.allSatisfy { !$0.isEditable })
    }

    // MARK: Categories

    private func categoryName(_ store: InMemoryCategoryStore, _ key: EventKey) -> String? {
        store.category(for: key)?.name
    }

    @Test func fiveCategoriesInOrder() {
        let store = DemoData.categoryStore(month: november, calendar: cal)
        #expect(store.categories().map(\.name) == ["Porady", "Soustředěná práce", "Děti", "Cestování", "Zdraví"])
        #expect(store.categories().allSatisfy { CategorySymbols.offered.contains($0.symbol) })
        #expect(Set(DemoData.categories.map(\.id)).count == 5)
    }

    @Test func theDetailedEventHasACategoryAndSomeEventsHaveNone() throws {
        let store = DemoData.categoryStore(month: november, calendar: cal)
        let events = DemoData.events(month: november, calendar: cal)
        let api = try #require(events.first { $0.key.externalID == DemoData.detailedEventID })
        #expect(categoryName(store, api.key) == "Porady")
        #expect(events.contains { store.category(for: $0.key) == nil })
        #expect(events.filter { store.category(for: $0.key) != nil }.count >= 20)
    }

    /// One category per event: nothing in the demo needs resolving.
    @Test func noDemoEventStoresTwoCategoriesAtOneLevel() {
        let assignments = DemoData.categoryStore(month: november, calendar: cal).assignments()
        for event in DemoData.events(month: november, radius: DemoData.monthRadius, calendar: cal) {
            #expect(assignments.seriesCategoryIDs(of: event.key.externalID).count <= 1, "\(event.title)")
            #expect(assignments.occurrenceCategoryIDs(of: event.key).count <= 1, "\(event.title)")
        }
    }

    @Test func theSeriesHasASeriesAndAnOccurrenceAssignment() {
        let calendarStore = DemoData.store(month: november, calendar: cal)
        let store = DemoData.categoryStore(month: november, calendar: cal)
        let interval = DateInterval(start: TestCalendar.date(2026, 11, 1), end: TestCalendar.date(2026, 12, 1))
        let plan = calendarStore.events(in: interval, calendarIDs: Set(DemoData.calendars.map(\.id)))
            .filter { $0.key.externalID == DemoData.seriesID }
        // The third occurrence's own category overrides the series' there.
        let focused = plan.filter { categoryName(store, $0.key) == "Soustředěná práce" }
        #expect(focused.map { cal.component(.day, from: $0.start) } == [16])
        #expect(plan.filter { categoryName(store, $0.key) == "Porady" }.count == plan.count - 1)
        let scopes = Set(store.assignments().all.filter { $0.externalID == DemoData.seriesID }.map(\.scope))
        #expect(scopes == [.series, .occurrence])
    }

    @Test func aReadOnlyEventHasACategory() throws {
        let store = DemoData.categoryStore(month: november, calendar: cal)
        let events = DemoData.events(month: november, calendar: cal)
        let outage = try #require(events.first { $0.key.externalID == DemoData.readOnlyCategorizedEventID })
        #expect(DemoData.calendars.first { $0.id == outage.calendarID }?.isReadOnly == true)
        #expect(store.category(for: outage.key) != nil)
    }

    @Test func categoryAssignmentsAreDeterministic() {
        let a = DemoData.categoryStore(month: november, calendar: cal).assignments()
        let b = DemoData.categoryStore(month: november, calendar: cal).assignments()
        #expect(a == b)
    }

    @Test func neighbouringMonthsHaveEventsKeyedApart() {
        let central = DemoData.events(month: november, calendar: cal)
        let all = DemoData.events(month: november, radius: 3, calendar: cal)
        #expect(Set(all.map(\.key)).count == all.count)
        #expect(Set(central.map(\.key)).isSubset(of: Set(all.map(\.key))))
        let august = all.filter { cal.component(.month, from: $0.start) == 8 }
        let february = all.filter { cal.component(.month, from: $0.start) == 2 }
        #expect(!august.isEmpty && !february.isEmpty)
        #expect(all.filter { $0.key.externalID == DemoData.detailedEventID }.count == 1)
    }

    // MARK: English

    @Test func theLanguageFollowsTheAppsLocalization() {
        #expect(DemoData.Language(localization: "en") == .english)
        #expect(DemoData.Language(localization: "en-GB") == .english)
        #expect(DemoData.Language(localization: "cs") == .czech)
        #expect(DemoData.Language(localization: nil) == .czech)
    }

    /// Every word of the demo content has an English counterpart: no Czech in English captures.
    @Test func everyCzechTextHasAnEnglishCounterpart() {
        let events = DemoData.events(month: november, radius: DemoData.monthRadius, calendar: cal)
        let texts = events.flatMap { [$0.title, $0.location, $0.notes] + $0.attendees.map(\.name) }.compactMap { $0 }
            + DemoData.calendars.map(\.title) + DemoData.categories.flatMap { [$0.name] + $0.prefixes }
        for text in Set(texts) { #expect(DemoData.english[text] != nil, "\(text)") }
    }

    /// The same events at the same times in the same calendars, only the words differ.
    @Test func theEnglishMonthIsTheCzechMonthTranslated() {
        let czech = DemoData.events(month: november, radius: DemoData.monthRadius, calendar: cal)
        let english = DemoData.events(month: november, radius: DemoData.monthRadius, calendar: cal, language: .english)
        let byKey = Dictionary(uniqueKeysWithValues: english.map { ($0.key, $0) })
        #expect(english.count == czech.count)
        for event in czech {
            let other = byKey[event.key]
            #expect(other?.title == DemoData.english[event.title], "\(event.title)")
            #expect(other?.calendarID == event.calendarID && other?.start == event.start && other?.end == event.end)
            #expect(other?.status == event.status && other?.recurrence == event.recurrence)
        }
        let store = DemoData.store(month: november, calendar: cal, language: .english)
        #expect(store.calendars().map(\.title) == ["Work", "Personal", "Public holidays", "Family", "Product team"])
    }

    @Test func englishCategoriesKeepTheirAssignmentsColoursAndPrefixes() throws {
        let czech = DemoData.categoryStore(month: november, calendar: cal)
        let english = DemoData.categoryStore(month: november, calendar: cal, language: .english)
        #expect(english.categories().map(\.name) == ["Meetings", "Focus time", "Kids", "Travel", "Health"])
        #expect(english.categories().map(\.id) == czech.categories().map(\.id))
        #expect(english.categories().map(\.color) == czech.categories().map(\.color))
        #expect(english.assignments() == czech.assignments())
        let kids = try #require(english.categories().first { $0.id == DemoData.childrenCategoryID })
        #expect(kids.prefixes == ["Jake:", "Emma:"])
        // The prefixes still name the children's events.
        let events = DemoData.events(month: november, calendar: cal, language: .english)
        #expect(events.contains { $0.title.hasPrefix("Emma:") } && events.contains { $0.title.hasPrefix("Jake:") })
    }
}
