import XCTest
@testable import Earshot

/// `Specs/SubmitCommand.md`: when the phrase is a command and when it is only
/// a word, and what is left to paste.
final class SubmitCommandTests: XCTestCase {
    private let enter = SubmitCommand(phrase: "enter")

    private func pressed(_ text: String) -> SubmitCommand.Result {
        SubmitCommand.Result(text: text, pressesReturn: true)
    }

    private func unchanged(_ text: String) -> SubmitCommand.Result {
        SubmitCommand.Result(text: text, pressesReturn: false)
    }

    func testThePhraseOnItsOwnOnlyPressesReturn() {
        XCTAssertEqual(enter.apply(to: "Enter."), pressed(""))
        XCTAssertEqual(enter.apply(to: "enter"), pressed(""))
    }

    /// A pause before it is written as the end of a sentence: that sentence is
    /// pasted, full stop and all, and Return follows.
    func testAfterASentenceThatSentenceIsPastedFirst() {
        XCTAssertEqual(enter.apply(to: "Review this PR. Enter."), pressed("Review this PR."))
        XCTAssertEqual(enter.apply(to: "Is that right? Enter!"), pressed("Is that right?"))
    }

    /// A shorter pause is written as a comma, which has nothing left to join.
    func testAfterACommaTheCommaGoes() {
        XCTAssertEqual(enter.apply(to: "Review this PR, enter."), pressed("Review this PR"))
        XCTAssertEqual(enter.apply(to: "Review this PR — enter"), pressed("Review this PR"))
    }

    /// Run into the sentence, it is part of what was said.
    func testRunIntoASentenceItIsOnlyAWord() {
        XCTAssertEqual(enter.apply(to: "Please enter."), unchanged("Please enter."))
        XCTAssertEqual(enter.apply(to: "Press enter"), unchanged("Press enter"))
        XCTAssertEqual(SubmitCommand(phrase: "send").apply(to: "Did you send?"), unchanged("Did you send?"))
    }

    func testOnlyTheEndOfWhatWasSaidCounts() {
        XCTAssertEqual(enter.apply(to: "Enter, then type your name."), unchanged("Enter, then type your name."))
        XCTAssertEqual(enter.apply(to: "Hit the enter key."), unchanged("Hit the enter key."))
    }

    func testAPhraseOfSeveralWords() {
        let pressEnter = SubmitCommand(phrase: "Press enter")

        XCTAssertEqual(pressEnter.apply(to: "Looks good. Press enter."), pressed("Looks good."))
        XCTAssertEqual(pressEnter.apply(to: "press ENTER"), pressed(""))
        XCTAssertEqual(pressEnter.apply(to: "Looks good. Enter."), unchanged("Looks good. Enter."),
                       "half the phrase is not the phrase")
    }

    func testCaseAndPunctuationInThePhraseDoNotMatter() {
        XCTAssertEqual(SubmitCommand(phrase: "  Send!  ").apply(to: "Done. SEND."), pressed("Done."))
    }

    func testAnEmptyPhraseIsNoCommand() {
        XCTAssertEqual(SubmitCommand(phrase: "").apply(to: "Done. Enter."), unchanged("Done. Enter."))
        XCTAssertEqual(SubmitCommand(phrase: " , ").apply(to: "Enter."), unchanged("Enter."))
    }

    func testAWordThatOnlyEndsLikeThePhraseIsNotIt() {
        XCTAssertEqual(enter.apply(to: "Ask the presenter."), unchanged("Ask the presenter."))
    }
}
