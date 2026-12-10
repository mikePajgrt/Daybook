import Foundation

/// As many rows as fit, and how many did not: a widget has a fixed size, so its last row says how many more
/// there are (spec 5.3, the stated exception to The Nothing Hidden Rule).
public struct AgendaFit: Equatable, Sendable {
    public let rows: [EventInfo]
    public let hiddenCount: Int

    public init(rows: [EventInfo], hiddenCount: Int) {
        self.rows = rows
        self.hiddenCount = hiddenCount
    }
}

/// Today in the lock-screen agenda and the medium widget: timed events touching today that are not over,
/// and all-day events covering today. Built from visible events only.
public struct TodayAgenda: Equatable, Sendable {
    /// Chronological.
    public let timed: [EventInfo]
    /// By title.
    public let allDay: [EventInfo]

    public init(events: [EventInfo], now: Date, calendar: Calendar) {
        let today = WidgetDay(now, calendar: calendar)
        timed = events.filter { !$0.isAllDay && today.touches($0) && $0.end > now }.sorted(by: NextEvent.chronological)
        allDay = events.filter { $0.isAllDay && today.covers($0, calendar: calendar) }.sorted(by: Self.byTitle)
    }

    public var count: Int { timed.count + allDay.count }
    public var isEmpty: Bool { count == 0 }

    /// The first `rows`: timed events win, all-day ones take the rows left; the all-day ones that fit are drawn
    /// on top, as the app draws a day.
    public func fitting(_ rows: Int) -> AgendaFit {
        let shownTimed = Array(timed.prefix(max(0, rows)))
        let shownAllDay = Array(allDay.prefix(max(0, rows - shownTimed.count)))
        return AgendaFit(rows: shownAllDay + shownTimed, hiddenCount: count - shownTimed.count - shownAllDay.count)
    }

    /// The lock screen's "Dnešní agenda" (spec 5.2): at most `lines` rows, no count. Today's timed events that are
    /// not over; only when none is left, the all-day ones. Never both: decided at `now`, so once the day's last timed
    /// event ends (an entry of `WidgetTimeline`) the all-day events come back.
    public func lockScreen(lines: Int = 3) -> [EventInfo] {
        Array((timed.isEmpty ? allDay : timed).prefix(max(0, lines)))
    }

    /// Title, then id, then start: a total order for all-day events.
    static func byTitle(_ a: EventInfo, _ b: EventInfo) -> Bool {
        (a.title, a.key.externalID, a.start) < (b.title, b.key.externalID, b.start)
    }
}

/// One day of the large agenda: all-day events first (by title), then timed ones (chronological).
public struct AgendaDay: Equatable, Sendable {
    /// Local midnight.
    public let day: Date
    public let events: [EventInfo]

    public init(day: Date, events: [EventInfo]) {
        self.day = day
        self.events = events
    }
}

/// The days that fit, and how many events did not.
public struct DaysFit: Equatable, Sendable {
    public let days: [AgendaDay]
    public let hiddenCount: Int

    public init(days: [AgendaDay], hiddenCount: Int) {
        self.days = days
        self.hiddenCount = hiddenCount
    }
}

/// The large agenda (spec 5.3): today and the next days while there is room, each with its heading. Today is
/// always first, also when it is empty ("Nic v plánu"); later days without events are left out. A timed event
/// belongs to the day it starts on, and to today while it runs; today keeps only what is not over.
public struct DaysAgenda: Equatable, Sendable {
    /// Today and the six days after it.
    public static let dayCount = 7

    public let days: [AgendaDay]

    public init(events: [EventInfo], now: Date, calendar: Calendar, dayCount: Int = Self.dayCount) {
        var days: [AgendaDay] = []
        var day = WidgetDay(now, calendar: calendar)
        for offset in 0..<dayCount {
            let allDay = events.filter { $0.isAllDay && day.covers($0, calendar: calendar) }.sorted(by: TodayAgenda.byTitle)
            let timed = events.filter {
                !$0.isAllDay && (offset == 0 ? day.touches($0) && $0.end > now : day.starts($0))
            }.sorted(by: NextEvent.chronological)
            if offset == 0 || !(allDay.isEmpty && timed.isEmpty) {
                days.append(AgendaDay(day: day.start, events: allDay + timed))
            }
            day = WidgetDay(day.end, calendar: calendar)
        }
        self.days = days
    }

    public var count: Int { days.reduce(0) { $0 + $1.events.count } }

    /// The first `rows` events across the days in order. A day none of whose events fit is left out; an empty
    /// today stays (it says "Nic v plánu"), a busy today that does not fit does not.
    public func fitting(_ rows: Int) -> DaysFit {
        var left = max(0, rows)
        var shown: [AgendaDay] = []
        for day in days {
            let taken = Array(day.events.prefix(left))
            left -= taken.count
            if !taken.isEmpty || day.events.isEmpty {
                shown.append(AgendaDay(day: day.day, events: taken))
            }
        }
        return DaysFit(days: shown, hiddenCount: count - shown.reduce(0) { $0 + $1.events.count })
    }
}
