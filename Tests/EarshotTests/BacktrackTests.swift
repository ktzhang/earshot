import XCTest
@testable import Earshot

/// `Specs/Cancelling.md` — "scratch that", "never mind" and "cancel that" take
/// back what was said just before them, read off the transcription.
final class BacktrackTests: XCTestCase {
    private func backtrack(_ text: String) -> Backtrack.Result {
        Backtrack.apply(to: text)
    }

    private func kept(_ text: String) -> Backtrack.Result {
        Backtrack.Result(text: text, tookBack: false, removesPreviousPaste: false)
    }

    // MARK: - Within the utterance

    func testWhatCameBeforeThePhraseIsDroppedAndTheRestPasted() {
        XCTAssertEqual(backtrack("Meet at 3, scratch that, meet at 4."),
                       Backtrack.Result(text: "Meet at 4.", tookBack: true, removesPreviousPaste: false))
    }

    func testEveryPhraseTakesBack() {
        XCTAssertEqual(backtrack("I'll be late, never mind, I'll be on time.").text, "I'll be on time.")
        XCTAssertEqual(backtrack("Tea, cancel that, coffee.").text, "Coffee.")
        XCTAssertEqual(backtrack("Tea, nevermind, coffee.").text, "Coffee.")
    }

    /// Each phrase takes back everything before it, so only the last one counts.
    func testTheLastPhraseWins() {
        XCTAssertEqual(backtrack("A. Scratch that. B. Never mind. C.").text, "C.")
    }

    /// What follows starts the sentence over: a capital, and none of the
    /// punctuation the model wrote for the pause.
    func testTheRestStartsWithACapitalAndNoPunctuation() {
        XCTAssertEqual(backtrack("Meet at three, scratch that, four o'clock.").text, "Four o'clock.")
        XCTAssertEqual(backtrack("Scratch that — meet at 4.").text, "Meet at 4.")
    }

    func testAPhraseAtTheEndTakesBackTheWholeUtterance() {
        XCTAssertEqual(backtrack("Meet at 3. Scratch that."),
                       Backtrack.Result(text: "", tookBack: true, removesPreviousPaste: false))
    }

    // MARK: - The previous paste

    func testAPhraseOnItsOwnTakesBackThePreviousPaste() {
        for alone in ["Scratch that.", "Cancel that.", "nevermind", "SCRATCH THAT!"] {
            XCTAssertEqual(backtrack(alone),
                           Backtrack.Result(text: "", tookBack: true, removesPreviousPaste: true), alone)
        }
    }

    /// A correction often arrives as the next utterance, since Earshot pastes
    /// at every pause.
    func testAPhraseOpeningTheUtteranceTakesBackThePreviousPasteAndPastesTheRest() {
        XCTAssertEqual(backtrack("Scratch that, meet at 4."),
                       Backtrack.Result(text: "Meet at 4.", tookBack: true, removesPreviousPaste: true))
    }

    // MARK: - Ordinary speech

    func testAPhraseRunIntoASentenceIsJustWords() {
        for sentence in ["Never mind the weather.", "Please cancel that order.", "Scratch that hello.", "Hello world."] {
            XCTAssertEqual(backtrack(sentence), kept(sentence), sentence)
        }
    }

    func testNothingSaidIsNothingTakenBack() {
        XCTAssertEqual(backtrack(""), kept(""))
    }

    // MARK: - With the Return command

    /// Applied before the Return command, so a message can be corrected and
    /// sent in one breath.
    func testTheReturnCommandStillEndsWhatIsLeft() {
        let rest = backtrack("Hi, scratch that, hello. Send.").text
        XCTAssertEqual(rest, "Hello. Send.")
        XCTAssertEqual(SubmitCommand(phrase: "send").apply(to: rest),
                       SubmitCommand.Result(text: "Hello.", pressesReturn: true))
    }
}
