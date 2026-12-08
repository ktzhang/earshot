import XCTest
@testable import Earshot

/// `Specs/Dictionary.md`: what the user's words do to what was said.
final class PersonalDictionaryTests: XCTestCase {
    private func dictionary(_ entries: [(String, String)]) -> PersonalDictionary {
        PersonalDictionary(entries: entries.map { DictionaryEntry(phrase: $0.0, replacement: $0.1) })
    }

    /// A spelling is written as typed wherever its letters are heard, however
    /// the model spaced or cased them.
    func testASpellingFixesCaseAndSpacing() {
        let names = dictionary([("Kevin Zhang", ""), ("FluidAudio", "")])

        XCTAssertEqual(names.apply(to: "I talked to kevin zhang."), "I talked to Kevin Zhang.")
        XCTAssertEqual(names.apply(to: "I talked to Kevin-Zhang."), "I talked to Kevin Zhang.")
        XCTAssertEqual(names.apply(to: "It runs on fluid audio."), "It runs on FluidAudio.")
    }

    func testAPhraseIsNotMatchedAcrossPunctuation() {
        let names = dictionary([("Kevin Zhang", "")])

        XCTAssertEqual(names.apply(to: "Thanks, kevin. Zhang said so."), "Thanks, kevin. Zhang said so.")
    }

    func testAWordThatOnlyContainsThePhraseIsLeftAlone() {
        XCTAssertEqual(dictionary([("Kevin", "")]).apply(to: "The kevinson report."), "The kevinson report.")
    }

    func testAReplacementIsMadeAnywhereInAnyCase() {
        let btw = dictionary([("btw", "by the way")])

        XCTAssertEqual(btw.apply(to: "I'm late, BTW."), "I'm late, by the way.")
        XCTAssertEqual(btw.apply(to: "I'm late, b-t-w."), "I'm late, by the way.")
    }

    /// Opening a sentence, a replacement opens it with a capital; a spelling is
    /// always written exactly as typed.
    func testAReplacementOpeningASentenceIsCapitalised() {
        let btw = dictionary([("btw", "by the way"), ("iphone", "")])

        XCTAssertEqual(btw.apply(to: "Btw, it works."), "By the way, it works.")
        XCTAssertEqual(btw.apply(to: "It works. btw thanks."), "It works. By the way thanks.")
        XCTAssertEqual(btw.apply(to: "Iphone is fine."), "iphone is fine.", "a spelling keeps the user's own case")
    }

    /// An address, a link or code is not a word to capitalise.
    func testASnippetThatIsNotAWordKeepsItsCase() {
        let email = dictionary([("my email address", "me@example.com")])

        XCTAssertEqual(email.apply(to: "My email address is the one."), "me@example.com is the one.")
    }

    func testASnippetWritesItsWholeText() {
        let snippet = dictionary([("my email address", "me@example.com")])

        XCTAssertEqual(snippet.apply(to: "Send it to my email address, please."), "Send it to me@example.com, please.")
    }

    /// Two entries that could both match take the longer, and nothing written
    /// is matched again.
    func testTheLongestMatchWinsAndWritingIsNotMatchedAgain() {
        let both = dictionary([("Kevin", ""), ("Kevin Zhang", ""), ("Zhang", "ZHANG-ZHANG")])

        XCTAssertEqual(both.apply(to: "kevin zhang called."), "Kevin Zhang called.")
        XCTAssertEqual(dictionary([("a", "a a")]).apply(to: "Say a b."), "Say a a b.", "one pass, not a loop")
    }

    func testEmptyAndBlankEntriesDoNothing() {
        XCTAssertEqual(dictionary([]).apply(to: "Hello."), "Hello.")
        XCTAssertEqual(dictionary([("  ", "nothing"), ("", "")]).apply(to: "Hello."), "Hello.")
    }

    // MARK: - Merging an import

    func testAnImportAddsOnlyWhatIsNew() {
        let existing = [DictionaryEntry(phrase: "Kevin Zhang")]
        let imported = [DictionaryEntry(phrase: "kevin zhang"), DictionaryEntry(phrase: "btw", replacement: "by the way"),
                        DictionaryEntry(phrase: " "), DictionaryEntry(phrase: "BTW", replacement: "something else")]

        let merged = existing.adding(imported)

        XCTAssertEqual(merged.added, 1)
        XCTAssertEqual(merged.entries.map(\.phrase), ["Kevin Zhang", "btw"])
        XCTAssertEqual(merged.entries.adding(imported).added, 0, "importing twice adds nothing the second time")
    }
}
