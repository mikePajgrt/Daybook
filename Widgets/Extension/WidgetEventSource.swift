import DaybookCore
import EventKit
import Foundation

/// Reads what a widget may draw: the visibility snapshot from the App Group and the events of the read window
/// from EventKit, with the calendar permission the user gave the app. Never writes either, and reads no event
/// when nothing may be shown.
enum WidgetEventSource {
    static func load(now: Date, calendar: Calendar) -> WidgetSource {
        let container = AppGroup.containerURL()
        let reading = container.map { VisibilitySnapshotFile(directory: $0).read() } ?? .unknown(.missing)
        let status = EKEventStore.authorizationStatus(for: .event)
        let access: CalendarAccess = status == .fullAccess ? .granted
            : status == .notDetermined ? .notDetermined : .denied
        var calendars: [CalendarInfo] = []
        var events: [EventInfo] = []
        if access == .granted, reading.snapshot != nil {
            let store = EKEventStore()
            let systemCalendars = store.calendars(for: .event)
            calendars = systemCalendars.map(EventKitEvents.info(for:))
            if !systemCalendars.isEmpty {
                events = EventKitEvents.read(WidgetSource.window(around: now, calendar: calendar),
                                             calendars: systemCalendars, in: store)
            }
        }
        let source = WidgetSource.make(reading: reading, access: access, calendars: calendars, events: events)
        WidgetDiagnostics.record(reading: reading, container: container, access: status, read: events.count,
                                 visible: source.data?.events.count ?? 0)
        return source
    }
}
