import Foundation

/// One mark of punctuation that can be said aloud: what is said, what it
/// writes, and how it sits against the words around it.
/// `Specs/SpokenPunctuation.md`.
///
/// The one table both the converter and the list in Settings read, so what the
/// list says works is what works.
struct SpokenMark: Identifiable {
    enum Attachment {
        /// Against the word before it, a space after: `.` `,` `?` `)`
        case closing
        /// A space before it, against the word after: `(` `“`
        case opening
        /// Against the words either side: the `-` in "well-known"
        case joining
        /// A space either side: the `-` in "wait - what"
        case spaced

        var wantsSpaceBefore: Bool { self == .opening || self == .spaced }
        var owesSpaceAfter: Bool { self == .closing || self == .spaced }
    }

    /// Every way of saying it, in lowercase words. The first is the one the
    /// list leads with.
    let phrases: [String]

    /// What is written.
    let symbol: String
    let attachment: Attachment

    /// A phrase using it, as it is said and as it reads once written. Shown in
    /// the list, and run by the tests against every form in `phrases`.
    let said: String
    let written: String

    var id: String { phrases[0] }

    /// Whether punctuation the model wrote right after the command is its own
    /// guess at where the sentence ends, and goes with the command.
    ///
    /// It is for everything but the marks that close something: after a
    /// question mark a full stop is the model ending a sentence the user has
    /// already ended, but after a closing bracket or quote it is the sentence
    /// ending there — "(see below), thanks" — and stays.
    var absorbsPunctuationAfter: Bool {
        attachment != .closing || ".,?!;:".contains(symbol.prefix(1))
    }
}

extension SpokenMark {
    /// Quotes are curly and the ellipsis is three full stops, both because of
    /// how `InsertionSpacing` reads what it is given: a straight `"` is an
    /// opening and a closing quote at once, and it has no way to tell which,
    /// and `…` is not among the marks that attach to the word before.
    static let all: [SpokenMark] = [
        SpokenMark(phrases: ["period", "full stop"], symbol: ".", attachment: .closing,
                   said: "that is all period", written: "that is all."),
        SpokenMark(phrases: ["comma"], symbol: ",", attachment: .closing,
                   said: "well comma maybe", written: "well, maybe"),
        SpokenMark(phrases: ["question mark"], symbol: "?", attachment: .closing,
                   said: "is that right question mark", written: "is that right?"),
        SpokenMark(phrases: ["exclamation mark", "exclamation point"], symbol: "!", attachment: .closing,
                   said: "what a day exclamation mark", written: "what a day!"),
        SpokenMark(phrases: ["colon"], symbol: ":", attachment: .closing,
                   said: "note colon call me", written: "note: call me"),
        SpokenMark(phrases: ["semicolon", "semi colon"], symbol: ";", attachment: .closing,
                   said: "first semicolon second", written: "first; second"),
        SpokenMark(phrases: ["ellipsis", "dot dot dot"], symbol: "...", attachment: .closing,
                   said: "well ellipsis maybe", written: "well... maybe"),
        SpokenMark(phrases: ["open parenthesis", "open paren"], symbol: "(", attachment: .opening,
                   said: "see open parenthesis below close parenthesis", written: "see (below)"),
        SpokenMark(phrases: ["close parenthesis", "close paren"], symbol: ")", attachment: .closing,
                   said: "see open parenthesis below close parenthesis", written: "see (below)"),
        SpokenMark(phrases: ["open quote"], symbol: "\u{201C}", attachment: .opening,
                   said: "he said open quote hello close quote", written: "he said \u{201C}hello\u{201D}"),
        SpokenMark(phrases: ["close quote", "end quote"], symbol: "\u{201D}", attachment: .closing,
                   said: "he said open quote hello close quote", written: "he said \u{201C}hello\u{201D}"),
        SpokenMark(phrases: ["hyphen"], symbol: "-", attachment: .joining,
                   said: "a well hyphen known fact", written: "a well-known fact"),
        SpokenMark(phrases: ["dash"], symbol: "-", attachment: .spaced,
                   said: "wait dash what", written: "wait - what"),
    ]
}
