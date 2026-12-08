import Foundation

/// "Scratch that", "never mind" and "cancel that": said apart from the rest of
/// an utterance, each takes back what was said just before it.
/// `Specs/Cancelling.md`.
///
/// Within the utterance, that is the text in front of it. With nothing in
/// front — said alone, or opening the utterance — it is the previous paste,
/// which the caller removes: Earshot pastes at every pause, so a correction
/// often arrives as the next utterance.
///
/// Apart means what comes before the phrase is the start of the utterance or
/// punctuation, and what follows is the end or punctuation — how the model
/// writes the pauses around a command. Run into a sentence ("never mind the
/// weather") it is ordinary speech.
enum Backtrack {
    struct Result: Equatable {
        /// What to paste: what followed the phrase, or everything when none was
        /// said.
        var text: String
        /// Whether a phrase was said at all.
        var tookBack: Bool
        /// Whether it opened the utterance, so the previous paste is what it
        /// takes back.
        var removesPreviousPaste: Bool
    }

    static let phrases = ["scratch that", "never mind", "nevermind", "cancel that"]

    /// The punctuation that sets a phrase apart, the same as the Return
    /// command's.
    private static let separators: Set<Character> = [".", ",", "!", "?", ";", ":", "—"]

    static func apply(to text: String) -> Result {
        guard let phrase = lastPhrase(in: text) else {
            return Result(text: text, tookBack: false, removesPreviousPaste: false)
        }

        let before = text[..<phrase.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        var after = text[phrase.upperBound...]
        while let first = after.first, first.isWhitespace || separators.contains(first) {
            after = after.dropFirst()
        }
        let rest = after.trimmingCharacters(in: .whitespacesAndNewlines)
        // What follows starts the user's sentence over, so it starts with a
        // capital whatever punctuation the model put in front of it.
        return Result(text: rest.prefix(1).uppercased() + rest.dropFirst(),
                      tookBack: true,
                      removesPreviousPaste: before.isEmpty)
    }

    /// Where the last phrase that is set apart sits in `text`. The last,
    /// because each one takes back everything before it.
    private static func lastPhrase(in text: String) -> Range<String.Index>? {
        let said = words(in: text)
        var last: Range<String.Index>?
        for phrase in phrases {
            let wanted = phrase.split(separator: " ").map(String.init)
            guard said.count >= wanted.count else { continue }
            for start in 0...(said.count - wanted.count) {
                let candidate = said[start..<(start + wanted.count)]
                guard candidate.map({ text[$0].lowercased() }) == wanted,
                      let first = candidate.first, let end = candidate.last else { continue }
                let span = first.lowerBound..<end.upperBound
                guard isApart(span, in: text) else { continue }
                if last.map({ span.lowerBound > $0.lowerBound }) ?? true {
                    last = span
                }
            }
        }
        return last
    }

    private static func isApart(_ span: Range<String.Index>, in text: String) -> Bool {
        let before = text[..<span.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        let after = text[span.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        return (before.isEmpty || before.last.map(separators.contains) == true)
            && (after.isEmpty || after.first.map(separators.contains) == true)
    }

    /// The words of `text` — letters, digits and apostrophes — as ranges, read
    /// the way `SubmitCommand` reads them.
    private static func words(in text: String) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var start: String.Index?
        for index in text.indices {
            let character = text[index]
            if character.isLetter || character.isNumber || character == "'" || character == "’" {
                if start == nil { start = index }
            } else if let open = start {
                ranges.append(open..<index)
                start = nil
            }
        }
        if let open = start { ranges.append(open..<text.endIndex) }
        return ranges
    }
}
