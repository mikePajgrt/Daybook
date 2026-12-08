#if os(iOS)
import DaybookCore
import SwiftUI
import WidgetKit

// The lock screen draws in one ink over the wallpaper (`.vibrant`): no theme, no calendar colour. The station
// mark keeps the faces in the app's language there; the line and the time take the system's accent.
// Type never shrinks: where the text size leaves no room, a face drops whole lines (place first, then the title's
// second line, then rows) and writes a time in its shorter form, so nothing is cut inside a word or at an edge.

/// "Příští událost", rectangle: the station on its line beside when, title and place. One tap target: the event
/// (spec 5.5).
struct LockNextFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    var body: some View {
        if let pick = data.next(at: now, calendar: calendar) {
            // From the fullest arrangement to the barest; the first that fits the height is drawn.
            ViewThatFits(in: .vertical) {
                block(pick, titleLines: 2, place: true)
                block(pick, titleLines: 1, place: true)
                block(pick, titleLines: 2, place: false)
                block(pick, titleLines: 1, place: false)
                line(pick)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(WidgetText.spoken(pick, data: data, calendar: calendar))
        } else {
            Text(WidgetText.nothingPlanned)
                .font(.headline)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func block(_ pick: NextEvent.Pick, titleLines: Int, place: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LockWhen(pick: pick, calendar: calendar)
            Text(EventWords.title(of: pick.event))
                .font(.body)
                .lineLimit(titleLines)
                .fixedSize(horizontal: false, vertical: true)
            if place, let place = pick.event.location, !place.isEmpty {
                Text(place)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.leading, FaceStationMark.width(unit) + 6)
        .overlay(alignment: .leading) {
            FaceStationMark(event: pick.event, data: data, passed: false, ink: .vibrant, height: nil)
                .padding(.vertical, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One line when even two do not fit: the short time and the whole title; the whole title alone when both do
    /// not fit (the circle and the line above the clock carry the time); else the time and the title's start.
    private func line(_ pick: NextEvent.Pick) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                lineTime(pick)
                Text(EventWords.title(of: pick.event)).fixedSize()
            }
            Text(EventWords.title(of: pick.event)).fixedSize()
            HStack(spacing: 4) {
                lineTime(pick)
                Text(EventWords.title(of: pick.event)).lineLimit(1)
            }
        }
    }

    private func lineTime(_ pick: NextEvent.Pick) -> some View {
        Text(WidgetText.whenShort(pick))
            .font(.headline)
            .monospacedDigit()
            .widgetAccentable()
            .fixedSize()
    }
}

/// When the next event is, in a headline: the full form ("13:00–14:30", "Teď, do 14:30", "Zítra 8:00") or, when
/// that is wider than the face, the short one ("13:00", "Teď", "Zítra 8:00"). Never cut inside.
private struct LockWhen: View {
    let pick: NextEvent.Pick
    let calendar: Calendar

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(WidgetText.when(pick, calendar: calendar))
            Text(WidgetText.whenShort(pick))
            Text(WidgetText.whenShortest(pick))
        }
        .font(.headline)
        .monospacedDigit()
        .widgetAccentable()
    }
}

/// "Dnešní agenda", rectangle: up to three rows, each a station, the time in a shared slot and the title; fewer
/// rows when the text size leaves room for fewer (timed events keep their place first, as in the app). No count.
struct LockAgendaFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar

    var body: some View {
        let agenda = data.today(at: now, calendar: calendar)
        if agenda.isEmpty {
            Text(WidgetText.nothingPlanned)
                .font(.headline)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            ViewThatFits(in: .vertical) {
                ForEach([3, 2, 1], id: \.self) { lines in
                    rows(agenda.lockScreen(lines: lines))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func rows(_ events: [EventInfo]) -> some View {
        let slot = FaceRow.slot(for: events)
        return VStack(alignment: .leading, spacing: 1) {
            ForEach(events) { event in
                FaceRow(event: event, data: data, now: now, calendar: calendar, ink: .vibrant, font: .footnote,
                        timeSlot: slot)
            }
        }
    }
}

/// "Řádek": one line above the clock. The system draws it in its own font and colour and cuts it at its end.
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

/// "Kulatý": the next event's start time, no title; "–" with none (spec 5.2). "Teď" or "Zítra" above the time
/// when it is not later today. The system draws the disc behind it (`AccessoryWidgetBackground`, Task 14).
/// No ring: a ring reads as a gauge, and the widget has no quantity to show. When the time does not fit on one
/// line at a large text size, the hours sit over the minutes, as a station board writes them.
struct LockCircleFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    @ScaledMetric(relativeTo: .title3) private var tighten: CGFloat = -5

    var body: some View {
        if let pick = data.next(at: now, calendar: calendar) {
            let time = TimeText.time(pick.event.start)
            ViewThatFits {
                VStack(spacing: -1) {
                    if let qualifier = Self.qualifier(pick) {
                        Text(qualifier)
                            .font(.caption2.weight(.medium))
                    }
                    timeText(time)
                }
                timeText(time)
                stacked(pick.event.start)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(WidgetText.spoken(pick, data: data, calendar: calendar))
        } else {
            Text(WidgetText.noTime)
                .font(.title2.weight(.semibold))
                .accessibilityLabel(WidgetText.nothingPlanned)
        }
    }

    static func qualifier(_ pick: NextEvent.Pick) -> String? {
        switch pick.reason {
        case .laterToday: nil
        case .inProgress: WidgetText.now
        case .tomorrow: WidgetText.tomorrow
        }
    }

    private func timeText(_ time: String) -> some View {
        Text(time)
            .font(.title3.weight(.semibold))
            .monospacedDigit()
            .widgetAccentable()
            .lineLimit(1)
    }

    /// Hours over minutes: "13" / "00", set close (figures have no ascenders or descenders to clear).
    private func stacked(_ start: Date) -> some View {
        let parts = calendar.dateComponents([.hour, .minute], from: start)
        return VStack(spacing: tighten) {
            Text(start, format: .dateTime.hour(.defaultDigits(amPM: .omitted)))
            Text(String(format: "%02d", parts.minute ?? 0))
        }
        .font(.title3.weight(.semibold))
        .monospacedDigit()
        .lineLimit(1)
        .widgetAccentable()
    }
}
#endif
