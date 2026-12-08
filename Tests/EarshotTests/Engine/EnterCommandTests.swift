import XCTest
@testable import Earshot

/// `Specs/SubmitCommand.md` through the controller: what reaches the
/// pasteboard, what the menu keeps, and whether Return follows.
///
/// The command is off on a fresh install, so every test that wants it says so.
@MainActor
final class EnterCommandTests: EarshotTestCase {
    func testThePhraseAtTheEndPastesTheRestThenPressesReturn() async throws {
        let harness = try await makeHarness(transcribing: "Review this PR. Send.") { $0.submitCommandEnabled = true }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("Return is pressed") { harness.injector.returns.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Review this PR."])
        XCTAssertEqual(harness.injector.returns, [true], "behind the paste")
        XCTAssertEqual(harness.appState.recentTranscriptions, ["Review this PR."],
                       "the menu keeps what was pasted, not the command")
    }

    func testThePhraseOnItsOwnOnlyPressesReturn() async throws {
        let harness = try await makeHarness(transcribing: "Send.") { $0.submitCommandEnabled = true }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("Return is pressed") { harness.injector.returns.count == 1 }

        XCTAssertTrue(harness.injector.injected.isEmpty, "there is nothing to paste")
        XCTAssertEqual(harness.injector.returns, [false], "at once, with no paste to wait for")
        XCTAssertTrue(harness.appState.recentTranscriptions.isEmpty)
    }

    /// Run into the sentence, the phrase is a word like any other.
    func testThePhraseRunIntoASentenceIsPasted() async throws {
        let harness = try await makeHarness(transcribing: "Ready to send.") { $0.submitCommandEnabled = true }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the text is pasted") { harness.injector.injected.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Ready to send."])
        XCTAssertTrue(harness.injector.returns.isEmpty)
    }

    /// Off is how a fresh install has it: the phrase is pasted like the rest.
    func testOffThePhraseIsPastedWithTheRest() async throws {
        let harness = try await makeHarness(transcribing: "Review this PR. Send.")
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the text is pasted") { harness.injector.injected.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Review this PR. Send."])
        XCTAssertTrue(harness.injector.returns.isEmpty)
    }

    func testTheUsersOwnPhraseIsTheOneListenedFor() async throws {
        let harness = try await makeHarness(transcribing: "Ship it. Enter.") {
            $0.submitCommandEnabled = true
            $0.submitPhrase = "enter"
        }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("Return is pressed") { harness.injector.returns.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Ship it."])
    }
}
