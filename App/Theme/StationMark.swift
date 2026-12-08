import DaybookCore
import SwiftUI

/// A piece of a calendar's line with the station dot that marks one event on it.
struct StationMark: View {
    let color: ThemeColor
    /// The category colour hatched with `color` into the line and the ring (The Shared Line Rule).
    var hatch: ThemeColor? = nil
    /// The event is over: the station is hollow, showing whatever surface is behind it.
    var passed = false
    /// The dot's top inset (event blocks); `nil` centres it.
    var dotTop: CGFloat? = nil

    var body: some View {
        let alignment: Alignment = dotTop == nil ? .center : .top
        if let hatch {
            // Line and ring are cut from bands laid over the same frame, the line's, so they register.
            HatchPaint(first: color, second: hatch)
                .mask { Rectangle() }
                .frame(width: 3)
                .stationHollow(passed, top: dotTop)
                .overlay(alignment: alignment) {
                    if !passed {
                        Circle().fill(Theme.station)
                            .frame(width: StationDot.diameter, height: StationDot.diameter)
                            .padding(.top, dotTop ?? 0)
                    }
                }
                .overlay {
                    HatchPaint(first: color, second: hatch)
                        .mask(alignment: alignment) {
                            Circle().stroke(lineWidth: 1.5)
                                .frame(width: StationDot.diameter, height: StationDot.diameter)
                                .padding(.top, dotTop ?? 0)
                        }
                }
        } else {
            Rectangle()
                .fill(color)
                .frame(width: 3)
                .stationHollow(passed, top: dotTop)
                .overlay(alignment: alignment) { StationDot(color: color, passed: passed).padding(.top, dotTop ?? 0) }
        }
    }
}

/// The 7 pt station: station white inside a 1.5 pt ring of the line, or, once the event has passed,
/// the ring alone.
struct StationDot: View {
    static let diameter: CGFloat = 7
    let color: ThemeColor
    var passed = false

    var body: some View {
        Circle()
            .fill(passed ? AnyShapeStyle(Color.clear) : AnyShapeStyle(Theme.station))
            .frame(width: Self.diameter, height: Self.diameter)
            .overlay { Circle().stroke(color, lineWidth: 1.5) }
    }
}

extension View {
    /// Cuts the station's disc out of the line under it when `passed`, so a hollow station shows the
    /// surface behind the mark (ground, weekend veil, block fill) rather than a colour of its own.
    /// `top`: the dot's top inset; `nil` centres it.
    func stationHollow(_ passed: Bool, top: CGFloat? = nil) -> some View {
        mask {
            ZStack(alignment: top == nil ? .center : .top) {
                Rectangle()
                if passed {
                    Circle()
                        .frame(width: StationDot.diameter, height: StationDot.diameter)
                        .padding(.top, top ?? 0)
                        .blendMode(.destinationOut)
                }
            }
            .compositingGroup()
        }
    }
}
