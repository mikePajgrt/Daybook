import Foundation

/// The bound on text Daybook did not write (an event's title or place: an invitation brings them). The widgets
/// and the alerts lay out at most a head of it, counted in characters and in Unicode scalars, so a few characters
/// carrying thousands of combining marks cannot carry megabytes past the bound.
public enum TextBound {
    /// Scalars allowed per character. Czech letters take at most two (a base and a háček or čárka, written
    /// decomposed), emoji sequences up to about seven but are rare in titles; four per character leaves every
    /// ordinary text whole up to the character bound and stops a cluster of thousands.
    public static let scalarsPerCharacter = 4

    /// The start of `text`, at most `characters` characters and `characters * scalarsPerCharacter` Unicode
    /// scalars, cut first by scalars (never walking the whole text by characters) and then by characters. `next`
    /// is the first scalar after it (`nil` when the text ends there); `more` whether anything but spaces follows.
    public static func head(of text: String, characters: Int) -> (head: String, next: Unicode.Scalar?, more: Bool) {
        let scalars = text.unicodeScalars
        let scalarEnd = scalars.index(scalars.startIndex, offsetBy: characters * scalarsPerCharacter,
                                      limitedBy: scalars.endIndex) ?? scalars.endIndex
        let rest = scalars[scalarEnd...]
        let bounded = String(String.UnicodeScalarView(scalars[..<scalarEnd]))
        if let end = bounded.index(bounded.startIndex, offsetBy: characters, limitedBy: bounded.endIndex),
           end < bounded.endIndex {
            let tail = bounded.unicodeScalars[end...]
            return (String(bounded[..<end]), tail.first, tail.contains { $0 != " " } || rest.contains { $0 != " " })
        }
        return (bounded, rest.first, rest.contains { $0 != " " })
    }

    /// `text` as it is laid out: its head of `characters`, then "…" when that is not all of it.
    public static func shown(_ text: String, characters: Int) -> String {
        let (head, next, _) = head(of: text, characters: characters)
        return next == nil ? text : head + "…"
    }
}
