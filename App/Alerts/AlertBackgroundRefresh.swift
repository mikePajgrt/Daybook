import Foundation

/// Asks the system to wake Daybook later to plan again (iOS, spec 6.3). The Mac plans only while Daybook runs.
@MainActor
protocol AlertBackgroundRefreshing: AnyObject {
    /// After a plan: wake me again in a while.
    func submit()
    /// Alerts are off or cannot be planned: no wake-ups.
    func cancel()
}
