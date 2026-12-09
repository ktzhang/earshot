import XCTest
@testable import Earshot

/// `Specs/Cancelling.md`, as the user sees it: what "scratch that" leaves in
/// the field, which paste it takes back, and the flash when nothing is left.
@MainActor
final class BacktrackDeliveryTests: EarshotTestCase {
    func testTheRestOfABacktrackedUtteranceIsPasted() async throws {
        let harness = try await makeHarness(transcribing: "Meet at 3, scratch that, meet at 4.")
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()

        await waitUntil("the rest is pasted") { harness.injector.injected == ["Meet at 4."] }
        XCTAssertTrue(harness.injector.removed.isEmpty, "the previous paste is not touched")
        XCTAssertEqual(harness.appState.recentTranscriptions, ["Meet at 4."])
    }

    func testScratchThatOnItsOwnTakesBackThePreviousPaste() async throws {
        let harness = try await makeHarness(transcriber: StubTranscriber(texts: ["Meet at 3.", "Scratch that."]))
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the first utterance is pasted") { harness.injector.injected.count == 1 }
        try await harness.dictateOneBatch()

        await waitUntil("the paste is taken back") { !harness.injector.removed.isEmpty }
        XCTAssertEqual(harness.injector.removed, [Insertion(text: "Meet at 3.", processIdentifier: nil)])
        XCTAssertEqual(harness.injector.injected, ["Meet at 3."], "nothing new is pasted")
        XCTAssertTrue(harness.appState.showCancelled)
    }

    /// The correction that arrives as the next utterance: the old paste goes,
    /// the new one takes its place.
    func testACorrectionReplacesThePreviousPaste() async throws {
        let harness = try await makeHarness(
            transcriber: StubTranscriber(texts: ["Meet at 3.", "Scratch that, meet at 4."]))
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the first utterance is pasted") { harness.injector.injected.count == 1 }
        try await harness.dictateOneBatch()

        await waitUntil("the correction is pasted") { harness.injector.injected.count == 2 }
        XCTAssertEqual(harness.injector.removed.map(\.text), ["Meet at 3."])
        XCTAssertEqual(harness.injector.injected, ["Meet at 3.", "Meet at 4."])
        XCTAssertFalse(harness.appState.showCancelled, "something was pasted, so nothing flashes")
    }

    /// Spoken punctuation is read first, so a spoken "comma" is the pause that
    /// sets the phrase apart.
    func testSpokenCommasSetThePhraseApart() async throws {
        let harness = try await makeHarness(
            transcribing: "Meet at three comma scratch that comma meet at four period",
            configure: { $0.spokenPunctuationEnabled = true })
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()

        await waitUntil("the rest is pasted") { harness.injector.injected == ["Meet at four."] }
        XCTAssertTrue(harness.injector.removed.isEmpty)
    }

    func testAnUtteranceEndingInScratchThatPastesNothingAndFlashes() async throws {
        let harness = try await makeHarness(transcribing: "Meet at 3. Scratch that.")
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()

        await waitUntil("the cancelled state is shown") { harness.appState.showCancelled }
        XCTAssertTrue(harness.injector.injected.isEmpty, "nothing is pasted")
        XCTAssertTrue(harness.injector.removed.isEmpty, "the utterance itself was what it took back")
        XCTAssertTrue(harness.appState.recentTranscriptions.isEmpty)
        XCTAssertEqual(harness.appState.status, .ready, "dictation carries on")
    }

    /// Once a paste is taken back there is nothing for a second "scratch
    /// that" to remove.
    func testAPasteIsTakenBackOnlyOnce() async throws {
        let harness = try await makeHarness(
            transcriber: StubTranscriber(texts: ["Meet at 3.", "Scratch that.", "Scratch that."]))
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the first utterance is pasted") { harness.injector.injected.count == 1 }
        try await harness.dictateOneBatch()
        await waitUntil("the paste is taken back") { harness.injector.removed.count == 1 }
        try await harness.dictateOneBatch()
        try await Task.sleep(for: .milliseconds(400))

        XCTAssertEqual(harness.injector.removed.count, 1)
    }

    /// A message Return has sent has left the field.
    func testASentMessageIsNotTakenBack() async throws {
        let harness = try await makeHarness(
            transcriber: StubTranscriber(texts: ["Hello. Send.", "Scratch that."]),
            configure: { $0.submitCommandEnabled = true })
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the message is sent") { harness.injector.returns == [true] }
        try await harness.dictateOneBatch()

        await waitUntil("the cancelled state is shown") { harness.appState.showCancelled }
        XCTAssertTrue(harness.injector.removed.isEmpty)
    }

    /// "Scratch that" goes first, so a message can be corrected and sent in
    /// one breath.
    func testScratchThatComesBeforeTheReturnCommand() async throws {
        let harness = try await makeHarness(transcribing: "Hi, scratch that, hello. Send.",
                                            configure: { $0.submitCommandEnabled = true })
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()

        await waitUntil("the rest is pasted and sent") { harness.injector.returns == [true] }
        XCTAssertEqual(harness.injector.injected, ["Hello."])
    }
}
