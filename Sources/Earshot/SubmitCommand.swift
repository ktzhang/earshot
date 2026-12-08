import Foundation

/// The phrase that presses Return: said at the end of an utterance, and apart
/// from it, it is taken off what is pasted and Return follows the paste.
/// `Specs/SubmitCommand.md`.
///
/// Apart means the phrase is the whole utterance, or what comes before it
/// ends in punctuation — which is how the model writes the pause the speaker
/// took before giving the command. Run into a sentence ("please enter your
/// name") it is only a word, and is pasted like the rest.
struct SubmitCommand: Equatable {
    /// What an utterance comes to once the command is looked for.
    struct Result: Equatable {
        /// What to paste. Empty when the phrase was all that was said.
        var text: String
        var pressesReturn: Bool
    }

    /// What the user set: one word or several, in any case.
    let phrase: String

    /// The punctuation that sets the phrase apart from what precedes it.
    private static let separators: Set<Character> = [".", ",", "!", "?", ";", ":", "—"]

    /// The ones that dangle once the phrase is gone: what they joined is no
    /// longer there. A full stop, a question or an exclamation ends the
    /// user's own sentence and stays.
    private static let dangling: Set<Character> = [",", ";", ":", "—"]

    func apply(to text: String) -> Result {
        let unchanged = Result(text: text, pressesReturn: false)
        let wanted = Self.words(in: phrase).map { phrase[$0].lowercased() }
        let said = Self.words(in: text)
        guard !wanted.isEmpty, said.count >= wanted.count else { return unchanged }

        let ending = said.suffix(wanted.count)
        guard ending.map({ text[$0].lowercased() }) == wanted,
              let start = ending.first?.lowerBound else { return unchanged }

        var before = text[..<start].trimmingCharacters(in: .whitespacesAndNewlines)
        guard before.isEmpty || before.last.map(Self.separators.contains) == true else { return unchanged }

        while let last = before.last, Self.dangling.contains(last) {
            before.removeLast()
            before = before.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return Result(text: before, pressesReturn: true)
    }

    /// The words of `text` — letters, digits and apostrophes — as ranges, so
    /// what precedes the phrase can be cut at the start of its first word.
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
