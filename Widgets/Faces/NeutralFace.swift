import SwiftUI

/// What a widget shows while the system hides its content (`redactionReasons` holds `.privacy`: a locked
/// device with widget access turned off, the Always-On display): the widget's name, and nothing drawn from
/// the data, so a day with ten events and an empty one look the same. No station, line, tint, row or count.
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
            Text(WidgetText.name(of: kind))
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .small, .medium, .large:
            Text(WidgetText.name(of: kind))
                .font(.headline)
                .foregroundStyle(ink.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
