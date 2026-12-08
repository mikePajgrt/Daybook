import Foundation
import Testing
@testable import DaybookCore

fileprivate typealias Category = DaybookCore.Category

@Suite struct WidgetSourceTests {
    private let calendar = TestCalendar.prague()
    private let meetings = Category(name: "Porady", symbol: "person.2", order: 0)
    private let children = Category(name: "Děti", symbol: "figure.and.child.holdinghands", order: 1, isHidden: true)
    private let calendars = [
        CalendarInfo(id: "home", title: "Osobní", color: RGBA(hex: 0xff3b4f), sourceTitle: "iCloud", sourceKind: .icloud),
        CalendarInfo(id: "work", title: "Práce", color: RGBA(hex: 0x3b82ff), sourceTitle: "Exchange", sourceKind: .exchange)
    ]

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        TestCalendar.date(2026, 11, day, hour, minute)
    }

    private func event(_ id: String, _ start: Date, _ end: Date, calendar: String = "home", allDay: Bool = false,
                       status: EventStatus = .none) -> EventInfo {
        EventInfo(key: EventKey(externalID: id, occurrenceStart: start), calendarID: calendar, title: id,
                  start: start, end: end, isAllDay: allDay, status: status)
    }

    private func assigned(_ category: Category, _ id: String) -> CategoryAssignment {
        CategoryAssignment(categoryID: category.id, externalID: id, occurrenceStart: nil)
    }

    private func snapshot(hiddenCalendars: Set<String> = [], filter: CategoryFilter = CategoryFilter(),
                          hidesCanceled: Bool = false, assignments: [CategoryAssignment] = []) -> VisibilitySnapshot {
        let rule = VisibilityRule(calendars: VisibilityFilter(hiddenIDs: hiddenCalendars), categoryFilter: filter,
                                  categories: [meetings, children], assignments: CategoryAssignments(assignments),
                                  hidesCanceled: hidesCanceled)
        return VisibilitySnapshot(rule: rule, categories: [meetings, children], theme: .boss, appearance: .dark)
    }

    @Test func anUnknownSnapshotPromptsWhateverTheAccess() {
        for reason in [UnknownSnapshot.missing, .unreadable, .unsupportedVersion(2)] {
            #expect(WidgetSource.make(reading: .unknown(reason), access: .granted, calendars: calendars,
                                      events: [event("a", at(17, 11), at(17, 12))]) == .prompt(.snapshot(reason)))
        }
    }

    @Test func withoutCalendarAccessItPrompts() {
        for access in [CalendarAccess.denied, .notDetermined] {
            #expect(WidgetSource.make(reading: .valid(snapshot()), access: access, calendars: calendars,
                                      events: [event("a", at(17, 11), at(17, 12))]) == .prompt(.calendarAccess(access)))
        }
    }

    @Test func aPromptCarriesNoData() {
        #expect(WidgetSource.prompt(.snapshot(.missing)).data == nil)
    }

    @Test func readyDataCarriesTheThemeAppearanceCategoriesAndCalendars() throws {
        let standup = event("standup", at(17, 11), at(17, 12))
        let lunch = event("lunch", at(17, 9), at(17, 10))
        let source = WidgetSource.make(reading: .valid(snapshot(assignments: [assigned(meetings, "standup")])),
                                       access: .granted, calendars: calendars, events: [standup, lunch])
        let data = try #require(source.data)
        #expect(data.events == [lunch, standup])
        #expect(data.theme == .boss)
        #expect(data.appearance == .dark)
        #expect(data.category(for: standup) == meetings)
        #expect(data.category(for: lunch) == nil)
        #expect(data.calendar("work")?.title == "Práce")
    }

    @Test func theReadWindowIsTodayAndTheSixDaysAfter() {
        #expect(WidgetSource.window(around: at(17, 10), calendar: calendar) == DateInterval(start: at(17, 0), end: at(24, 0)))
    }

    /// Spec 7: a hidden event appears in no widget, whichever input hides it, at any instant of the day.
    @Test func aHiddenEventAppearsInNoWidget() throws {
        let visible = event("visible", at(17, 15), at(17, 16))
        let cases: [(VisibilitySnapshot, EventInfo)] = [
            (snapshot(hiddenCalendars: ["work"]), event("work", at(17, 11), at(17, 12), calendar: "work")),
            (snapshot(filter: CategoryFilter(hiddenIDs: [meetings.id]), assignments: [assigned(meetings, "standup")]),
             event("standup", at(17, 11), at(17, 12))),
            (snapshot(assignments: [assigned(children, "swim")]), event("swim", at(17, 11), at(17, 12))),
            (snapshot(filter: CategoryFilter(showsUncategorized: false), assignments: [assigned(meetings, "visible")]),
             event("loose", at(17, 11), at(17, 12))),
            (snapshot(hidesCanceled: true), event("called-off", at(17, 11), at(17, 12), status: .canceled)),
            (snapshot(hiddenCalendars: ["work"]), event("work-day", at(17, 0), at(18, 0), calendar: "work", allDay: true)),
            (snapshot(hiddenCalendars: ["work"]), event("work-tomorrow", at(18, 9), at(18, 10), calendar: "work"))
        ]
        let instants = [at(17, 8), at(17, 11, 30), at(17, 12, 30), at(17, 23), at(18, 8, 30)]
        for (snapshot, hidden) in cases {
            let source = WidgetSource.make(reading: .valid(snapshot), access: .granted, calendars: calendars,
                                           events: [hidden, visible])
            let data = try #require(source.data)
            #expect(data.events == [visible], "\(hidden.key.externalID)")
            for now in instants {
                var shown: [EventInfo] = []
                if let next = data.next(at: now, calendar: calendar) {
                    shown.append(next.event)
                    shown += data.following(next, at: now, calendar: calendar)
                }
                let today = data.today(at: now, calendar: calendar)
                shown += today.fitting(99).rows + today.lockScreen()
                shown += data.days(at: now, calendar: calendar).fitting(99).days.flatMap(\.events)
                #expect(!shown.contains(hidden), "\(hidden.key.externalID) at \(now)")
                let ownInstants = Set([hidden.start, hidden.end])
                    .subtracting([now, visible.start, visible.end, WidgetTimeline.nextMidnight(after: now, calendar: calendar)])
                #expect(Set(data.entryDates(at: now, calendar: calendar)).isDisjoint(with: ownInstants))
            }
        }
    }
}
