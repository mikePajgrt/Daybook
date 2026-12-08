import DaybookCore
import Foundation
import Testing
import UserNotifications

/// An alert says the title, the time and the place, never the calendar; anyone's text is bounded; a tap's link
/// opens the occurrence and nothing else.
@Suite struct AlertRequestTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func planned(title: String = "Návrh API", location: String? = "Zasedačka 2", allDay: Bool = false,
                         fire: Date? = nil) -> PlannedAlert {
        let start = allDay ? date(18, 0) : date(17, 14)
        let event = EventInfo(key: EventKey(externalID: "api", occurrenceStart: start), calendarID: "Práce",
                              title: title, start: start, end: allDay ? date(19, 0).addingTimeInterval(-1) : date(17, 15),
                              isAllDay: allDay, location: location, notes: "tajné poznámky", alerts: [.relative(-900)])
        let fireDate = fire ?? date(17, 13, 45)
        return PlannedAlert(id: AlertPlan.identifier(for: event.key, fireDate: fireDate), fireDate: fireDate, event: event)
    }

    @Test func saysTitleTimeAndPlaceAndNothingElse() {
        let request = AlertRequest(planned(), calendar: calendar)
        #expect(request.title == "Návrh API")
        #expect(request.body.contains("Zasedačka 2"))
        #expect(request.body.contains(TimeText.range(date(17, 14), date(17, 15))))
        for text in [request.title, request.body] {
            #expect(!text.contains("Práce"))
            #expect(!text.contains("tajné"))
        }
    }

    @Test func anUntitledEventIsCalledSo() {
        #expect(AlertRequest(planned(title: ""), calendar: calendar).title == EventWords.title(of: planned(title: "").event))
    }

    @Test func noPlaceNoSeparator() {
        let body = AlertRequest(planned(location: nil), calendar: calendar).body
        #expect(body == TimeText.range(date(17, 14), date(17, 15)))
        #expect(AlertRequest(planned(location: "   "), calendar: calendar).body == body)
    }

    @Test func anAlertOnAnotherDayNamesTheEventsDay() {
        let body = AlertRequest(planned(fire: date(16, 20)), calendar: calendar).body
        #expect(body.hasPrefix(date(17, 14).formatted(AlertText.dayStyle)))
    }

    @Test func anAllDayEventSaysAllDay() {
        let body = AlertRequest(planned(location: nil, allDay: true, fire: date(18, 9)), calendar: calendar).body
        #expect(body == String(localized: "Celý den"))
    }

    @Test func longTitleAndPlaceAreBounded() {
        let long = String(repeating: "Porada ", count: 20_000)
        let heavy = "a" + String(repeating: "\u{0301}", count: 50_000)
        let request = AlertRequest(planned(title: long, location: heavy), calendar: calendar)
        #expect(request.title.count == AlertText.shownCharacters + 1)
        #expect(request.body.unicodeScalars.count < 2_000)
    }

    @Test func theRequestCarriesTheLinkAndFingerprint() throws {
        let alert = AlertRequest(planned(), calendar: calendar)
        let system = try #require(alert.request(now: date(17, 13)))
        #expect(system.identifier == alert.planned.id)
        #expect(AlertRequest.link(from: system.content.userInfo) == DaybookLink.event(alert.planned.event.key).url)
        #expect(AlertRequest.stamp(of: system) == alert.stamp)
        #expect(system.content.categoryIdentifier == AlertRequest.categoryID)
        let trigger = try #require(system.trigger as? UNTimeIntervalNotificationTrigger)
        #expect(trigger.timeInterval == 45 * 60)
        #expect(!trigger.repeats)
    }

    @Test func aPassedFireTimeMakesNoRequest() {
        #expect(AlertRequest(planned(), calendar: calendar).request(now: date(17, 13, 45)) == nil)
    }

    @Test func theFingerprintFollowsWhatItSays() {
        let a = AlertRequest(planned(), calendar: calendar).stamp
        #expect(a == AlertRequest(planned(), calendar: calendar).stamp)
        #expect(a != AlertRequest(planned(title: "Jiný název"), calendar: calendar).stamp)
        #expect(a.id == AlertRequest(planned(title: "Jiný název"), calendar: calendar).stamp.id)
    }

    @Test func onlyAnEventLinkOpensFromAnAlert() {
        let event = DaybookLink.event(EventKey(externalID: "api", occurrenceStart: date(17, 14))).url
        #expect(AlertRequest.link(from: [AlertRequest.linkKey: event.absoluteString]) == event)
        for other in ["daybook://day/2026-11-17", "daybook://open", "https://example.com", "nonsense", ""] {
            #expect(AlertRequest.link(from: [AlertRequest.linkKey: other]) == nil, "\(other)")
        }
        #expect(AlertRequest.link(from: [:]) == nil)
        #expect(AlertRequest.link(from: [AlertRequest.linkKey: 42]) == nil)
    }
}
