import Foundation

/// The user's words, applied to what was said before it is pasted.
/// `Specs/Dictionary.md`.
///
/// An entry matches a run of words whose letters and digits, without regard to
/// case, are the phrase's — so "kevin zhang", "Kevin-Zhang" and "kevinzhang"
/// are all **Kevin Zhang** — joined by spaces or hyphens and never across other
/// punctuation. Matches never overlap: the earliest wins, and the longest of
/// those starting at the same word.
struct PersonalDictionary {
    let entries: [DictionaryEntry]

    /// The most words one phrase is matched across. A snippet's trigger is a
    /// few words; this leaves room without testing every run in a paragraph.
    private static let maxSpan = 8

    private struct Rule {
        let key: String
        let write: String
        let replaces: Bool

        init?(_ entry: DictionaryEntry) {
            let phrase = entry.phrase.trimmingCharacters(in: .whitespacesAndNewlines)
            let replacement = entry.replacement.trimmingCharacters(in: .whitespacesAndNewlines)
            key = PersonalDictionary.key(phrase)
            guard !key.isEmpty else { return nil }
            write = replacement.isEmpty ? phrase : replacement
            replaces = !replacement.isEmpty
        }
    }

    private struct Match {
        let range: Range<String.Index>
        let words: Int
        let rule: Rule
    }

    func apply(to text: String) -> String {
        var rules: [String: Rule] = [:]
        for rule in entries.compactMap(Rule.init) where rules[rule.key] == nil {
            rules[rule.key] = rule
        }
        let words = Words.ranges(in: text)
        guard !rules.isEmpty, !words.isEmpty else { return text }

        var result = text
        for match in Self.matches(of: rules, in: text, words: words).reversed() {
            var write = match.rule.write
            if match.rule.replaces, Self.startsSentence(match.range, in: text), Self.opensWithAWord(write) {
                write = write.prefix(1).uppercased() + write.dropFirst()
            }
            result.replaceSubrange(match.range, with: write)
        }
        return result
    }

    /// Every match, earliest first, none overlapping.
    private static func matches(of rules: [String: Rule], in text: String, words: [Range<String.Index>]) -> [Match] {
        var found: [Match] = []
        var free = text.startIndex
        for start in words.indices where words[start].lowerBound >= free {
            var key = ""
            var best: Match?
            for end in start..<min(words.count, start + maxSpan) {
                if end > start {
                    let gap = text[words[end - 1].upperBound..<words[end].lowerBound]
                    guard gap.allSatisfy({ $0 == " " || $0 == "-" }) else { break }
                }
                key += Self.key(String(text[words[end]]))
                if let rule = rules[key] {
                    best = Match(range: words[start].lowerBound..<words[end].upperBound, words: end - start + 1, rule: rule)
                }
            }
            if let best {
                found.append(best)
                free = best.range.upperBound
            }
        }
        return found
    }

    /// What two phrases are compared by: their letters and digits, lowercased.
    static func key(_ text: String) -> String {
        String(text.lowercased().filter { $0.isLetter || $0.isNumber })
    }

    /// Whether a replacement may take a capital to open a sentence: only when it
    /// opens with a plain lowercase word. An address, a link or code is written
    /// exactly as the user typed it, as a spelling always is.
    private static func opensWithAWord(_ write: String) -> Bool {
        let first = write.prefix { !$0.isWhitespace }
        return first.first?.isLowercase == true && first.allSatisfy { $0.isLetter || ",;:.!?".contains($0) }
    }

    private static func startsSentence(_ range: Range<String.Index>, in text: String) -> Bool {
        let before = text[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = before.last else { return true }
        return ".!?".contains(last)
    }
}
