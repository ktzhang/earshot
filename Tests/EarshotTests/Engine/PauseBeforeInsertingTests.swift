import XCTest
@testable import Earshot

/// **Pause before inserting** in the running engine: `Specs/Dictation.md`. How
/// the pause is counted out chunk by chunk is `UtteranceTests`; this is that
/// count reaching the loop, and the loop keeping it in range.
final class PauseBeforeInsertingTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        try await EngineTestModels.ensure()
    }

    /// **Pause before inserting** shortened: a pause the default would keep
    /// inside the utterance now ends it.
    func testAShorterPauseEndsTheBatchSooner() async throws {
        let transcriber = StubTranscriber()
        let harness = await makeEngineHarness(transcriber: transcriber)
        await harness.engine.setSilenceDuration(0.5)
        try await activate(harness)

        harness.audio.sendSpeech(seconds: 1.0)
        harness.audio.sendSilence(seconds: 1.0)
        harness.audio.sendSpeech(seconds: 1.0)
        harness.audio.sendSilence(seconds: 2.0)

        try await harness.waitForTranscriptions(2)
        let batches = await transcriber.recorded()
        XCTAssertEqual(batches.count, 2, "a one-second pause ends the utterance once half a second is enough")
    }

    /// Lengthened: a two-second pause, which ends a batch by default, stays
    /// inside the utterance.
    func testALongerPauseKeepsAPauseInsideTheBatch() async throws {
        let transcriber = StubTranscriber()
        let harness = await makeEngineHarness(transcriber: transcriber)
        await harness.engine.setSilenceDuration(3.0)
        try await activate(harness)

        harness.audio.sendSpeech(seconds: 1.0)
        harness.audio.sendSilence(seconds: 2.0)
        harness.audio.sendSpeech(seconds: 1.0)
        harness.audio.sendSilence(seconds: 3.5)

        try await harness.waitFor(.transcription("hello world"))
        try await harness.neverSees(.transcribing, count: 2, within: .milliseconds(400))
        let batches = await transcriber.recorded()
        XCTAssertEqual(batches.count, 1, "two seconds of quiet is not the end when three are asked for")
    }

    /// Whatever it is handed, the engine ends batches somewhere sensible.
    func testThePauseIsKeptWithinItsRange() async {
        let harness = await makeEngineHarness()

        await harness.engine.setSilenceDuration(0.01)
        let shortest = await harness.engine.silenceDuration
        await harness.engine.setSilenceDuration(60)
        let longest = await harness.engine.silenceDuration

        XCTAssertEqual(shortest, BatchRules.silenceDurationRange.lowerBound)
        XCTAssertEqual(longest, BatchRules.silenceDurationRange.upperBound)
    }
}
