import Foundation

/// One alert Daybook will post: an event's own alert time (spec 6.2).
public struct PlannedAlert: Equatable, Sendable {
    /// Stable across plans (`AlertPlan.identifier`): the notification request's identifier.
    public let id: String
    public let fireDate: Date
    public let event: EventInfo

    public init(id: String, fireDate: Date, event: EventInfo) {
        self.id = id
        self.fireDate = fireDate
        self.event = event
    }
}

/// Which alerts Daybook posts (spec 6.2): the alert times of visible events that are still ahead, nearest first,
/// at most `limit`. Visibility is the rule outside the app (`VisibilityRule.isVisible(_:)`): the bar's eye never
/// reaches a plan, so a category marked hidden never alerts.
public enum AlertPlan {
    /// iOS keeps at most 64 pending notification requests per app; four stay free.
    public static let limit = 60
    /// Every Daybook request identifier starts so; requests without it are never touched.
    public static let idPrefix = "daybook.alert/"
    /// Events are read from a day back (alerts after an event's start) to this many days ahead. An alert set
    /// further ahead of its event is planned once the event comes within the window.
    public static let readAheadDays = 35
    /// A plan is renewed after this long while the app runs, when it is not full.
    public static let renewal: TimeInterval = 6 * 3600

    public static func readWindow(now: Date, calendar: Calendar) -> DateInterval {
        let end = calendar.date(byAdding: .day, value: readAheadDays, to: now)
            ?? now.addingTimeInterval(Double(readAheadDays) * 86400)
        return DateInterval(start: now.addingTimeInterval(-86400), end: end)
    }

    /// `daybook.alert/<occurrence start>/<fire time>/<external id>`, times in whole seconds since 1970. The id goes
    /// last, so any character in it is harmless.
    public static func identifier(for key: EventKey, fireDate: Date) -> String {
        "\(idPrefix)\(seconds(key.occurrenceStart))/\(seconds(fireDate))/\(key.externalID)"
    }

    static func seconds(_ date: Date) -> Int { Int(date.timeIntervalSince1970.rounded(.down)) }

    /// The plan: each alert of each visible event that goes off after `now`, sorted by time then identifier, the
    /// first `limit`. A fixed-time alert that every occurrence of a series carries is planned once, with the
    /// earliest occurrence read, as EventKit fires it once.
    public static func make(events: [EventInfo], rule: VisibilityRule, now: Date, limit: Int = Self.limit) -> [PlannedAlert] {
        let ordered = events.sorted {
            ($0.key.occurrenceStart, $0.key.externalID) < ($1.key.occurrenceStart, $1.key.externalID)
        }
        var ids = Set<String>()
        var fixed = Set<FixedAlert>()
        var planned: [PlannedAlert] = []
        for event in ordered where !event.alerts.isEmpty && rule.isVisible(event) {
            for alert in event.alerts {
                let fire = alert.fireDate(start: event.start)
                guard fire > now else { continue }
                if case .absolute = alert,
                   !fixed.insert(FixedAlert(externalID: event.key.externalID, fireDate: fire)).inserted { continue }
                let id = identifier(for: event.key, fireDate: fire)
                guard ids.insert(id).inserted else { continue }
                planned.append(PlannedAlert(id: id, fireDate: fire, event: event))
            }
        }
        return Array(planned.sorted { ($0.fireDate, $0.id) < ($1.fireDate, $1.id) }.prefix(max(0, limit)))
    }

    /// When a running app plans again by itself: a full plan halfway through (the alerts after it need their turn),
    /// otherwise after `renewal`; never sooner than a minute.
    public static func nextReplan(after planned: [PlannedAlert], now: Date, limit: Int = Self.limit) -> Date {
        let regular = now.addingTimeInterval(renewal)
        guard limit > 0, planned.count >= limit else { return regular }
        return max(now.addingTimeInterval(60), min(regular, planned[limit / 2].fireDate))
    }

    private struct FixedAlert: Hashable {
        let externalID: String
        let fireDate: Date
    }
}
