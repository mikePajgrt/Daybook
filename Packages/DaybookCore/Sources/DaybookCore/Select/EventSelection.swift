import Foundation

/// The one event marked by a click (Mac): it is kept only while it is among the events on screen.
public enum EventSelection {
    /// `selected` when one of `events` (the events laid out on screen, after every filter) has that key;
    /// otherwise `nil`, so a deleted, filtered out or scrolled away event is no longer marked.
    public static func kept(_ selected: EventKey?, among events: [EventInfo]) -> EventKey? {
        guard let selected, events.contains(where: { $0.key == selected }) else { return nil }
        return selected
    }
}

/// Counts the clicks of a double click by hand, from the time and place of each click, so one click
/// can act at once (mark an event) and the second can act on top of it (open it) without the delay
/// SwiftUI adds when a single and a double tap gesture sit on one view.
/// A click counts as the second when it comes within `interval` of the first and no further than
/// `tolerance` points from it; the pair then closes, so a third click starts again at one.
public struct ClickCounter: Sendable {
    public let interval: TimeInterval
    public let tolerance: Double
    private var first: (time: TimeInterval, x: Double, y: Double)?

    public init(interval: TimeInterval = 0.5, tolerance: Double = 4) {
        self.interval = interval
        self.tolerance = tolerance
    }

    /// Registers a click at `time` (seconds, any monotonic clock) and point (`x`, `y`). Returns 1 for a
    /// single click or the first of a pair, 2 for the second click of a double click.
    public mutating func click(at time: TimeInterval, x: Double = 0, y: Double = 0) -> Int {
        if let first, time >= first.time, time - first.time <= interval,
           abs(x - first.x) <= tolerance, abs(y - first.y) <= tolerance {
            self.first = nil
            return 2
        }
        first = (time, x, y)
        return 1
    }
}
