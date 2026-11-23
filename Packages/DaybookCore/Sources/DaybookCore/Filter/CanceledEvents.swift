import Foundation

extension EventInfo {
    /// Title prefixes Exchange and Outlook put on a meeting the organiser called off.
    static let cancellationPrefixes = ["canceled:", "cancelled:", "zrušeno:"]

    /// Whether the meeting is called off: its status says so, or its title starts with a cancellation
    /// prefix ("Canceled:", "Cancelled:", "Zrušeno:"; any case, leading whitespace ignored), as Exchange
    /// delivers a cancellation that the calendar has not removed.
    public var isCanceled: Bool {
        status == .canceled || Self.hasCancellationPrefix(title)
    }

    static func hasCancellationPrefix(_ title: String) -> Bool {
        let start = title.drop { $0.isWhitespace }
        return cancellationPrefixes.contains {
            start.range(of: $0, options: [.anchored, .caseInsensitive]) != nil
        }
    }
}

extension Array where Element == EventInfo {
    /// The events without the called-off ones when `hidingCanceled` is on ("Nezobrazovat zrušené schůzky").
    public func shown(hidingCanceled: Bool) -> [EventInfo] {
        hidingCanceled ? filter { !$0.isCanceled } : self
    }
}
