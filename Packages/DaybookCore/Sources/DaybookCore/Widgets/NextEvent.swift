import Foundation

/// The event a widget calls "next" (spec 5.2). Always one of the visible events with a time; an all-day
/// event is never next. The caller passes only visible events (`WidgetSource`).
public enum NextEvent {
    /// Which rule picked the event; a face words its heading by it.
    public enum Reason: Equatable, Sendable {
        /// Rule 1: the nearest event today that has not started.
        case laterToday
        /// Rule 2: nothing later today, so an event in progress.
        case inProgress
        /// Rule 3: nothing today, so tomorrow's first event.
        case tomorrow
    }

    public struct Pick: Equatable, Sendable {
        public let event: EventInfo
        public let reason: Reason

        public init(event: EventInfo, reason: Reason) {
            self.event = event
            self.reason = reason
        }
    }

    /// The rules in order; `nil` is rule 4 ("Nic v plánu"). An event starting exactly at `now` is in progress;
    /// one ending exactly at `now` is over. Of several in progress, the one that started last.
    public static func pick(from events: [EventInfo], now: Date, calendar: Calendar) -> Pick? {
        let timed = events.filter { !$0.isAllDay }.sorted(by: chronological)
        let today = WidgetDay(now, calendar: calendar)
        let tomorrow = WidgetDay(today.end, calendar: calendar)
        if let later = timed.first(where: { $0.start > now && $0.start < today.end }) {
            return Pick(event: later, reason: .laterToday)
        }
        if let running = timed.filter({ $0.start <= now && now < $0.end }).min(by: startedLater) {
            return Pick(event: running, reason: .inProgress)
        }
        if let first = timed.first(where: { tomorrow.starts($0) }) {
            return Pick(event: first, reason: .tomorrow)
        }
        return nil
    }

    /// The timed events after `pick` on its day (today, or tomorrow for rule 3) that are not over at `now`,
    /// chronological: the small widget's further rows.
    public static func following(_ pick: Pick, in events: [EventInfo], now: Date, calendar: Calendar) -> [EventInfo] {
        let today = WidgetDay(now, calendar: calendar)
        let day = pick.reason == .tomorrow ? WidgetDay(today.end, calendar: calendar) : today
        return events
            .filter { !$0.isAllDay && $0.key != pick.event.key && $0.end > now && $0.start < day.end
                && chronological(pick.event, $0) }
            .sorted(by: chronological)
    }

    /// Start, end, title, id: a total order, so the same events always give the same pick and rows.
    static func chronological(_ a: EventInfo, _ b: EventInfo) -> Bool {
        (a.start, a.end, a.title, a.key.externalID) < (b.start, b.end, b.title, b.key.externalID)
    }

    /// Of events in progress: the later start first, then chronological.
    static func startedLater(_ a: EventInfo, _ b: EventInfo) -> Bool {
        a.start != b.start ? a.start > b.start : chronological(a, b)
    }
}

/// One calendar day, for deciding which events belong to it.
struct WidgetDay {
    let start: Date
    let end: Date

    init(_ date: Date, calendar: Calendar) {
        start = calendar.startOfDay(for: date)
        end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
    }

    /// A timed event that overlaps the day; a zero-length one when it starts in it.
    func touches(_ event: EventInfo) -> Bool {
        event.start == event.end ? starts(event) : (event.start < end && event.end > start)
    }

    /// An event that starts in the day.
    func starts(_ event: EventInfo) -> Bool { start <= event.start && event.start < end }

    /// An all-day event that covers the day (`MonthLayout.dayRange`).
    func covers(_ event: EventInfo, calendar: Calendar) -> Bool {
        MonthLayout.dayRange(of: event, calendar: calendar).contains(start)
    }
}
