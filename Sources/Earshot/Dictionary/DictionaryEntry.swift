import Foundation

/// One line of the user's dictionary: what they say, and what to write.
///
/// An empty `replacement` makes it a spelling — the phrase is written as
/// typed wherever its letters are heard, which is how a name keeps its
/// capitals. A filled one replaces what was said: an abbreviation spelled
/// out, or a snippet of any length.
struct DictionaryEntry: Codable, Equatable, Identifiable {
    var id = UUID()
    var phrase: String
    var replacement: String = ""
}

extension Array where Element == DictionaryEntry {
    /// These entries and whichever of `imported` say something new — a phrase
    /// not already here, without regard to case — with how many that was.
    func adding(_ imported: [DictionaryEntry]) -> (entries: [DictionaryEntry], added: Int) {
        var known = Set(map { $0.phrase.trimmingCharacters(in: .whitespaces).lowercased() })
        var entries = self
        for entry in imported {
            let phrase = entry.phrase.trimmingCharacters(in: .whitespaces).lowercased()
            guard !phrase.isEmpty, known.insert(phrase).inserted else { continue }
            entries.append(DictionaryEntry(phrase: entry.phrase, replacement: entry.replacement))
        }
        return (entries, entries.count - count)
    }
}
