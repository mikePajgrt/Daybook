import Foundation
import Testing
@testable import DaybookCore

/// An event's title and place are anyone's text (an invitation brings them). The widgets and the alerts bound
/// them the same way, by characters and by Unicode scalars.
@Suite struct TextBoundTests {
    @Test func shortTextIsWhole() {
        #expect(TextBound.shown("Návrh API", characters: 200) == "Návrh API")
        let exact = String(repeating: "x", count: 200)
        #expect(TextBound.shown(exact, characters: 200) == exact)
        #expect(TextBound.shown("", characters: 200) == "")
    }

    @Test func longTextIsCutWithAnEllipsis() {
        let shown = TextBound.shown(String(repeating: "Porada ", count: 20_000), characters: 200)
        #expect(shown.count == 201)
        #expect(shown.hasSuffix("…"))
    }

    @Test func combiningMarksCannotSlipPastTheBound() {
        let heavy = "a" + String(repeating: "\u{0301}", count: 50_000)
        let start = ContinuousClock.now
        let shown = TextBound.shown(heavy + " " + heavy, characters: 200)
        #expect(ContinuousClock.now - start < .milliseconds(200))
        #expect(shown.unicodeScalars.count <= 200 * TextBound.scalarsPerCharacter + 1)
        #expect(shown.hasSuffix("…"))
    }

    @Test func decomposedAccentsAndEmojiSequencesPassUnchanged() {
        let nfd = "Příští událost".decomposedStringWithCanonicalMapping
        let family = "👨‍👩‍👧‍👦 Rodinný výlet 🏳️‍🌈"
        for text in [nfd, family, nfd + " " + family] {
            #expect(TextBound.shown(text, characters: 200) == text)
        }
    }

    @Test func headReportsWhatFollows() {
        let (head, next, more) = TextBound.head(of: "Návrh API pro klienta", characters: 9)
        #expect(head == "Návrh API")
        #expect(next == " ")
        #expect(more)
        let (whole, none, nothing) = TextBound.head(of: "Návrh   ", characters: 5)
        #expect(whole == "Návrh")
        #expect(none == " ")
        #expect(!nothing)
    }
}
