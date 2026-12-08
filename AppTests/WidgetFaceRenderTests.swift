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

    static func source(theme: ColorTheme) -> WidgetSource {
        let rule = VisibilityRule(calendars: VisibilityFilter(), categoryFilter: CategoryFilter(),
                                  categories: DemoData.categories,
                                  assignments: CategoryAssignments(DemoData.categoryAssignments(month: now, calendar: calendar)),
                                  hidesCanceled: false)
        let snapshot = VisibilitySnapshot(rule: rule, categories: DemoData.categories, theme: theme, appearance: .system)
        let events = DemoData.events(month: now, radius: 1, calendar: calendar)
        return WidgetSource.make(reading: .valid(snapshot), access: .granted, calendars: DemoData.calendars, events: events)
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
