import DaybookCore
import SwiftUI
import WidgetKit

// The home-screen and Mac faces draw the app's language on the theme's ground: each event a station on its
// calendar's line, times in one right-aligned column, titles in ink or their category's colour, today in the
// interchange circle. Type never shrinks: the room decides how many rows show, and a face drops whole lines
// before it would cut one.

/// Small, "Příští událost": today (interchange circle and weekday), the next event with its station on its line,
/// when, title and place, then one or two more and the count when more did not fit. One tap target: the next
/// event (spec 5.5), so no row links here.
struct SmallNextFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    /// One arrangement of the face, from the fullest down: what it keeps.
    struct Layout: Hashable {
        var heading = true
        var place = true
        var titleLines = 2
        var rows = 0
        var count = true
    }

    var body: some View {
        if let pick = data.next(at: now, calendar: calendar) {
            let following = data.following(pick, at: now, calendar: calendar)
            ViewThatFits(in: .vertical) {
                ForEach(Self.layouts(following: following.count), id: \.self) { layout in
                    face(pick, following: following, layout: layout)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                heading
                Text(WidgetText.nothingPlanned)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ink.primary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// The order in which a growing text size takes things away: the rows after the next event first (the count
    /// takes their place), then its place, its title's second line, today's heading; with the heading gone, the
    /// count goes before the title's second line. The time shortens on its own where it is wider than the face
    /// (`FaceWhen`).
    static func layouts(following: Int) -> [Layout] {
        var all = (0...min(following, 2)).reversed().map { Layout(rows: $0) }
        all.append(Layout(place: false))
        all.append(Layout(place: false, titleLines: 1))
        // A whole title is worth more than the count of what follows it.
        all.append(Layout(heading: false, place: false, titleLines: 2, count: false))
        all.append(Layout(heading: false, place: false, titleLines: 1))
        all.append(Layout(heading: false, place: false, titleLines: 1, count: false))
        return all
    }

    private var heading: some View {
        HStack(spacing: 6) {
            FaceInterchange(day: now, calendar: calendar, ink: ink)
            Text(now, format: .dateTime.weekday(.wide))
                .font(.caption.weight(.semibold))
                .foregroundStyle(ink.primary)
                .lineLimit(1)
        }
    }

    private func face(_ pick: NextEvent.Pick, following: [EventInfo], layout: Layout) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if layout.heading { heading }
            block(pick, layout: layout)
            if layout.rows > 0 || (layout.count && following.count > layout.rows) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(following.prefix(layout.rows)) { event in
                        FaceRow(event: event, data: data, now: now, calendar: calendar, ink: ink)
                    }
                    if layout.count, following.count > layout.rows {
                        FaceMoreRow(count: following.count - layout.rows, ink: ink)
                    }
                }
            }
        }
    }

    private func block(_ pick: NextEvent.Pick, layout: Layout) -> some View {
        let category = data.category(for: pick.event)
        return VStack(alignment: .leading, spacing: 1) {
            FaceWhen(pick: pick, calendar: calendar)
                .font(.caption)
                .foregroundStyle(ink.secondary)
            Text(EventWords.title(of: pick.event))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ink.usesColor ? AnyShapeStyle(Theme.title(category?.color, passed: false))
                                 : ink.primary)
                .lineLimit(layout.titleLines)
                .fixedSize(horizontal: false, vertical: true)
            if layout.place, let place = pick.event.location, !place.isEmpty {
                Text(place)
                    .font(.caption)
                    .foregroundStyle(ink.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.leading, FaceStationMark.width(unit) + 6)
        .overlay(alignment: .leading) {
            FaceStationMark(event: pick.event, data: data, passed: false, ink: ink, height: nil)
                .padding(.vertical, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WidgetText.spoken(pick, data: data, calendar: calendar))
    }
}

/// Medium, "Agenda": today in a column of its own (the interchange circle over the weekday, as the app's agenda
/// draws a day), beside it today's timed events not yet over and the all-day ones, as many as fit, then the count.
/// Each row opens its event, the day column and the count row today (spec 5.5).
struct MediumAgendaFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk

    var body: some View {
        let agenda = data.today(at: now, calendar: calendar)
        let today = DaybookLink.day(of: now, calendar: calendar).url
        HStack(alignment: .top, spacing: 12) {
            FaceLink(destination: today) {
                VStack(spacing: 3) {
                    FaceInterchange(day: now, calendar: calendar, ink: ink, size: 34, font: .title3.weight(.bold))
                    Text(now, format: .dateTime.weekday(.abbreviated))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ink.primary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(WidgetText.day(now, now: now, calendar: calendar))
                .accessibilityAddTraits(.isHeader)
            }
            if agenda.isEmpty {
                Text(WidgetText.nothingPlanned)
                    .font(.caption)
                    .foregroundStyle(ink.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                FittingRows(maximum: agenda.count) { n in
                    let fit = agenda.fitting(n)
                    let slot = FaceRow.slot(for: fit.rows)
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(fit.rows) { event in
                            FaceLink(destination: DaybookLink.event(event.key).url) {
                                FaceRow(event: event, data: data, now: now, calendar: calendar, ink: ink,
                                        timeSlot: slot)
                            }
                        }
                        if fit.hiddenCount > 0 {
                            FaceLink(destination: today) { FaceMoreRow(count: fit.hiddenCount, ink: ink) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Large, "Agenda": today and the next days while there is room, each under its heading; empty later days
/// left out; the count last. Rows open their event, headings their day, the count the first day it covers.
struct LargeAgendaFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk
    @ScaledMetric(relativeTo: .caption) private var unit: CGFloat = 1

    var body: some View {
        let agenda = data.days(at: now, calendar: calendar)
        FittingRows(maximum: agenda.count) { n in
            let fit = agenda.fitting(n)
            // One time column for the whole face, so every title shares one left edge.
            let slot = FaceRow.slot(for: fit.days.flatMap(\.events))
            VStack(alignment: .leading, spacing: 8) {
                ForEach(fit.days, id: \.day) { day in
                    VStack(alignment: .leading, spacing: 3) {
                        FaceLink(destination: DaybookLink.day(of: day.day, calendar: calendar).url) {
                            FaceDayHeading(day: day.day, now: now, calendar: calendar, ink: ink)
                        }
                        if day.events.isEmpty {
                            Text(WidgetText.nothingPlanned)
                                .font(.caption)
                                .foregroundStyle(ink.secondary)
                                .padding(.leading, FaceStationMark.width(unit) + 6)
                        }
                        ForEach(day.events) { event in
                            FaceLink(destination: DaybookLink.event(event.key).url) {
                                FaceRow(event: event, data: data, now: now, calendar: calendar, ink: ink,
                                        timeSlot: slot)
                            }
                        }
                    }
                }
                if fit.hiddenCount > 0, let first = Self.firstDayWithHidden(agenda, fit) {
                    FaceLink(destination: DaybookLink.day(of: first, calendar: calendar).url) {
                        FaceMoreRow(count: fit.hiddenCount, ink: ink)
                    }
                }
            }
        }
        // Outside the candidates: `ViewThatFits` must measure each candidate's own height, not a flexible frame.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The first day some of whose events did not fit.
    static func firstDayWithHidden(_ agenda: DaysAgenda, _ fit: DaysFit) -> Date? {
        agenda.days.first { day in
            (fit.days.first { $0.day == day.day }?.events.count ?? 0) < day.events.count
        }?.day
    }
}
