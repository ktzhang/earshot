import Foundation

/// Turns spoken punctuation into the marks themselves: "is that right question
/// mark" into "is that right?". `Specs/SpokenPunctuation.md`.
///
/// What it is given is whatever the model wrote down — and neither Cohere nor
/// Parakeet writes the symbol: both write the words, sometimes with
/// punctuation of their own beside them, as though the command began a
/// sentence ("Hello, comma, how are you? Question mark."). That punctuation is
/// absorbed, so the user's command is what is written, and everything not
/// touched is returned exactly as it came.
enum SpokenPunctuation {
    static func apply(to text: String) -> String {
        let words = Words.ranges(in: text)
        guard !words.isEmpty else { return text }

        let found = matches(in: text, words: words)
        guard !found.isEmpty else { return text }

        let pieces = pieces(for: found, in: text)
        return stitch(text, edits(for: pieces, in: text))
    }

    // MARK: - What counts as a command

    /// Words that cannot end a clause, so a command word after one is only a
    /// word: "a comma splice", "the period". Nothing here is a word a speaker
    /// can stop on, which is what keeps the rule from refusing a real command.
    private static let notCommands: Set<String> = ["the", "a", "an", "my", "your", "our", "their", "its"]

    /// Said before a command word, it writes the word as a word, and goes
    /// itself: "literal period".
    private static let escape = "literal"

    private static let marks: [String: SpokenMark] = Dictionary(
        SpokenMark.all.flatMap { mark in mark.phrases.map { ($0, mark) } },
        uniquingKeysWith: { first, _ in first }
    )

    /// The most words one command is said in: "dot dot dot".
    private static let longestPhrase = marks.keys.map { $0.split(separator: " ").count }.max() ?? 1

    private struct Match {
        let mark: SpokenMark
        /// From the first word said to the last.
        let spoken: Range<String.Index>
        /// The escape word before it, when there is one.
        let literal: Range<String.Index>?
    }

    private static func matches(in text: String, words: [Range<String.Index>]) -> [Match] {
        var found: [Match] = []
        var index = 0
        while index < words.count {
            guard let (mark, length) = phrase(at: index, in: text, words: words) else {
                index += 1
                continue
            }
            let before = word(before: index, in: text, words: words)
            let spoken = words[index].lowerBound..<words[index + length - 1].upperBound
            if before == escape {
                found.append(Match(mark: mark, spoken: spoken, literal: words[index - 1]))
            } else if before.map(notCommands.contains) != true {
                found.append(Match(mark: mark, spoken: spoken, literal: nil))
            }
            // Skipped whole when refused, so "the semi colon" is not left with
            // a "colon" of its own to be converted.
            index += length
        }
        return found
    }

    /// The longest command that starts at `index`.
    private static func phrase(at index: Int, in text: String, words: [Range<String.Index>]) -> (SpokenMark, Int)? {
        for length in stride(from: min(longestPhrase, words.count - index), through: 1, by: -1) {
            let run = words[index..<(index + length)]
            guard isSpoken(run, in: text) else { continue }
            let key = run.map { text[$0].lowercased() }.joined(separator: " ")
            if let mark = marks[key] { return (mark, length) }
        }
        return nil
    }

    /// Whether only spaces or hyphens lie between the words of a command —
    /// "semi-colon", never "question, mark".
    private static func isSpoken(_ run: ArraySlice<Range<String.Index>>, in text: String) -> Bool {
        zip(run, run.dropFirst()).allSatisfy { first, second in
            text[first.upperBound..<second.lowerBound].allSatisfy { $0 == " " || $0 == "-" }
        }
    }

    /// The word just before, if it runs straight into this one.
    private static func word(before index: Int, in text: String, words: [Range<String.Index>]) -> String? {
        guard index > 0 else { return nil }
        let gap = text[words[index - 1].upperBound..<words[index].lowerBound]
        guard gap.allSatisfy({ $0 == " " || $0 == "-" }) else { return nil }
        return text[words[index - 1]].lowercased()
    }

    // MARK: - What each command replaces

    private struct Region {
        let mark: SpokenMark
        let lower: String.Index
        let upper: String.Index
    }

    private enum Piece {
        case mark(Region)
        /// The escape word and what follows it up to the word it protects,
        /// and whether that word opened with a capital.
        case literal(Range<String.Index>, capital: Bool)
    }

    /// Punctuation the model puts beside a command it took for words.
    private static let modelPunctuation: Set<Character> = [",", ";", ":", ".", "!", "?", "\u{2026}"]

    private static func pieces(for matches: [Match], in text: String) -> [Piece] {
        var pieces: [Piece] = []
        var floor = text.startIndex
        for match in matches {
            if let literal = match.literal {
                let range = literal.lowerBound..<match.spoken.lowerBound
                pieces.append(.literal(range, capital: text[literal.lowerBound].isUppercase))
                floor = match.spoken.upperBound
            } else {
                let region = region(for: match, in: text, floor: floor)
                pieces.append(.mark(region))
                floor = region.upper
            }
        }
        return pieces
    }

    /// The command and the space around it, and the model's own punctuation
    /// beside it — before it too, unless the mark opens something, where what
    /// comes before is a real pause: "Hello, (see below)".
    private static func region(for match: Match, in text: String, floor: String.Index) -> Region {
        var lower = skipBack(text, match.spoken.lowerBound, floor: floor) { $0.isWhitespace }
        if match.mark.attachment != .opening {
            let before = skipBack(text, lower, floor: floor) { modelPunctuation.contains($0) }
            if before != lower { lower = skipBack(text, before, floor: floor) { $0.isWhitespace } }
        }
        var upper = skipForward(text, match.spoken.upperBound) { $0.isWhitespace }
        if match.mark.absorbsPunctuationAfter {
            let after = skipForward(text, upper) { modelPunctuation.contains($0) }
            if after != upper { upper = skipForward(text, after) { $0.isWhitespace } }
        }
        return Region(mark: match.mark, lower: lower, upper: upper)
    }

    private static func skipForward(_ text: String, _ index: String.Index, while predicate: (Character) -> Bool) -> String.Index {
        var current = index
        while current < text.endIndex, predicate(text[current]) { current = text.index(after: current) }
        return current
    }

    private static func skipBack(_ text: String, _ index: String.Index, floor: String.Index,
                                 while predicate: (Character) -> Bool) -> String.Index {
        var current = index
        while current > floor {
            let previous = text.index(before: current)
            guard predicate(text[previous]) else { break }
            current = previous
        }
        return current
    }

    // MARK: - What is written instead

    private struct Edit {
        let range: Range<String.Index>
        let replacement: String
    }

    /// Marks that end a sentence: the word after one opens with a capital.
    private static let sentenceEnds: Set<String> = [".", "?", "!"]

    /// Marks that sit against whatever follows them, so no space is added
    /// before one.
    private static let attaching: Set<Character> = [".", ",", ";", ":", "!", "?", ")", "]", "}", "\u{201D}", "\u{2019}", "\"", "'"]

    private static func edits(for pieces: [Piece], in text: String) -> [Edit] {
        let starts = Set(pieces.map { piece -> String.Index in
            switch piece {
            case .mark(let region): return region.lower
            case .literal(let range, _): return range.lowerBound
            }
        })
        var edits: [Edit] = []
        for (position, piece) in pieces.enumerated() {
            switch piece {
            case .literal(let range, let capital):
                edits.append(literalEdit(range, capital: capital, in: text))
            case .mark(let region):
                let previous = position > 0 ? markRegion(of: pieces[position - 1]) : nil
                let next = position + 1 < pieces.count ? markRegion(of: pieces[position + 1]) : nil
                let touchesPrevious = previous?.upper == region.lower
                edits.append(Edit(range: region.lower..<region.upper, replacement: replacement(
                    for: region, after: touchesPrevious ? previous : nil,
                    before: next?.lower == region.upper ? next : nil, in: text)))
                if let capital = capitalization(after: region, avoiding: starts, in: text) { edits.append(capital) }
            }
        }
        return edits
    }

    private static func markRegion(of piece: Piece) -> Region? {
        if case .mark(let region) = piece { return region }
        return nil
    }

    /// "literal period": the escape word goes and the word stays, opening
    /// with a capital if the escape did.
    private static func literalEdit(_ range: Range<String.Index>, capital: Bool, in text: String) -> Edit {
        guard capital, range.upperBound < text.endIndex else { return Edit(range: range, replacement: "") }
        let end = text.index(after: range.upperBound)
        return Edit(range: range.lowerBound..<end, replacement: text[range.upperBound].uppercased())
    }

    /// The mark and the spaces its attachment gives it — the space between two
    /// touching marks belongs to the second.
    private static func replacement(for region: Region, after previous: Region?, before next: Region?, in text: String) -> String {
        let attachment = region.mark.attachment
        var lead = ""
        if attachment.wantsSpaceBefore, region.lower > text.startIndex {
            lead = previous.map { $0.mark.attachment.owesSpaceAfter ? " " : "" } ?? " "
        }
        var trail = ""
        if attachment.owesSpaceAfter, region.upper < text.endIndex, next == nil, !attaching.contains(text[region.upper]) {
            trail = " "
        }
        return lead + region.mark.symbol + trail
    }

    /// A full stop, question mark or exclamation mark opens the next sentence
    /// with a capital — unless what follows is itself being rewritten.
    private static func capitalization(after region: Region, avoiding starts: Set<String.Index>, in text: String) -> Edit? {
        guard sentenceEnds.contains(region.mark.symbol), region.upper < text.endIndex,
              !starts.contains(region.upper) else { return nil }
        let next = text[region.upper]
        guard next.isLetter, next.isLowercase else { return nil }
        return Edit(range: region.upper..<text.index(after: region.upper), replacement: next.uppercased())
    }

    private static func stitch(_ text: String, _ edits: [Edit]) -> String {
        var result = ""
        var cursor = text.startIndex
        for edit in edits.sorted(by: { $0.range.lowerBound < $1.range.lowerBound }) {
            result += text[cursor..<edit.range.lowerBound]
            result += edit.replacement
            cursor = edit.range.upperBound
        }
        result += text[cursor...]
        return result
    }
}
