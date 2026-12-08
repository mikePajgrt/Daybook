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
            // The detail under the headline where the text size leaves room for it; the headline alone otherwise,
            // wrapping between its words.
            ViewThatFits(in: .vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(WidgetText.openDaybook)
                        .font(.headline)
                    Text(WidgetText.promptDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(WidgetText.openDaybook)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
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
