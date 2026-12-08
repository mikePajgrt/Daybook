import DaybookCore
import Foundation
import WidgetKit

/// One instant of a widget: what it may draw from then on.
struct DaybookEntry: TimelineEntry {
    let date: Date
    let source: WidgetSource
    /// The redacted placeholder (sample content drawn as grey bars).
    var isPlaceholder = false
}

/// Both widget kinds use this provider: it reads once per timeline and makes an entry for every instant the
/// content may change (spec 5.4).
struct DaybookProvider: TimelineProvider {
    func placeholder(in context: Context) -> DaybookEntry {
        DaybookEntry(date: Date(), source: WidgetSample.source(now: Date(), calendar: .current), isPlaceholder: true)
    }

    /// The gallery (`isPreview`) shows the made-up sample; an added widget shows the real state.
    func getSnapshot(in context: Context, completion: @escaping (DaybookEntry) -> Void) {
        let now = Date()
        let source = context.isPreview ? WidgetSample.source(now: now, calendar: .current)
            : WidgetEventSource.load(now: now, calendar: .current)
        completion(DaybookEntry(date: now, source: source))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DaybookEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let source = WidgetEventSource.load(now: now, calendar: calendar)
        let entries = Self.entryDates(source: source, now: now, calendar: calendar)
            .map { DaybookEntry(date: $0, source: source) }
        completion(Timeline(entries: entries, policy: .after(Self.reloadDate(source: source, now: now, calendar: calendar))))
    }

    /// A prompt has one entry; data has one at every instant its content may change (`WidgetTimeline`).
    static func entryDates(source: WidgetSource, now: Date, calendar: Calendar) -> [Date] {
        source.data?.entryDates(at: now, calendar: calendar) ?? [now]
    }

    /// Data: the next midnight. A prompt: in an hour, in case a snapshot arrived without the app reloading
    /// the widgets (an unsigned build, an app killed right after writing).
    static func reloadDate(source: WidgetSource, now: Date, calendar: Calendar) -> Date {
        source.data == nil ? now.addingTimeInterval(3600) : WidgetTimeline.nextMidnight(after: now, calendar: calendar)
    }
}
