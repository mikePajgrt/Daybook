import Foundation

/// Why a widget shows only "Otevřete Daybook" (spec 4.3, 5.1). One prompt for both; the reason is for the log.
public enum WidgetPrompt: Equatable, Sendable {
    /// The snapshot is missing, unreadable or of another version: nothing is known about what is hidden.
    case snapshot(UnknownSnapshot)
    /// The widget may not read the calendars.
    case calendarAccess(CalendarAccess)
}

/// What a widget may draw: only visible events, with what drawing them needs.
public struct WidgetData: Equatable, Sendable {
    /// Visible events of the read window, chronological.
    public let events: [EventInfo]
    public let rule: VisibilityRule
    /// In sidebar order.
    public let categories: [Category]
    public let calendars: [CalendarInfo]
    public let theme: ColorTheme
    public let appearance: AppearanceChoice

    /// For `WidgetSource.make` and the extension's fixed sample; `events` must already be visible.
    public init(events: [EventInfo], rule: VisibilityRule, categories: [Category], calendars: [CalendarInfo],
                theme: ColorTheme, appearance: AppearanceChoice) {
        self.events = events.sorted(by: NextEvent.chronological)
        self.rule = rule
        self.categories = categories
        self.calendars = calendars
        self.theme = theme
        self.appearance = appearance
    }

    public func category(for event: EventInfo) -> Category? {
        rule.categoryID(for: event).flatMap { id in categories.first { $0.id == id } }
    }

    public func calendar(_ id: String) -> CalendarInfo? { calendars.first { $0.id == id } }

    public func next(at now: Date, calendar: Calendar) -> NextEvent.Pick? {
        NextEvent.pick(from: events, now: now, calendar: calendar)
    }

    public func following(_ pick: NextEvent.Pick, at now: Date, calendar: Calendar) -> [EventInfo] {
        NextEvent.following(pick, in: events, now: now, calendar: calendar)
    }

    public func today(at now: Date, calendar: Calendar) -> TodayAgenda {
        TodayAgenda(events: events, now: now, calendar: calendar)
    }

    public func days(at now: Date, calendar: Calendar) -> DaysAgenda {
        DaysAgenda(events: events, now: now, calendar: calendar)
    }

    public func entryDates(at now: Date, calendar: Calendar) -> [Date] {
        WidgetTimeline.entryDates(for: events, now: now, calendar: calendar)
    }
}

/// A widget's content source: a prompt, or visible data. The only way from a snapshot reading, the calendar
/// access and EventKit's events to anything a widget draws, so an unknown snapshot can never show an event.
public enum WidgetSource: Equatable, Sendable {
    case prompt(WidgetPrompt)
    case ready(WidgetData)

    /// The data, or `nil` for a prompt.
    public var data: WidgetData? {
        if case .ready(let data) = self { return data }
        return nil
    }

    /// The events a widget reads: today and the six days after it (`DaysAgenda.dayCount`).
    public static func window(around now: Date, calendar: Calendar) -> DateInterval {
        let today = WidgetDay(now, calendar: calendar)
        let end = calendar.date(byAdding: .day, value: DaysAgenda.dayCount, to: today.start)
            ?? today.start.addingTimeInterval(Double(DaysAgenda.dayCount) * 86_400)
        return DateInterval(start: today.start, end: end)
    }

    /// `events` are everything EventKit returned for `window(around:)`; only those the snapshot's rule shows stay.
    public static func make(reading: SnapshotReading, access: CalendarAccess, calendars: [CalendarInfo],
                            events: [EventInfo]) -> WidgetSource {
        switch reading {
        case .unknown(let reason):
            return .prompt(.snapshot(reason))
        case .valid(let snapshot):
            guard access == .granted else { return .prompt(.calendarAccess(access)) }
            return .ready(WidgetData(events: snapshot.rule.visibleEvents(events), rule: snapshot.rule,
                                     categories: snapshot.categories, calendars: calendars,
                                     theme: snapshot.theme, appearance: snapshot.appearance))
        }
    }
}
