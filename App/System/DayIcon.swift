#if os(macOS)
import AppKit
import CoreText

/// The Mac Dock tile with today's day of the month, as Calendar's icon shows it. The tile is the app icon's
/// diagram (scripts/make-app-icon.swift, which still draws the static icon for Finder) with the interchange
/// grown to carry the number in midnight on porcelain, the way the app draws today. Drawn by the running app
/// (MacAppDelegate) and by the Dock tile plug-in while the app is not running (DockTile/), which compiles
/// this same file.
enum DayIcon {
    /// The day of the month the icon shows at `date`: in the user's calendar and time zone unless given others.
    static func day(at date: Date = Date(), in calendar: Calendar = .autoupdatingCurrent) -> Int {
        calendar.component(.day, from: date)
    }

    /// The tile for `day` at every pixel size the Dock, ⌘-Tab and alerts ask for, each drawn at its own size.
    static func image(day: Int) -> NSImage {
        let image = NSImage(size: NSSize(width: 512, height: 512))
        for pixels in [32, 64, 128, 256, 512, 1024] {
            let rep = NSBitmapImageRep(cgImage: render(day: day, pixels: pixels))
            rep.size = image.size
            image.addRepresentation(rep)
        }
        return image
    }

    /// One square bitmap of the tile, `pixels` wide, with the macOS icon margins drawn in.
    static func render(day: Int, pixels: Int) -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .high
        let scale = CGFloat(pixels) / 1024
        // Y-down units of a 1024 square; the tile at 824 units with the continuous corner, as the static icon.
        ctx.translateBy(x: 0, y: CGFloat(pixels))
        ctx.scaleBy(x: scale, y: -scale)
        let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
        ctx.addPath(CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil))
        ctx.clip()
        ctx.translateBy(x: 100, y: 100)
        ctx.scaleBy(x: 824.0 / 1024, y: 824.0 / 1024)
        drawDiagram(ctx, day: day)
        return ctx.makeImage()!
    }

    private struct RGB { let r, g, b: CGFloat }
    private static let midnight = RGB(r: 0.055, g: 0.102, b: 0.227)
    private static let porcelain = RGB(r: 0.957, g: 0.945, b: 0.918)
    private static let red = RGB(r: 0.93, g: 0.27, b: 0.27)
    private static let blue = RGB(r: 0.23, g: 0.51, b: 1.00)
    private static let green = RGB(r: 0.12, g: 0.60, b: 0.35)

    private static func color(_ c: RGB) -> CGColor { CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: 1) }

    /// The static icon's diagram on a 1024-unit square, y pointing down, with a larger interchange holding `day`.
    private static func drawDiagram(_ ctx: CGContext, day: Int) {
        ctx.setFillColor(color(midnight))
        ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
        ctx.setLineCap(.butt)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(72)
        let interchange = CGPoint(x: 430, y: 470)

        func line(_ points: [CGPoint], _ c: RGB) {
            ctx.setStrokeColor(color(c))
            ctx.beginPath()
            ctx.addLines(between: points)
            ctx.strokePath()
        }
        line([CGPoint(x: -60, y: 470), CGPoint(x: 1084, y: 470)], green)
        line([CGPoint(x: 430, y: -60), CGPoint(x: 430, y: 1084)], red)
        line([CGPoint(x: -60, y: -20), CGPoint(x: 760, y: 800), CGPoint(x: 1084, y: 800)], blue)

        func station(_ p: CGPoint, _ c: RGB) {
            let r: CGFloat = 46
            ctx.setFillColor(color(porcelain))
            ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            ctx.setStrokeColor(color(c))
            ctx.setLineWidth(18)
            ctx.strokeEllipse(in: CGRect(x: p.x - r + 9, y: p.y - r + 9, width: r * 2 - 18, height: r * 2 - 18))
        }
        // The stations nearest the interchange move out along their lines to keep clear of its larger circle.
        station(CGPoint(x: 60, y: 470), green)
        station(CGPoint(x: 830, y: 470), green)
        station(CGPoint(x: 430, y: 95), red)
        station(CGPoint(x: 430, y: 850), red)
        station(CGPoint(x: 940, y: 800), blue)

        // The interchange, grown from 112 to 275 units so the number reads at 32 pt in the Dock.
        let r: CGFloat = 275
        ctx.setFillColor(color(midnight))
        ctx.fillEllipse(in: CGRect(x: interchange.x - r - 22, y: interchange.y - r - 22, width: (r + 22) * 2, height: (r + 22) * 2))
        ctx.setFillColor(color(porcelain))
        ctx.fillEllipse(in: CGRect(x: interchange.x - r, y: interchange.y - r, width: r * 2, height: r * 2))
        drawNumber(day, centredAt: interchange, ctx: ctx)
    }

    /// The day in the app's day-number face (SF Pro semibold, here bold for the small sizes), one size for
    /// every day, centred on the ink of its digits rather than on their advance, so a 1 sits as centred as a 30.
    private static func drawNumber(_ day: Int, centredAt centre: CGPoint, ctx: CGContext) {
        let font = NSFont.systemFont(ofSize: 365, weight: .bold) as CTFont
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color(midnight)]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(day), attributes: attributes))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        ctx.saveGState()
        // Back to y-up for the text, with the ink's centre on the interchange's.
        ctx.translateBy(x: centre.x, y: centre.y)
        ctx.scaleBy(x: 1, y: -1)
        ctx.textPosition = CGPoint(x: -ink.midX, y: -ink.midY)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}
#endif
