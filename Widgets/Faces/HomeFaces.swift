import DaybookCore
import SwiftUI
import WidgetKit

/// Small, "Příští událost": the date, the next event with time and place, below it one or two more and the
/// count when more did not fit. One tap target: the next event (spec 5.5), so no row links here.
struct SmallNextFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(now, format: .dateTime.weekday(.wide).day())
                .font(.caption.weight(.semibold))
                .foregroundStyle(ink.secondary)
            if let pick = data.next(at: now, calendar: calendar) {
                let category = data.category(for: pick.event)
                HStack(alignment: .top, spacing: 6) {
                    FaceStationMark(event: pick.event, data: data, passed: false, ink: ink)
                        .frame(height: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(WidgetText.when(pick, calendar: calendar))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(ink.secondary)
                        Text(EventWords.title(of: pick.event))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ink.usesColor ? AnyShapeStyle(Theme.title(category?.color, passed: false))
                                             : ink.primary)
                            .lineLimit(2)
                        if let place = pick.event.location, !place.isEmpty {
                            Text(place)
                                .font(.caption)
                                .foregroundStyle(ink.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(WidgetText.spoken(pick, data: data, calendar: calendar))
                let following = data.following(pick, at: now, calendar: calendar)
                FittingRows(maximum: min(following.count, 2)) { n in
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(following.prefix(n)) { event in
                            FaceRow(event: event, data: data, now: now, calendar: calendar, ink: ink)
                        }
                        if following.count > n {
                            FaceMoreRow(count: following.count - n, ink: ink)
                        }
                    }
                }
            } else {
                Text(WidgetText.nothingPlanned)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ink.primary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Medium, "Agenda": today's timed events not yet over and the all-day ones, as many as fit, then the count.
/// Each row opens its event, the heading and the count row today (spec 5.5).
struct MediumAgendaFace: View {
    let data: WidgetData
    let now: Date
    let calendar: Calendar
    let ink: WidgetInk

    var body: some View {
        let agenda = data.today(at: now, calendar: calendar)
        let today = DaybookLink.day(of: now, calendar: calendar).url
        VStack(alignment: .leading, spacing: 4) {
            FaceLink(destination: today) {
                FaceDayHeading(day: now, now: now, calendar: calendar, ink: ink)
            }
            if agenda.isEmpty {
                Text(WidgetText.nothingPlanned)
                    .font(.caption)
                    .foregroundStyle(ink.secondary)
            } else {
                FittingRows(maximum: agenda.count) { n in
                    let fit = agenda.fitting(n)
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(fit.rows) { event in
                            FaceLink(destination: DaybookLink.event(event.key).url) {
                                FaceRow(event: event, data: data, now: now, calendar: calendar, ink: ink)
                            }
                        }
                        if fit.hiddenCount > 0 {
                            FaceLink(destination: today) { FaceMoreRow(count: fit.hiddenCount, ink: ink) }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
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

    var body: some View {
        let agenda = data.days(at: now, calendar: calendar)
        FittingRows(maximum: agenda.count) { n in
            let fit = agenda.fitting(n)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(fit.days, id: \.day) { day in
                    VStack(alignment: .leading, spacing: 3) {
                        FaceLink(destination: DaybookLink.day(of: day.day, calendar: calendar).url) {
                            FaceDayHeading(day: day.day, now: now, calendar: calendar, ink: ink)
                        }
                        if day.events.isEmpty {
                            Text(WidgetText.nothingPlanned)
                                .font(.caption)
                                .foregroundStyle(ink.secondary)
                        }
                        ForEach(day.events) { event in
                            FaceLink(destination: DaybookLink.event(event.key).url) {
                                FaceRow(event: event, data: data, now: now, calendar: calendar, ink: ink)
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
