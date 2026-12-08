import AppKit
import DaybookCore
import SwiftUI
import Testing

/// Renders the home-screen faces on the Mac without launching anything: every theme, both appearances, full
/// colour and the monochrome ink the desktop uses behind windows. With `DAYBOOK_WIDGET_RENDERS=<folder>` in the
/// environment (pass `TEST_RUNNER_DAYBOOK_WIDGET_RENDERS=<folder>` to xcodebuild) it writes PNGs there for review;
/// otherwise it only checks that each face renders.
@MainActor
@Suite struct WidgetFaceRenderTests {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
        calendar.locale = Locale(identifier: "cs_CZ")
        return calendar
    }()
    static let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 10))!

    static func source(theme: ColorTheme, empty: Bool = false) -> WidgetSource {
        let rule = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(),
                                  categories: DemoData.categories,
                                  assignments: CategoryAssignments(DemoData.categoryAssignments(month: now, calendar: calendar)),
                                  hidesCanceled: false)
        let snapshot = VisibilitySnapshot(rule: rule, categories: DemoData.categories, theme: theme, appearance: .system)
        let events = empty ? [] : DemoData.events(month: now, radius: 1, calendar: calendar)
        return WidgetSource.make(reading: .valid(snapshot), access: .granted, calendars: DemoData.calendars, events: events)
    }

    /// The face's pixels at its nominal size on a fixed grey (so the ground does not depend on the data), redrawn
    /// into one RGBA layout so the renderer's row padding and pixel format do not count.
    static func pixels(_ face: some View, shape: WidgetShape) throws -> [UInt8] {
        let view = face
            .padding(shape.nominalMargin)
            .frame(width: shape.nominalSize.width, height: shape.nominalSize.height)
            .background(Color(white: 0.5))
            .environment(\.faceLinksAsLabels, true)
            .environment(\.locale, Locale(identifier: "cs_CZ"))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(data: buffer.baseAddress, width: width, height: height,
                                                 bitsPerComponent: 8, bytesPerRow: width * 4,
                                                 space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return bytes
    }

    /// The same picture: every channel of every pixel equal, give or take one step of 255. Byte equality is not
    /// reliable here: renders of the same view in one process have differed by one step in a few dozen
    /// antialiased text pixels (never more than one step, never outside the text). Anything drawn from the data
    /// (a station, a line, a tint, a row, a count) moves pixels by far more.
    static func samePicture(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs(Int($0) - Int($1)) <= 1 }
    }

    /// A widget the system hides (`.privacy`) draws the same neutral face for a full day and an empty one, in
    /// every shape, kind and ink: no station, line, tint, row or count from the data. And that face is not
    /// greyed out by the redaction itself: it matches the neutral face drawn unredacted.
    @Test func aHiddenWidgetLooksTheSameWhateverTheDay() throws {
        let full = Self.source(theme: .default)
        let empty = Self.source(theme: .default, empty: true)
        try #require(full.data?.events.isEmpty == false)
        try #require(empty.data?.events.isEmpty == true)
        for shape in WidgetShape.allCases {
            for kind in [WidgetKindID.nextEvent, .agenda] {
                for ink in [WidgetInk.fullColor, .vibrant] {
                    func face(_ source: WidgetSource, redacted: Bool) -> some View {
                        WidgetFace(source: source, date: Self.now, calendar: Self.calendar, shape: shape, ink: ink, kind: kind)
                            .redacted(reason: redacted ? .privacy : [])
                    }
                    let hiddenFull = try Self.pixels(face(full, redacted: true), shape: shape)
                    let hiddenEmpty = try Self.pixels(face(empty, redacted: true), shape: shape)
                    #expect(Self.samePicture(hiddenFull, hiddenEmpty), "\(shape) \(kind) \(ink)")
                    let neutral = try Self.pixels(NeutralFace(shape: shape, ink: ink, kind: kind)
                                                    .modifier(FaceTheme(data: full.data, ink: ink)), shape: shape)
                    #expect(Self.samePicture(hiddenFull, neutral), "\(shape) \(kind) \(ink)")
                    // The comparison means something: shown, the two days differ.
                    if !shape.isLockScreen {
                        #expect(try !Self.samePicture(Self.pixels(face(full, redacted: false), shape: shape),
                                                      Self.pixels(face(empty, redacted: false), shape: shape)),
                                "\(shape) \(kind) \(ink)")
                    }
                }
            }
        }
    }

    @Test func everyHomeFaceRendersInEveryThemeAndInk() throws {
        let folder = ProcessInfo.processInfo.environment["DAYBOOK_WIDGET_RENDERS"].map { URL(fileURLWithPath: $0) }
        if let folder { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let faces: [(WidgetShape, WidgetKindID)] = [(.small, .nextEvent), (.medium, .agenda), (.large, .agenda)]
        for theme in ColorTheme.allCases {
            let source = Self.source(theme: theme)
            for scheme in [ColorScheme.light, .dark] {
                for ink in [WidgetInk.fullColor, .vibrant] {
                    for (shape, kind) in faces {
                        let face = WidgetFace(source: source, date: Self.now, calendar: Self.calendar, shape: shape,
                                              ink: ink, kind: kind)
                            .padding(shape.nominalMargin)
                            .frame(width: shape.nominalSize.width, height: shape.nominalSize.height)
                            .background { ink.usesColor ? AnyView(FaceGround(data: source.data, ink: ink)) : AnyView(Color(white: 0.3)) }
                            .environment(\.colorScheme, scheme)
                            // ImageRenderer draws a Link as a placeholder; draw the labels instead.
                            .environment(\.faceLinksAsLabels, true)
                            .environment(\.locale, Locale(identifier: "cs_CZ"))
                        let renderer = ImageRenderer(content: face)
                        renderer.scale = 2
                        let image = try #require(renderer.cgImage)
                        #expect(image.width == Int(shape.nominalSize.width * 2))
                        if let folder {
                            let name = "mac-\(shape.rawValue)-\(theme.rawValue)-\(scheme == .dark ? "dark" : "light")-\(ink.rawValue).png"
                            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
                            try png.write(to: folder.appending(path: name))
                        }
                    }
                }
            }
        }
    }

    @Test func aPromptRendersAndOpensTheApp() throws {
        let face = WidgetFace(source: .prompt(.snapshot(.missing)), date: Self.now, calendar: Self.calendar,
                              shape: .small, ink: .fullColor, kind: .nextEvent)
            .frame(width: 170, height: 170)
        #expect(ImageRenderer(content: face).cgImage != nil)
        #expect(WidgetFace.link(kind: .nextEvent, source: .prompt(.calendarAccess(.denied)), date: Self.now,
                                calendar: Self.calendar) == DaybookLink.open.url)
    }

    @Test func theWholeWidgetOpensTheNextEventOrToday() throws {
        let source = Self.source(theme: .default)
        let data = try #require(source.data)
        let next = try #require(data.next(at: Self.now, calendar: Self.calendar))
        #expect(WidgetFace.link(kind: .nextEvent, source: source, date: Self.now, calendar: Self.calendar)
                == DaybookLink.event(next.event.key).url)
        #expect(WidgetFace.link(kind: .agenda, source: source, date: Self.now, calendar: Self.calendar)
                == DaybookLink.day(year: 2026, month: 11, day: 17).url)
    }
    /// The lock-screen shapes stop growing at the largest text size whose faces still fit; the home-screen and
    /// Mac sizes are not capped (they give up rows instead).
    @Test func onlyTheLockScreenCapsTheTextSize() {
        for shape in WidgetShape.allCases {
            #expect(WidgetFace.largestTextSize(for: shape) == (shape.isLockScreen ? .accessibility2 : nil), "\(shape)")
        }
    }

    @Test func aHiddenWidgetSaysOnlyItsNameAndOpensOnlyTheApp() throws {
        let source = Self.source(theme: .default)
        let data = try #require(source.data)
        let next = try #require(data.next(at: Self.now, calendar: Self.calendar))
        let eventURL = DaybookLink.event(next.event.key).url
        // Shown: each part speaks for itself, links carry the event.
        #expect(WidgetFace.spokenLabel(kind: .nextEvent, redacted: false) == nil)
        #expect(WidgetFace.rowLink(eventURL, redacted: false) == eventURL)
        // Hidden by the system: the widget's name only, and the app only.
        #expect(WidgetFace.spokenLabel(kind: .nextEvent, redacted: true) == WidgetText.name(of: .nextEvent))
        #expect(WidgetFace.spokenLabel(kind: .agenda, redacted: true) == WidgetText.name(of: .agenda))
        #expect(WidgetFace.rowLink(eventURL, redacted: true) == DaybookLink.open.url)
        for kind in [WidgetKindID.nextEvent, .agenda] {
            #expect(WidgetFace.link(kind: kind, source: source, date: Self.now, calendar: Self.calendar, redacted: true)
                    == DaybookLink.open.url)
        }
        // The hidden faces still render; with DAYBOOK_WIDGET_RENDERS they are written for review.
        let folder = ProcessInfo.processInfo.environment["DAYBOOK_WIDGET_RENDERS"].map { URL(fileURLWithPath: $0) }
        if let folder { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let faces: [(WidgetShape, WidgetKindID)] = [(.small, .nextEvent), (.medium, .agenda), (.large, .agenda)]
        for (shape, kind) in faces {
            let face = WidgetFace(source: source, date: Self.now, calendar: Self.calendar, shape: shape,
                                  ink: .fullColor, kind: kind)
                .redacted(reason: .privacy)
                .padding(shape.nominalMargin)
                .frame(width: shape.nominalSize.width, height: shape.nominalSize.height)
                .background { FaceGround(data: source.data, ink: .fullColor) }
                .environment(\.faceLinksAsLabels, true)
                .environment(\.locale, Locale(identifier: "cs_CZ"))
            let renderer = ImageRenderer(content: face)
            renderer.scale = 2
            let image = try #require(renderer.cgImage)
            if let folder {
                let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
                try png.write(to: folder.appending(path: "mac-redacted-\(shape.rawValue).png"))
            }
        }
    }
}
