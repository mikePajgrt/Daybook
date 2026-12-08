#if os(iOS)
import DaybookCore
import SwiftUI
import WidgetKit

/// "Příští událost", rectangle: when, title, place. One tap target: the event (spec 5.5).
struct LockNextFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar

    var body: some View {
        if let pick = data.next(at: now, calendar: calendar) {
            VStack(alignment: .leading, spacing: 0) {
                Text(WidgetText.when(pick, calendar: calendar))
                    .font(.headline)
                    .monospacedDigit()
                    .widgetAccentable()
                Text(EventWords.title(of: pick.event))
                    .lineLimit(1)
                if let place = pick.event.location, !place.isEmpty {
                    Text(place)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(WidgetText.spoken(pick, data: data, calendar: calendar))
        } else {
            Text(WidgetText.nothingPlanned)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// "Dnešní agenda", rectangle: up to three rows of time and title, all-day events only in rows left, no count.
struct LockAgendaFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar

    var body: some View {
        let rows = data.today(at: now, calendar: calendar).lockScreen()
        if rows.isEmpty {
            Text(WidgetText.nothingPlanned)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows) { event in
                    HStack(spacing: 4) {
                        Text(event.isAllDay ? WidgetText.allDay : TimeText.time(event.start))
                            .monospacedDigit()
                            .widgetAccentable()
                        Text(EventWords.title(of: event))
                            .lineLimit(1)
                    }
                    .font(.caption)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(EventWords.spoken(event, calendar: calendar,
                                                          calendarTitle: data.calendar(event.calendarID)?.title,
                                                          category: data.category(for: event)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// "Řádek": one line above the clock. The system draws it in its own font and colour.
struct LockInlineFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar

    var body: some View {
        if let pick = data.next(at: now, calendar: calendar) {
            Text(WidgetText.inline(pick))
                .accessibilityLabel(WidgetText.spoken(pick, data: data, calendar: calendar))
        } else {
            Text(WidgetText.nothingPlanned)
        }
    }
}

/// "Kulatý": the next event's start time, no title; "–" with none (spec 5.2). The system draws the disc
/// behind it (`AccessoryWidgetBackground`, Task 14).
struct LockCircleFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar

    var body: some View {
        if let pick = data.next(at: now, calendar: calendar) {
            VStack(spacing: 0) {
                if pick.reason != .laterToday {
                    Text(pick.reason == .inProgress ? String(localized: "Teď") : String(localized: "Zítra"))
                        .font(.caption2)
                }
                Text(TimeText.time(pick.event.start))
                    .font(.headline)
                    .monospacedDigit()
                    .widgetAccentable()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(WidgetText.spoken(pick, data: data, calendar: calendar))
        } else {
            Text(WidgetText.noTime)
                .font(.title2)
                .accessibilityLabel(WidgetText.nothingPlanned)
        }
    }
}
#endif
