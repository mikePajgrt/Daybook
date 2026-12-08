import SwiftUI

/// "Otevřete Daybook": the snapshot is unknown or calendar access is missing (spec 4.3, 5.1). No event, no
/// count, no colour of the user's calendars.
struct PromptFace: View {
    let shape: WidgetShape
    let ink: WidgetInk

    var body: some View {
        switch shape {
        case .lockInline:
            Text(WidgetText.openDaybook)
        case .lockCircular:
            Image(systemName: "calendar")
                .font(.title2)
                .accessibilityLabel(WidgetText.openDaybook)
        case .lockRectangular:
            Text(WidgetText.openDaybook)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .small, .medium, .large:
            VStack(alignment: .leading, spacing: 4) {
                Text(WidgetText.openDaybook)
                    .font(.headline)
                    .foregroundStyle(ink.primary)
                Text(WidgetText.promptDetail)
                    .font(.caption)
                    .foregroundStyle(ink.secondary)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .combine)
        }
    }
}
