import Foundation

/// Asks the system to wake Daybook later to plan again (iOS, spec 6.3). The Mac plans only while Daybook runs.
@MainActor
protocol AlertBackgroundRefreshing: AnyObject {
    /// After a plan: wake me again in a while.
    func submit()
    /// Alerts are off or cannot be planned: no wake-ups.
    func cancel()
}

#if os(iOS)
import BackgroundTasks

/// The system may wake Daybook to plan again (spec 6.3), no sooner than `interval` after a plan and without any
/// promise when. One request at a time: submitting replaces the waiting one. The simulator refuses requests; that
/// is logged and changes nothing.
@MainActor
final class AlertBackgroundRefresh: AlertBackgroundRefreshing {
    /// Also in Info.plist, `BGTaskSchedulerPermittedIdentifiers`, and in `DaybookApp`'s `backgroundTask`.
    static let identifier = "app.trim.daybook.alerts"
    static let interval: TimeInterval = 2 * 3600

    func submit() {
        let request = BGAppRefreshTaskRequest(identifier: Self.identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: Self.interval)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            AlertScheduler.log.notice("Alerts: background refresh not submitted: \(error.localizedDescription, privacy: .public)")
        }
    }

    func cancel() { BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.identifier) }
}
#endif
