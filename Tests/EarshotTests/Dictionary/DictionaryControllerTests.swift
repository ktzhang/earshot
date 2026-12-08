import XCTest
@testable import Earshot

/// The dictionary in the path a transcription takes to the pasteboard: after
/// the annotation filter, before the command is looked for.
@MainActor
final class DictionaryControllerTests: EarshotTestCase {
    func testTheDictionaryIsAppliedToWhatIsPasted() async throws {
        let harness = try await makeHarness(transcribing: "btw kevin zhang called.") {
            $0.dictionaryEntries = [DictionaryEntry(phrase: "btw", replacement: "by the way"), DictionaryEntry(phrase: "Kevin Zhang")]
        }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("the text is pasted") { harness.injector.injected.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["By the way Kevin Zhang called."])
        XCTAssertEqual(harness.appState.recentTranscriptions, ["By the way Kevin Zhang called."])
    }

    /// A snippet can end in the send command: the dictionary runs first, and
    /// the command is still found at the end of what it wrote.
    func testASnippetCanBeSent() async throws {
        let harness = try await makeHarness(transcribing: "My email address. Send.") {
            $0.dictionaryEntries = [DictionaryEntry(phrase: "my email address", replacement: "me@example.com")]
            $0.submitCommandEnabled = true
        }
        defer { harness.controller.stop() }

        try await harness.dictateOneBatch()
        await waitUntil("Return is pressed") { harness.injector.returns.count == 1 }

        XCTAssertEqual(harness.injector.injected, ["me@example.com."])
    }
}
