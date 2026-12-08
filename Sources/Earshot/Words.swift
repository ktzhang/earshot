import Foundation

/// The words of a transcription, as ranges into it — letters, digits and
/// apostrophes, so "don't" is one word and "e-mail" is two.
///
/// Ranges rather than strings, so whatever reads them can cut the text
/// around a word without losing the punctuation and spacing between.
enum Words {
    static func ranges(in text: String) -> [Range<String.Index>] {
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
