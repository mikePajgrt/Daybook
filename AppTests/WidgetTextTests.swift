import DaybookCore
import Foundation
import Testing

/// An event's title and place are anyone's text (an invitation brings them), and the widget extension has little
/// memory: what a face does with them must stay bounded however long they are.
@Suite struct WidgetTextTests {
    /// The cut the lock screen's one-line fallback used before the bounds, for titles the bounds do not touch.
    static func unbounded(_ title: String) -> [String] {
        let words = title.split(separator: " ", omittingEmptySubsequences: true)
        guard words.count > 1 else { return [] }
        return (1..<words.count).reversed().map { words.prefix($0).joined(separator: " ") + "…" }
    }

    @Test func ordinaryTitlesAreCutAsBefore() {
        for title in ["Návrh API", "Návrh", "", "Review roadmapy Q1", "Zrušeno: Call s dodavatelem",
                      "1:1 s Tomášem", "  Dvě  mezery ", "a b c d e f g h i j k l m",
                      "Pohovor: senior iOS vývojář pro tým platformy"] {
            #expect(WidgetText.wordPrefixes(of: title) == Self.unbounded(title), "\(title)")
        }
        #expect(WidgetText.wordPrefixes(of: "Návrh API pro klienta")
                    == ["Návrh API pro…", "Návrh API…", "Návrh…"])
    }

    @Test func aHugeTitleGivesFewShortCandidatesQuickly() {
        let title = Array(repeating: "slovo", count: 50_000).joined(separator: " ")
        let start = ContinuousClock.now
        let prefixes = WidgetText.wordPrefixes(of: title)
        let elapsed = ContinuousClock.now - start
        #expect(prefixes.count <= WidgetText.titlePrefixLimit)
        #expect(!prefixes.isEmpty)
        #expect(prefixes.allSatisfy { $0.count <= WidgetText.titlePrefixCharacters + 1 })
        #expect(prefixes.allSatisfy { $0.hasSuffix("…") })
        // Whole words only: every candidate is the title's start up to a space.
        #expect(prefixes.allSatisfy { title.hasPrefix(String($0.dropLast())) && $0.dropLast().hasSuffix("slovo") })
        #expect(elapsed < .milliseconds(100))
    }

    @Test func aHugeSingleWordGivesNoCandidate() {
        let title = String(repeating: "x", count: 200_000)
        #expect(WidgetText.wordPrefixes(of: title).isEmpty)
    }

    @Test func aFaceLaysOutABoundedTitleAndPlace() {
        let long = String(repeating: "Porada ", count: 20_000)
        let shown = WidgetText.shown(long)
        #expect(shown.count == WidgetText.shownCharacters + 1)
        #expect(shown.hasSuffix("…"))
        #expect(WidgetText.shown("Návrh API") == "Návrh API")
        let exact = String(repeating: "x", count: WidgetText.shownCharacters)
        #expect(WidgetText.shown(exact) == exact)
    }

    /// A few characters can be megabytes: one letter carrying tens of thousands of combining marks is one
    /// `Character`. The bound counts Unicode scalars as well.
    @Test func combiningMarksCannotSlipPastTheBound() {
        let heavy = "a" + String(repeating: "\u{0301}", count: 50_000)
        let many = String(repeating: heavy + " ", count: 20)
        for text in [heavy, many, heavy + " " + heavy] {
            let start = ContinuousClock.now
            let shown = WidgetText.shown(text)
            let prefixes = WidgetText.wordPrefixes(of: text)
            let elapsed = ContinuousClock.now - start
            #expect(shown.unicodeScalars.count <= WidgetText.shownScalars + 1)
            #expect(shown.hasSuffix("…"))
            #expect(prefixes.count <= WidgetText.titlePrefixLimit)
            #expect(prefixes.allSatisfy { $0.unicodeScalars.count <= WidgetText.titlePrefixScalars + 1 })
            #expect(elapsed < .milliseconds(200))
        }
    }

    /// The lock rectangle's one line keeps the time: the whole title beside it, then whole words, then the time
    /// alone. The title alone is never offered.
    @Test func theLockLinePutsTheTimeFirst() {
        typealias Line = WidgetText.LockLine
        #expect(WidgetText.lockLines(title: "Návrh API pro klienta", time: "13:00", shortestTime: "13:00") == [
            Line(time: "13:00", title: "Návrh API pro klienta"),
            Line(time: "13:00", title: "Návrh API pro…"),
            Line(time: "13:00", title: "Návrh API…"),
            Line(time: "13:00", title: "Návrh…"),
            Line(time: "13:00", title: nil),
        ])
        #expect(WidgetText.lockLines(title: "Návrh", time: "Teď", shortestTime: "Teď") == [
            Line(time: "Teď", title: "Návrh"),
            Line(time: "Teď", title: nil),
        ])
        // Tomorrow: with its time where it fits, then "Zítra" alone.
        #expect(WidgetText.lockLines(title: "Návrh API", time: "Zítra 8:00", shortestTime: "Zítra") == [
            Line(time: "Zítra 8:00", title: "Návrh API"),
            Line(time: "Zítra 8:00", title: "Návrh…"),
            Line(time: "Zítra 8:00", title: nil),
            Line(time: "Zítra", title: nil),
        ])
    }

    @Test func theLockLineStaysBoundedForAHugeTitle() {
        let title = WidgetText.shown(Array(repeating: "slovo", count: 50_000).joined(separator: " "))
        let lines = WidgetText.lockLines(title: title, time: "13:00", shortestTime: "13:00")
        #expect(lines.allSatisfy { $0.time == "13:00" })
        #expect(lines.count <= WidgetText.titlePrefixLimit + 3)
        #expect(lines.dropFirst().allSatisfy { ($0.title?.count ?? 0) <= WidgetText.titlePrefixCharacters + 1 })
        #expect(lines.last == WidgetText.LockLine(time: "13:00", title: nil))
    }

    @Test func decomposedAccentsAndEmojiSequencesPassUnchanged() {
        let nfd = "Příští událost".decomposedStringWithCanonicalMapping
        #expect(nfd.unicodeScalars.count > nfd.count)
        let family = "👨‍👩‍👧‍👦 Rodinný výlet 🏳️‍🌈"
        for text in [nfd, family, "Příští událost", nfd + " " + family] {
            #expect(WidgetText.shown(text) == text)
            #expect(WidgetText.wordPrefixes(of: text) == Self.unbounded(text), "\(text)")
        }
    }
}
