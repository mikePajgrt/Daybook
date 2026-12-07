import DaybookCore
import SwiftUI

/// Calendar colour: a row of presets that read on both grounds, then the system colour picker
/// for any other colour. A category's colour uses the same picker with "Bez barvy" first.
struct CalendarColorPicker: View {
    @Binding var color: RGBA?
    /// Offers "Bez barvy" before the presets (a category's colour is optional, a calendar's is not).
    let offersNone: Bool
    @Environment(\.self) private var environment

    init(color: Binding<RGBA>) {
        _color = Binding(get: { color.wrappedValue }, set: { if let new = $0 { color.wrappedValue = new } })
        offersNone = false
    }

    init(optionalColor: Binding<RGBA?>) {
        _color = optionalColor
        offersNone = true
    }

    private static let names = [String(localized: "Červená"), String(localized: "Oranžová"), String(localized: "Jantarová"),
                                 String(localized: "Zelená"), String(localized: "Tyrkysová"), String(localized: "Modrá"),
                                 String(localized: "Fialová"), String(localized: "Růžová")]

    var body: some View {
        if offersNone { noColor }
        // One row of eight where the card is wide enough (iPad, Mac), otherwise two rows of four;
        // either way the swatches spread across the card's width.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { swatches(0..<8) }
            VStack(spacing: 4) {
                HStack(spacing: 4) { swatches(0..<4) }
                HStack(spacing: 4) { swatches(4..<8) }
            }
        }
        .padding(.vertical, 2)
        ColorPicker("Vlastní barva", selection: Binding(get: { Color(color ?? Theme.fallbackLine) }, set: { color = rgba($0) }),
                    supportsOpacity: false)
    }

    /// "Bez barvy": a real choice with its name, drawn as an empty swatch crossed by a rule, ringed in ink
    /// when chosen like the presets.
    private var noColor: some View {
        let selected = color == nil
        return Button { color = nil } label: {
            HStack(spacing: 8) {
                Circle()
                    .strokeBorder(Theme.secondaryInk, lineWidth: 1.5)
                    .overlay { Rectangle().fill(Theme.secondaryInk).frame(width: 1.5).rotationEffect(.degrees(45)) }
                    .clipShape(Circle())
                    .frame(width: 28, height: 28)
                    .padding(4)
                    .overlay { if selected { Circle().stroke(Theme.ink, lineWidth: 2) } }
                    .frame(minWidth: 44, minHeight: 44)
                Text("Bez barvy")
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Bez barvy"))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func swatches(_ range: Range<Int>) -> some View {
        ForEach(range, id: \.self) { index in
            let preset = Palette.calendarPresets[index]
            let selected = color.map { isClose(preset, $0) } ?? false
            Button { color = preset } label: {
                Circle()
                    .fill(Color(preset))
                    .frame(width: 28, height: 28)
                    .padding(4)
                    .overlay { if selected { Circle().stroke(Theme.ink, lineWidth: 2) } }
                    .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Self.names[index])
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }

    private func rgba(_ value: Color) -> RGBA {
        let resolved = value.resolve(in: environment)
        return RGBA(r: Double(resolved.red), g: Double(resolved.green), b: Double(resolved.blue))
    }

    private func isClose(_ a: RGBA, _ b: RGBA) -> Bool {
        abs(a.r - b.r) < 0.01 && abs(a.g - b.g) < 0.01 && abs(a.b - b.b) < 0.01
    }
}
