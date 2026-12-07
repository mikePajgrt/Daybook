import DaybookCore
import SwiftUI

/// The shared line (DESIGN.md, The Shared Line Rule): an event whose colour category overrides the
/// calendar's colour has its line, station ring and block fill drawn as 45° bands of equal width,
/// alternating the calendar's colour and the category's, hard-edged, like two operators on one track.
enum Hatch {
    /// Band width across the bands on lines, rings and span lines: the 3 pt line reads as slanted dashes.
    static let lineBand: CGFloat = 3
    /// Band width in a block's fill: wider, so the pattern stays quiet behind the text.
    static let fillBand: CGFloat = 6
}

/// Every other 45° band (running from bottom-left to top-right) of width `band`, phase 0 at the frame's
/// origin shifted by `phase` along x + y. Drawn `overhang` beyond the frame, so a mark that overflows its
/// frame (the station ring round a 3 pt line) can be masked out of the same bands and registers with it.
struct HatchBands: Shape {
    var band: CGFloat
    /// 0 for the calendar's bands, 1 for the category's.
    var parity: Int
    var phase: CGFloat = 0
    var overhang: CGFloat = 8

    func path(in rect: CGRect) -> Path {
        let area = rect.insetBy(dx: -overhang, dy: -overhang)
        // Bands are lines x + y = c; across the bands c advances √2 per point.
        let step = band * 2.squareRoot()
        let low = area.minX + area.minY + phase, high = area.maxX + area.maxY + phase
        var index = Int((low / step).rounded(.down))
        if (index & 1) != parity { index -= 1 }
        var path = Path()
        let top = area.minY, bottom = area.maxY
        while CGFloat(index) * step < high {
            let c1 = CGFloat(index) * step - phase, c2 = c1 + step
            path.move(to: CGPoint(x: c1 - top, y: top))
            path.addLine(to: CGPoint(x: c2 - top, y: top))
            path.addLine(to: CGPoint(x: c2 - bottom, y: bottom))
            path.addLine(to: CGPoint(x: c1 - bottom, y: bottom))
            path.closeSubpath()
            index += 2
        }
        return path
    }
}

/// The two colours as bands across this view's frame (and `HatchBands.overhang` beyond it). Two filled
/// shapes, no canvas and no image, so a month of rows stays cheap.
struct HatchPaint: View {
    let first: ThemeColor
    let second: ThemeColor
    var band: CGFloat = Hatch.lineBand
    var phase: CGFloat = 0

    var body: some View {
        ZStack {
            HatchBands(band: band, parity: 0, phase: phase).fill(first)
            HatchBands(band: band, parity: 1, phase: phase).fill(second)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Fills this view's shape (its opaque pixels, used as a mask) with `color`, or with `color` and
    /// `hatch` as bands when the event is hatched.
    @ViewBuilder func linePaint(_ color: ThemeColor, hatch: ThemeColor?, band: CGFloat = Hatch.lineBand) -> some View {
        if let hatch {
            // The view itself stays in place (cleared) to keep its size; the bands are cut out of it.
            foregroundStyle(Color.clear).overlay { HatchPaint(first: color, second: hatch, band: band).mask { self } }
        } else {
            foregroundStyle(color)
        }
    }
}
