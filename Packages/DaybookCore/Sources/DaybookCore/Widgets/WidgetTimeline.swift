import Foundation

/// When a widget's content may change (spec 5.4). Content is decided by the instant (next event, what is
/// over), so a timeline needs an entry at now, at every start and end of a visible timed event before
/// midnight, and at midnight; after midnight WidgetKit asks for a new timeline. Built from visible events
/// only, so a hidden event adds no entry.
public enum WidgetTimeline {
    /// Sorted, each instant once, none before `now`, none after the next midnight; starts and ends rounded up to
    /// their whole minute, so a day has at most one entry a minute.
    public static func entryDates(for events: [EventInfo], now: Date, calendar: Calendar) -> [Date] {
        let midnight = nextMidnight(after: now, calendar: calendar)
        let changes = events.filter { !$0.isAllDay }
            .flatMap { [$0.start, $0.end] }
            .filter { now < $0 && $0 < midnight }
            .map(wholeMinute(atOrAfter:))
        return Set([now, midnight] + changes).sorted()
    }

    /// The whole minute at or after `date`. A widget's content changes only where some start or end is at or before
    /// the instant; for a whole minute `m`, `c <= m` exactly when `wholeMinute(atOrAfter: c) <= m`, so every whole
    /// minute shows what it showed without the rounding (at most 59 seconds late in between).
    static func wholeMinute(atOrAfter date: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded(.up) * 60)
    }

    /// The local midnight that ends the day of `now`.
    public static func nextMidnight(after now: Date, calendar: Calendar) -> Date {
        WidgetDay(now, calendar: calendar).end
    }
}
