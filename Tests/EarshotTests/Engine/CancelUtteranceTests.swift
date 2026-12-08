import XCTest
@testable import Earshot

/// `Specs/Cancelling.md` — Esc throws away the utterance being heard or
/// transcribed, and nothing else.
final class CancelUtteranceTests: XCTestCase {
    func testCancellingWhileSpeechIsHeardDropsTheBatch() async throws {
        let harness = await makeEngineHarness()
        try await activate(harness)

        harness.audio.sendSpeech(seconds: 1.0)
        try await harness.waitFor(.speechStart)
        await harness.engine.cancelUtterance()
        harness.audio.sendSilence(seconds: 2.0)

        try await harness.waitFor(.cancelled)
        try await Task.sleep(for: .milliseconds(300))
        let transcriptions = await harness.transcriptions()
        XCTAssertTrue(transcriptions.isEmpty, "the cancelled utterance was transcribed: \(transcriptions)")
    }

    /// Up to the paste: a result that arrives after Esc is dropped.
    func testCancellingWhileTranscribingDropsTheResult() async throws {
        let transcriber = GatedTranscriber()
        let harness = await makeEngineHarness(transcriber: transcriber)
        try await activate(harness)

        harness.audio.sendSpeech(seconds: 1.0)
        harness.audio.sendSilence(seconds: 2.0)
        try await harness.waitFor(.transcribing)
        await harness.engine.cancelUtterance()
        await transcriber.release()

        try await harness.waitFor(.cancelled)
        let transcriptions = await harness.transcriptions()
        XCTAssertTrue(transcriptions.isEmpty, "the cancelled result was pasted: \(transcriptions)")
    }

    /// Nothing is being heard yet, so there is nothing to throw away — and the
    /// request must not linger to cancel the utterance that comes next.
    func testCancellingWhileWaitingForSpeechIsIgnored() async throws {
        let harness = await makeEngineHarness()
        try await activate(harness)

        await harness.engine.cancelUtterance()
        harness.audio.sendSpeech(seconds: 1.0)
        harness.audio.sendSilence(seconds: 2.0)

        try await harness.waitFor(.transcription("hello world"))
        let cancels = await harness.count(of: .cancelled)
        XCTAssertEqual(cancels, 0)
    }

    /// Dictation carries on: the next utterance after a cancel is transcribed
    /// as usual.
    func testTheNextUtteranceAfterACancelIsTranscribed() async throws {
        let harness = await makeEngineHarness()
        try await activate(harness)

        harness.audio.sendSpeech(seconds: 1.0)
        try await harness.waitFor(.speechStart)
        await harness.engine.cancelUtterance()
        harness.audio.sendSilence(seconds: 2.0)
        try await harness.waitFor(.cancelled)

        harness.audio.sendSpeech(seconds: 1.0)
        harness.audio.sendSilence(seconds: 2.0)
        try await harness.waitFor(.transcription("hello world"))
    }
}
