import DaybookCore
import EventKit
import Foundation

/// Debug launches of the real app (not the demo) that prove the alerts without a person, on the simulator:
///   -debug-alerts-provisional   ask for provisional permission, which iOS grants without a dialog
///                               (`simctl privacy` has no notifications service)
///   -debug-alerts-on            switch the alerts on at launch, through the switch's own path
///   -debug-alerts-off           switch them off at launch, the same way (every pending Daybook alert is cancelled)
///   -debug-alerts-log           after every plan, log each pending request (title and time, public) and each
///                               delivered one, category "alerts"
///   -debug-seed-alert-events    (simulator only) put five probe events into the calendar "Daybook – zkouška upozornění"
///   -debug-hide-probe-calendar  switch that calendar off through the sidebar's path (it stays off)
///   -debug-show-probe-calendar  switch it on again
/// Release builds have none of this: every flag reads false.
enum AlertProbe {
    static let calendarTitle = "Daybook – zkouška upozornění"

    #if DEBUG
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }
    static var isProvisional: Bool { arguments.contains("-debug-alerts-provisional") }
    static var logsRequests: Bool { arguments.contains("-debug-alerts-log") }
    static var switchesOn: Bool { arguments.contains("-debug-alerts-on") }
    static var switchesOff: Bool { arguments.contains("-debug-alerts-off") }
    static var hidesCalendar: Bool { arguments.contains("-debug-hide-probe-calendar") }
    static var showsCalendar: Bool { arguments.contains("-debug-show-probe-calendar") }
    #else
    static let isProvisional = false
    static let logsRequests = false
    static let switchesOn = false
    static let switchesOff = false
    static let hidesCalendar = false
    static let showsCalendar = false
    #endif

    #if DEBUG && targetEnvironment(simulator)
    /// Replaces the probe calendar's events with five, relative to `now`:
    ///   "Zkouška: za tři minuty"  starts in 3 min, alert 1 min before            → 1 alert, in 2 minutes
    ///   "Zkouška: dvě upozornění" starts in 2 h, at "Zasedačka 2", 15 and 5 min  → 2 alerts
    ///   "Zkouška: pevný čas"      starts in 3 h, fixed alert in 1 h              → 1 alert
    ///   "Zkouška: poloha"         starts in 4 h, an alert on arriving somewhere  → none (by place)
    ///   "Zkouška: denně"          daily from 5 h ahead, fixed alert in 90 min    → 1 alert, not one per day
    /// Expected plan: 5 alerts.
    static func seedIfRequested(in store: EKEventStore, now: Date = Date()) {
        guard ProcessInfo.processInfo.arguments.contains("-debug-seed-alert-events"),
              EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        do {
            let calendar = try probeCalendar(in: store)
            let old = store.events(matching: store.predicateForEvents(withStart: now.addingTimeInterval(-2 * 86400),
                                                                     end: now.addingTimeInterval(40 * 86400),
                                                                     calendars: [calendar]))
            for event in old { try store.remove(event, span: .futureEvents, commit: false) }
            func add(_ title: String, minutes: Double, alarms: [EKAlarm], location: String? = nil, daily: Bool = false) throws {
                let event = EKEvent(eventStore: store)
                event.calendar = calendar
                event.title = title
                event.location = location
                event.startDate = now.addingTimeInterval(minutes * 60)
                event.endDate = event.startDate.addingTimeInterval(1800)
                event.alarms = alarms
                if daily { event.recurrenceRules = [EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: nil)] }
                try store.save(event, span: .futureEvents, commit: false)
            }
            let place = EKAlarm(relativeOffset: 0)
            place.structuredLocation = EKStructuredLocation(title: "Domov")
            place.proximity = .enter
            try add("Zkouška: za tři minuty", minutes: 3, alarms: [EKAlarm(relativeOffset: -60)])
            try add("Zkouška: dvě upozornění", minutes: 120, alarms: [EKAlarm(relativeOffset: -900), EKAlarm(relativeOffset: -300)],
                    location: "Zasedačka 2")
            try add("Zkouška: pevný čas", minutes: 180, alarms: [EKAlarm(absoluteDate: now.addingTimeInterval(3600))])
            try add("Zkouška: poloha", minutes: 240, alarms: [place])
            try add("Zkouška: denně", minutes: 300, alarms: [EKAlarm(absoluteDate: now.addingTimeInterval(5400))], daily: true)
            try store.commit()
            AlertScheduler.log.notice("Alert probe: 5 probe events written")
        } catch {
            AlertScheduler.log.error("Alert probe: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func probeCalendar(in store: EKEventStore) throws -> EKCalendar {
        if let found = store.calendars(for: .event).first(where: { $0.title == calendarTitle }) { return found }
        let calendar = EKCalendar(for: .event, eventStore: store)
        calendar.title = calendarTitle
        calendar.source = store.sources.first { $0.sourceType == .local } ?? store.defaultCalendarForNewEvents?.source
        try store.saveCalendar(calendar, commit: true)
        return calendar
    }
    #endif
}
