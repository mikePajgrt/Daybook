import CoreGraphics
import DaybookCore
import EventKit
import Foundation

/// The event store, carried into a read off the main thread. EventKit's reads are thread-safe.
private struct StoreBox: @unchecked Sendable {
    let store: EKEventStore
}

/// `CalendarStore` over the system calendar database.
///
/// A thin translation between EventKit and the package's value types. It cannot be unit-tested
/// (EventKit is never called from automated tests); the logic it relies on, such as draft validation
/// and the defaults, lives in `DaybookCore` and is tested there.
final class EventKitCalendarStore: CalendarStore {
    private let store = EKEventStore()
    private let continuation: AsyncStream<Void>.Continuation
    private var observer: NSObjectProtocol?
    let changes: AsyncStream<Void>

    init() {
        let (stream, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        self.changes = stream
        self.continuation = continuation
        observer = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { _ in continuation.yield() }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    var access: CalendarAccess {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: return .granted
        case .notDetermined: return .notDetermined
        default: return .denied
        }
    }

    func requestAccess() async -> CalendarAccess {
        guard access == .notDetermined else { return access }
        _ = try? await store.requestFullAccessToEvents()
        return access
    }

    func calendars() -> [CalendarInfo] {
        guard access == .granted else { return [] }
        return store.calendars(for: .event).map(EventKitEvents.info(for:))
    }

    func events(in interval: DateInterval, calendarIDs: Set<String>) -> [EventInfo] {
        guard access == .granted else { return [] }
        let wanted = store.calendars(for: .event).filter { calendarIDs.contains($0.calendarIdentifier) }
        guard !wanted.isEmpty else { return [] }
        return EventKitEvents.read(interval, calendars: wanted, in: store)
    }

    /// Reads off the main thread. `EKEventStore` may be read from any thread; the box only tells
    /// the compiler so. Callers keep each interval within four years (EventKit's predicate limit).
    func reader() -> EventReader {
        guard access == .granted else { return { _ in [] } }
        let box = StoreBox(store: store)
        return { interval in
            let calendars = box.store.calendars(for: .event)
            guard !calendars.isEmpty else { return [] }
            return EventKitEvents.read(interval, calendars: calendars, in: box.store)
        }
    }

    /// `reader()` with the events' alerts, for the alert planner (`AlertScheduler`). Off the main thread too.
    func alertReader() -> EventReader {
        guard access == .granted else { return { _ in [] } }
        let box = StoreBox(store: store)
        return { interval in
            let calendars = box.store.calendars(for: .event)
            guard !calendars.isEmpty else { return [] }
            return EventKitEvents.read(interval, calendars: calendars, in: box.store, withAlerts: true)
        }
    }

    // MARK: - Writing

    func sources() -> [SourceInfo] {
        guard access == .granted else { return [] }
        return store.sources.map { source in
            SourceInfo(id: source.sourceIdentifier, title: source.title, kind: EventKitEvents.kind(of: source),
                       allowsCalendars: source.sourceType != .subscribed && source.sourceType != .birthdays)
        }
    }

    func defaultCalendarID() -> String? {
        guard access == .granted else { return nil }
        return store.defaultCalendarForNewEvents?.calendarIdentifier
    }

    @discardableResult
    func createEvent(_ draft: EventDraft) throws -> EventInfo {
        try check(draft)
        let event = EKEvent(eventStore: store)
        try apply(draft, to: event, original: nil)
        try perform { try store.save(event, span: .thisEvent, commit: true) }
        return EventKitEvents.info(for: event)
    }

    @discardableResult
    func updateEvent(_ event: EventInfo, with draft: EventDraft, span: EditSpan) throws -> EventKey {
        try check(draft)
        guard let target = systemEvent(for: event) else { throw CalendarStoreError.eventNotFound }
        guard target.calendar?.allowsContentModifications ?? false else { throw CalendarStoreError.calendarReadOnly }
        try apply(draft, to: target, original: event)
        // A rule cannot change for one occurrence; EventKit applies it from the occurrence onward.
        let effective: EditSpan = draft.recurrence == event.recurrence ? span : .futureEvents
        try perform { try store.save(target, span: Self.ekSpan(effective), commit: true) }
        // "This and future events" from a later occurrence detaches it into a new series with its own id.
        let saved = EventKitEvents.externalID(of: target)
        return EventKey(externalID: saved.isEmpty ? event.key.externalID : saved,
                        occurrenceStart: target.occurrenceDate ?? target.startDate ?? draft.start)
    }

    func deleteEvent(_ event: EventInfo, span: EditSpan) throws {
        guard let target = systemEvent(for: event) else { throw CalendarStoreError.eventNotFound }
        guard target.calendar?.allowsContentModifications ?? false else { throw CalendarStoreError.calendarReadOnly }
        try perform { try store.remove(target, span: Self.ekSpan(span), commit: true) }
    }

    @discardableResult
    func createCalendar(_ draft: CalendarDraft) throws -> CalendarInfo {
        let problems = draft.problems
        guard problems.isEmpty else { throw CalendarStoreError.invalidCalendar(problems) }
        guard let source = store.sources.first(where: { $0.sourceIdentifier == draft.sourceID }) else {
            throw CalendarStoreError.sourceNotFound
        }
        let offered = SourceInfo(id: source.sourceIdentifier, title: source.title, kind: EventKitEvents.kind(of: source))
        guard offered.offersCalendarCreation else { throw CalendarStoreError.sourceDoesNotAllowCalendars }
        let calendar = EKCalendar(for: .event, eventStore: store)
        calendar.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        calendar.cgColor = Self.cgColor(draft.color)
        calendar.source = source
        try perform { try store.saveCalendar(calendar, commit: true) }
        return EventKitEvents.info(for: calendar)
    }

    func setColor(_ color: RGBA, ofCalendar id: String) throws {
        guard let calendar = store.calendar(withIdentifier: id) else { throw CalendarStoreError.calendarNotFound }
        calendar.cgColor = Self.cgColor(color)
        try perform { try store.saveCalendar(calendar, commit: true) }
    }

    // MARK: - System editor

    /// The store the system event editor needs.
    var eventStore: EKEventStore { store }

    /// The EventKit occurrence behind `info`: matched by external identifier and occurrence date
    /// among the events of its calendar around its displayed times.
    func systemEvent(for info: EventInfo) -> EKEvent? {
        guard access == .granted, let calendar = store.calendar(withIdentifier: info.calendarID) else { return nil }
        let predicate = store.predicateForEvents(withStart: info.start.addingTimeInterval(-1),
                                                 end: info.end.addingTimeInterval(1), calendars: [calendar])
        return store.events(matching: predicate).first {
            EventKitEvents.externalID(of: $0) == info.key.externalID
                && ($0.occurrenceDate ?? $0.startDate) == info.key.occurrenceStart
        }
    }

    // MARK: - Translation to EventKit

    private func check(_ draft: EventDraft) throws {
        let problems = draft.problems(calendar: .current)
        guard problems.isEmpty else { throw CalendarStoreError.invalidDraft(problems) }
        guard let calendar = store.calendar(withIdentifier: draft.calendarID) else {
            throw CalendarStoreError.calendarNotFound
        }
        guard calendar.allowsContentModifications else { throw CalendarStoreError.calendarReadOnly }
    }

    /// Copies the draft onto `event`. Recurrence and alarms are touched only when they changed,
    /// so a richer system rule or further alarms survive an unrelated edit.
    private func apply(_ draft: EventDraft, to event: EKEvent, original: EventInfo?) throws {
        let made = draft.makeEvent(key: EventKey(externalID: "", occurrenceStart: draft.start), calendar: .current)
        event.calendar = store.calendar(withIdentifier: draft.calendarID)
        event.title = made.title
        event.isAllDay = made.isAllDay
        event.timeZone = made.timeZoneID.flatMap(TimeZone.init(identifier:))
        event.startDate = made.start
        event.endDate = made.end
        event.location = made.location
        event.notes = made.notes
        event.url = made.url
        if original == nil || made.recurrence != original?.recurrence {
            event.recurrenceRules = made.recurrence.map { [Self.ekRule($0)] }
        }
        if original == nil || made.alert != original?.alert {
            event.alarms = made.alert.map { [EKAlarm(relativeOffset: -Double($0.minutesBefore) * 60)] }
        }
    }

    private func perform(_ write: () throws -> Void) throws {
        do {
            try write()
        } catch let error as CalendarStoreError {
            throw error
        } catch {
            throw CalendarStoreError.system(error.localizedDescription)
        }
    }

    private static func ekSpan(_ span: EditSpan) -> EKSpan {
        span == .thisEvent ? .thisEvent : .futureEvents
    }

    private static func ekRule(_ rule: RecurrenceRule) -> EKRecurrenceRule {
        let frequency: EKRecurrenceFrequency
        switch rule.frequency {
        case .daily: frequency = .daily
        case .weekly: frequency = .weekly
        case .monthly: frequency = .monthly
        case .yearly: frequency = .yearly
        }
        // The rule's end is a day; any start on that day counts, so end at its last instant.
        let end = rule.end.map { day -> EKRecurrenceEnd in
            let cal = Calendar.current
            let next = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: day)) ?? day
            return EKRecurrenceEnd(end: next.addingTimeInterval(-1))
        }
        return EKRecurrenceRule(recurrenceWith: frequency, interval: rule.interval, end: end)
    }

    private static func cgColor(_ c: RGBA) -> CGColor {
        CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: c.a)
    }
}
