import XCTest
@testable import Earshot

/// `BatchRules` applied chunk by chunk: where an utterance starts, what is
/// kept from before it, and the pause that ends it — `Specs/Dictation.md`
/// without a microphone.
final class UtteranceTests: XCTestCase {
    private let speech = [Float](repeating: 0.1, count: WakeWordDetector.chunkSamples)
    private let quiet = [Float](repeating: 0, count: WakeWordDetector.chunkSamples)

    func testSpeechStartsOnTheFirstChunkThatCarriesIt() {
        var utterance = Utterance()

        XCTAssertEqual(utterance.add(quiet, pause: 1.5), .recording)
        XCTAssertFalse(utterance.heardSpeech)
        XCTAssertEqual(utterance.add(speech, pause: 1.5), .speechStarted)
        XCTAssertTrue(utterance.heardSpeech)
        XCTAssertEqual(utterance.add(speech, pause: 1.5), .recording, "it starts once")
    }

    /// Quiet that is kept indefinitely waits to be pasted with the next real
    /// utterance, so before speech only the pre-roll survives.
    func testOnlyThePreRollIsKeptBeforeSpeech() {
        var utterance = Utterance()

        for _ in 0..<(BatchRules.preRollChunks * 4) {
            _ = utterance.add(quiet, pause: 1.5)
        }

        XCTAssertEqual(utterance.chunks.count, BatchRules.preRollChunks)
    }

    func testQuietBeforeSpeechNeverEndsIt() {
        var utterance = Utterance()

        for _ in 0..<200 {
            XCTAssertNotEqual(utterance.add(quiet, pause: 0.5), .ended)
        }
    }

    /// **Pause before inserting**: the utterance ends on exactly as much quiet
    /// as was asked for, at either end of the slider and in the middle.
    func testThePauseEndsItAfterExactlyThatMuchQuiet() {
        for pause in [0.5, BatchRules.defaultSilenceDuration, 3.0] {
            var utterance = Utterance()
            _ = utterance.add(speech, pause: pause)

            for _ in 1..<BatchRules.silenceChunks(for: pause) {
                XCTAssertEqual(utterance.add(quiet, pause: pause), .recording, "too soon for a \(pause)s pause")
            }
            XCTAssertEqual(utterance.add(quiet, pause: pause), .ended, "\(pause)s of quiet ends it")
        }
    }

    /// Speaking again before the pause is up starts the count over: a breath
    /// mid-sentence is part of the sentence.
    func testSpeakingAgainStartsTheCountOver() {
        var utterance = Utterance()
        let almost = BatchRules.silenceChunks(for: 1.5) - 1
        _ = utterance.add(speech, pause: 1.5)

        for _ in 0..<almost { _ = utterance.add(quiet, pause: 1.5) }
        XCTAssertEqual(utterance.add(speech, pause: 1.5), .recording)
        for _ in 0..<almost {
            XCTAssertEqual(utterance.add(quiet, pause: 1.5), .recording, "the earlier quiet no longer counts")
        }
    }

    func testTheAudioIsEveryChunkKeptInOrder() {
        var utterance = Utterance()
        _ = utterance.add(speech, pause: 1.5)
        _ = utterance.add(quiet, pause: 1.5)

        XCTAssertEqual(utterance.audio, speech + quiet)
    }

    func testIsFullAtTheBatchCap() {
        var utterance = Utterance()
        _ = utterance.add(speech, pause: 1.5)

        while utterance.chunks.count < BatchRules.maxChunks {
            XCTAssertFalse(utterance.isFull)
            _ = utterance.add(speech, pause: 1.5)
        }
        XCTAssertTrue(utterance.isFull)
    }
}
