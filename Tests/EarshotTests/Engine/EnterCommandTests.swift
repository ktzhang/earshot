import XCTest
@testable import Earshot

/// `Specs/SubmitCommand.md` through the controller: what reaches the
/// pasteboard, what the menu keeps, and whether Return follows.
@MainActor
final class EnterCommandTests: EarshotTestCase {
    func testThePhraseAtTheEndPastesTheRestThenPressesReturn() async throws {
        let harness = try await makeHarness(transcribing: "Review this PR. Enter.")
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("Return is pressed") { harness.injector.returns.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Review this PR."])
        XCTAssertEqual(harness.injector.returns, [true], "behind the paste")
        XCTAssertEqual(harness.appState.recentTranscriptions, ["Review this PR."],
                       "the menu keeps what was pasted, not the command")
    }

    func testThePhraseOnItsOwnOnlyPressesReturn() async throws {
        let harness = try await makeHarness(transcribing: "Enter.")
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("Return is pressed") { harness.injector.returns.count == 1 }

        XCTAssertTrue(harness.injector.injected.isEmpty, "there is nothing to paste")
        XCTAssertEqual(harness.injector.returns, [false], "at once, with no paste to wait for")
        XCTAssertTrue(harness.appState.recentTranscriptions.isEmpty)
    }

    /// Run into the sentence, the phrase is a word like any other.
    func testThePhraseRunIntoASentenceIsPasted() async throws {
        let harness = try await makeHarness(transcribing: "Then press enter.")
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the text is pasted") { harness.injector.injected.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Then press enter."])
        XCTAssertTrue(harness.injector.returns.isEmpty)
    }

    func testTurnedOffThePhraseIsPastedWithTheRest() async throws {
        let harness = try await makeHarness(transcribing: "Review this PR. Enter.") {
            $0.submitCommandEnabled = false
        }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the text is pasted") { harness.injector.injected.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Review this PR. Enter."])
        XCTAssertTrue(harness.injector.returns.isEmpty)
    }

    func testTheUsersOwnPhraseIsTheOneListenedFor() async throws {
        let harness = try await makeHarness(transcribing: "Ship it. Send.") { $0.submitPhrase = "send" }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("Return is pressed") { harness.injector.returns.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["Ship it."])
    }
}
