import CoreGraphics
import DaybookCore
import EventKit
import Foundation

/// EventKit's calendars and events as the package's value types, and the one way they are read. Shared by the
/// app (`EventKitCalendarStore`) and the widget extension, which reads but never writes. Not unit-tested:
/// automated tests never call EventKit.
enum EventKitEvents {
    /// `withAlerts` only for the alert planner: every other reader (the app's views, the widget extension) leaves
    /// `EventInfo.alerts` empty and never touches the alarms beyond the editor's first one. The planner's read also
    /// leaves out events without a stable identifier (`alertInfo(for:)`).
    static func read(_ interval: DateInterval, calendars: [EKCalendar], in store: EKEventStore,
                     withAlerts: Bool = false) -> [EventInfo] {
        let predicate = store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: calendars)
        return store.events(matching: predicate)
            .compactMap { withAlerts ? alertInfo(for: $0) : info(for: $0) }
            .sorted { ($0.start, $0.title) < ($1.start, $1.title) }
    }

    static func info(for calendar: EKCalendar) -> CalendarInfo {
        let kind = kind(of: calendar)
        let readOnly = !calendar.allowsContentModifications
        return CalendarInfo(id: calendar.calendarIdentifier,
                            title: calendar.title,
                            color: rgba(calendar.cgColor),
                            sourceTitle: calendar.source?.title ?? "",
                            sourceKind: kind,
                            isReadOnly: readOnly,
                            isShared: kind == .google && readOnly)
    }

    static func kind(of calendar: EKCalendar) -> SourceKind {
        if calendar.type == .subscription { return .subscribed }
        guard let source = calendar.source else { return .other }
        return kind(of: source)
    }

    static func kind(of source: EKSource) -> SourceKind {
        let title = source.title.lowercased()
        switch source.sourceType {
        case .local: return .local
        case .exchange: return .exchange
        case .mobileMe: return .icloud
        case .subscribed: return .subscribed
        case .calDAV:
            if title.contains("icloud") { return .icloud }
            if title.contains("google") || title.contains("gmail") { return .google }
            return .other
        default: return .other
        }
    }

    static func rgba(_ color: CGColor?) -> RGBA {
        guard let color,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let converted = color.converted(to: space, intent: .defaultIntent, options: nil),
              let c = converted.components, c.count >= 3
        else { return RGBA(r: 0.56, g: 0.56, b: 0.58) }
        return RGBA(r: Double(c[0]), g: Double(c[1]), b: Double(c[2]), a: c.count > 3 ? Double(c[3]) : 1)
    }

    static func externalID(of event: EKEvent) -> String {
        stableID(external: event.calendarItemExternalIdentifier, local: event.eventIdentifier) ?? ""
    }

    /// The identifier an event keeps from read to read: the calendar's external id, else EventKit's own; `nil` when
    /// it has neither. `info(for:)` then makes one up for the views, which differs at every read.
    static func stableID(external: String?, local: String?) -> String? {
        let id = external ?? local ?? ""
        return id.isEmpty ? nil : id
    }

    static func info(for event: EKEvent) -> EventInfo {
        let start = event.startDate ?? Date()
        let externalID = externalID(of: event)
        return EventInfo(key: EventKey(externalID: externalID.isEmpty ? UUID().uuidString : externalID,
                                       occurrenceStart: event.occurrenceDate ?? start),
                         calendarID: event.calendar?.calendarIdentifier ?? "",
                         title: event.title ?? "",
                         start: start,
                         end: event.endDate ?? start,
                         isAllDay: event.isAllDay,
                         location: event.location,
                         notes: event.notes,
                         url: event.url,
                         recurrence: event.recurrenceRules?.first.map(recurrence(of:)),
                         attendees: (event.attendees ?? []).map { attendee(of: $0, organizer: event.organizer) },
                         alert: event.alarms?.first { $0.absoluteDate == nil && $0.relativeOffset <= 0 }
                             .map { AlertOffset(minutesBefore: Int((-$0.relativeOffset / 60).rounded())) },
                         timeZoneID: event.isAllDay ? nil : event.timeZone?.identifier,
                         isEditable: event.calendar?.allowsContentModifications ?? false,
                         status: status(of: event.status))
    }

    /// `info(for:)` with every timed alert of the event (spec 6.1); `nil` for an event without a stable identifier,
    /// whose alert identifier would change at every plan and whose link a tap could not find.
    static func alertInfo(for event: EKEvent) -> EventInfo? {
        guard stableID(external: event.calendarItemExternalIdentifier, local: event.eventIdentifier) != nil else {
            return nil
        }
        var info = info(for: event)
        info.alerts = alerts(of: event)
        return info
    }

    /// The event's alarms that have a time: a fixed date, or an offset from the start. An alarm by place
    /// (arriving at or leaving a location) has no time of its own; the system keeps it, Daybook leaves it out.
    static func alerts(of event: EKEvent) -> [EventAlert] {
        (event.alarms ?? []).compactMap { alarm in
            guard alarm.proximity == .none, alarm.structuredLocation == nil else { return nil }
            if let date = alarm.absoluteDate { return .absolute(date) }
            return .relative(alarm.relativeOffset)
        }
    }

    static func status(of status: EKEventStatus) -> EventStatus {
        switch status {
        case .confirmed: .confirmed
        case .tentative: .tentative
        case .canceled: .canceled
        default: .none
        }
    }

    static func recurrence(of rule: EKRecurrenceRule) -> RecurrenceRule {
        let frequency: RecurrenceFrequency
        switch rule.frequency {
        case .daily: frequency = .daily
        case .weekly: frequency = .weekly
        case .monthly: frequency = .monthly
        case .yearly: frequency = .yearly
        @unknown default: frequency = .daily
        }
        return RecurrenceRule(frequency: frequency, interval: rule.interval,
                              end: rule.recurrenceEnd?.endDate.map { Calendar.current.startOfDay(for: $0) })
    }

    static func attendee(of participant: EKParticipant, organizer: EKParticipant?) -> Attendee {
        let address = participant.url.absoluteString
        let email = address.lowercased().hasPrefix("mailto:") ? String(address.dropFirst("mailto:".count)) : nil
        let status: AttendeeStatus
        switch participant.participantStatus {
        case .accepted: status = .accepted
        case .declined: status = .declined
        case .tentative: status = .tentative
        case .pending: status = .pending
        default: status = .unknown
        }
        return Attendee(name: participant.name, email: email, status: status,
                        isOrganizer: participant.participantRole == .chair || participant.url == organizer?.url,
                        isCurrentUser: participant.isCurrentUser)
    }
}
