import DaybookCore
import Foundation
import UserNotifications

/// A planned alert as the system's notification request: its words, its fingerprint for comparing with what is
/// pending, and the link a tap opens.
struct AlertRequest {
    /// The one notification category: it carries the hidden-preview placeholder (`SystemAlertCenter`).
    static let categoryID = "daybook.event"
    static let linkKey = "link"
    static let fingerprintKey = "fingerprint"

    let planned: PlannedAlert
    let title: String
    let body: String

    init(_ planned: PlannedAlert, calendar: Calendar) {
        self.planned = planned
        title = AlertText.title(of: planned.event)
        body = AlertText.body(of: planned.event, firing: planned.fireDate, calendar: calendar)
    }

    /// What the request says and when: a change of title, place, time or language means adding it again.
    var fingerprint: String {
        [title, body, String(Int(planned.fireDate.timeIntervalSince1970.rounded(.down)))].joined(separator: "\u{1F}")
    }

    var stamp: AlertStamp { AlertStamp(id: planned.id, fingerprint: fingerprint) }

    /// The occurrence the alert is about, as a widget links to it (`AppModel.open(_ link:)`).
    var link: URL { DaybookLink.event(planned.event.key).url }

    /// `nil` when the fire time is not ahead of `now`. An interval trigger: the fire time is an instant, so it stays
    /// right when the user changes time zone while Daybook does not run.
    func request(now: Date) -> UNNotificationRequest? {
        let wait = planned.fireDate.timeIntervalSince(now)
        guard wait > 0 else { return nil }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = Self.categoryID
        // Nothing overrides the user's preview setting: no time-sensitive or critical level.
        content.interruptionLevel = .active
        content.userInfo = [Self.linkKey: link.absoluteString, Self.fingerprintKey: fingerprint]
        return UNNotificationRequest(identifier: planned.id, content: content,
                                     trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false))
    }

    /// The event link a tapped alert carries; anything else (a day, `open`, another scheme, junk) is `nil`.
    static func link(from userInfo: [AnyHashable: Any]) -> URL? {
        guard let text = userInfo[linkKey] as? String, let url = URL(string: text),
              case .event = DaybookLink(url: url) else { return nil }
        return url
    }

    /// A pending request as `AlertChanges` compares it; one without a fingerprint is always added again.
    static func stamp(of request: UNNotificationRequest) -> AlertStamp {
        AlertStamp(id: request.identifier, fingerprint: request.content.userInfo[fingerprintKey] as? String ?? "")
    }
}
