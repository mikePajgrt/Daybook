import DaybookCore
import EventKit
import WidgetKit

/// First version (Task 1): reads the snapshot and counts today's events, so Task 2 can see in the log that the
/// extension opens the App Group and reads EventKit. Replaced in Task 9.
struct DaybookEntry: TimelineEntry {
    let date: Date
}

struct DaybookProvider: TimelineProvider {
    func placeholder(in context: Context) -> DaybookEntry { DaybookEntry(date: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (DaybookEntry) -> Void) {
        completion(DaybookEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DaybookEntry>) -> Void) {
        let container = AppGroup.containerURL()
        let reading = container.map { VisibilitySnapshotFile(directory: $0).read() } ?? .unknown(.missing)
        let status = EKEventStore.authorizationStatus(for: .event)
        var read = 0
        if status == .fullAccess {
            let store = EKEventStore()
            let start = Calendar.current.startOfDay(for: Date())
            let end = start.addingTimeInterval(7 * 86_400)
            read = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil)).count
        }
        WidgetDiagnostics.record(reading: reading, container: container, access: status, read: read,
                                 visible: reading.snapshot == nil ? 0 : read)
        completion(Timeline(entries: [DaybookEntry(date: Date())], policy: .after(Date().addingTimeInterval(3600))))
    }
}
