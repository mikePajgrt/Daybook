import Foundation

/// Whether a plan may be made at all (spec 6.2, with the fail-closed rule of spec 4.3).
public enum AlertGate {
    public enum Decision: Equatable, Sendable {
        /// Read the events and plan.
        case plan
        /// Cancel every pending Daybook alert and plan nothing.
        case cancelAll
        /// Change nothing: neither read nor cancel.
        case leave
    }

    /// Off, without notification permission or without calendar access: nothing may stay pending. Categories read
    /// unreliably (an emergency store, a failed read, a synced store before its first import): Daybook cannot tell
    /// what the user hides, so everything is cancelled, as the snapshot file is deleted. Undecided (the iCloud account
    /// status has not come): the pending alerts were planned under a reliable verdict and stay, as the file stays.
    public static func decide(enabled: Bool, permitted: Bool, calendarAccess: CalendarAccess,
                              verdict: CategoryReadVerdict) -> Decision {
        guard enabled, permitted, calendarAccess == .granted else { return .cancelAll }
        switch verdict {
        case .reliable: return .plan
        case .unreliable: return .cancelAll
        case .undecided: return .leave
        }
    }
}

/// A request as far as comparing goes: its identifier and a fingerprint of what it says and when.
public struct AlertStamp: Hashable, Sendable {
    public let id: String
    public let fingerprint: String

    public init(id: String, fingerprint: String) {
        self.id = id
        self.fingerprint = fingerprint
    }
}

/// What to do to the system's pending requests so they match a plan. Only requests whose identifier starts with
/// `AlertPlan.idPrefix` are Daybook's; others are never removed.
public struct AlertChanges: Equatable, Sendable {
    /// Identifiers to remove, sorted.
    public let remove: [String]
    /// Identifiers to add, in the plan's order. Adding an identifier that is pending replaces it.
    public let add: [String]

    public var isEmpty: Bool { remove.isEmpty && add.isEmpty }

    public static func between(planned: [AlertStamp], scheduled: [AlertStamp]) -> AlertChanges {
        let ours = scheduled.filter { $0.id.hasPrefix(AlertPlan.idPrefix) }
        let plannedIDs = Set(planned.map(\.id))
        let pending = Set(ours)
        return AlertChanges(remove: ours.map(\.id).filter { !plannedIDs.contains($0) }.sorted(),
                            add: planned.filter { !pending.contains($0) }.map(\.id))
    }

    public static func cancelAll(scheduled: [AlertStamp]) -> AlertChanges {
        AlertChanges(remove: scheduled.map(\.id).filter { $0.hasPrefix(AlertPlan.idPrefix) }.sorted(), add: [])
    }
}
