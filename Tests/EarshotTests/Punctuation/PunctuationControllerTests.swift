import XCTest
@testable import Earshot

/// Spoken punctuation in the path a transcription takes to the pasteboard:
/// after the annotation filter, before the dictionary, before the command.
@MainActor
final class PunctuationControllerTests: EarshotTestCase {
    func testWhatIsSaidIsWrittenAsSymbols() async throws {
        let harness = try await makeHarness(transcribing: "Is that right question mark")
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the text is pasted") { harness.injector.injected.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Is that right?"])
        XCTAssertEqual(harness.appState.recentTranscriptions, ["Is that right?"])
    }

    func testTurnedOffTheWordsArePastedAsSaid() async throws {
        let harness = try await makeHarness(transcribing: "Is that right question mark") {
            $0.spokenPunctuationEnabled = false
        }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the text is pasted") { harness.injector.injected.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Is that right question mark"])
    }

    /// A snippet is the user's own text and is never altered: the word
    /// "period" in one is a word, because punctuation runs before the
    /// dictionary writes it.
    func testASnippetHoldingACommandWordIsLeftAlone() async throws {
        let harness = try await makeHarness(transcribing: "extension text") {
            $0.dictionaryEntries = [DictionaryEntry(phrase: "extension text", replacement: "Please extend the trial period")]
        }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the text is pasted") { harness.injector.injected.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Please extend the trial period"])
    }

    /// "…this PR period send": the full stop it writes is what sets the
    /// command apart, so the text is pasted and Return pressed.
    func testASpokenFullStopSetsTheSendCommandApart() async throws {
        let harness = try await makeHarness(transcribing: "Review this pull request period send.") {
            $0.submitCommandEnabled = true
        }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("Return is pressed") { harness.injector.returns.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Review this pull request."])
    }
}
