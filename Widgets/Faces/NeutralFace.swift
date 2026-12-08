import SwiftUI

/// What a widget shows while the system hides its content (`redactionReasons` holds `.privacy`: a locked
/// device with widget access turned off, the Always-On display): the widget's name, and nothing drawn from
/// the data, so a day with ten events and an empty one look the same. No station, line, tint, row, count or date
/// (not even today's circle: it would change at midnight while the content stays hidden).
/// The theme's ground stays behind it. It is not privacy sensitive, so the system draws it as it is.
struct NeutralFace: View {
    let shape: WidgetShape
    let ink: WidgetInk
    let kind: WidgetKindID

    var body: some View {
        switch shape {
        case .lockInline:
            Text(WidgetText.name(of: kind))
        case .lockCircular:
            // A name does not fit the circle; the same symbol for both kinds.
            Image(systemName: "calendar")
                .font(.title2)
        case .lockRectangular:
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
                Text(WidgetText.name(of: kind))
                    .lineLimit(1)
            }
            .font(.headline)
            .frame(maxWidth: .infinity, alignment: .leading)
        case .small, .medium, .large:
            // Where the faces put their heading: the widget's name, and a closed lock saying why there is
            // nothing under it (the device is locked). The same for every day, every kind's own name.
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .foregroundStyle(ink.secondary)
                Text(WidgetText.name(of: kind))
                    .foregroundStyle(ink.primary)
                    .lineLimit(1)
            }
            .font(.caption.weight(.semibold))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
