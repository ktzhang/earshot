import XCTest
@testable import Earshot

/// Proves the FluidAudio wiring for Cohere for real: the model loads from where
/// the service put it, the selection holds, and the transcript comes back
/// clean.
///
/// Skipped by default: the first run downloads about half a gigabyte and
/// compiles it for the Neural Engine. Run it with
/// `EARSHOT_RUN_MODEL_TESTS=1 swift test --filter CohereTranscriberTests`.
final class CohereTranscriberTests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["EARSHOT_RUN_MODEL_TESTS"] == "1",
            "set EARSHOT_RUN_MODEL_TESTS=1 to run tests that download Cohere"
        )
    }

    /// Fetches the weights the way the app does, so the test reads the same
    /// layout the transcriber does.
    private func loadedTranscriber() async throws -> CohereTranscriber {
        let model = ModelCatalog.cohereTranscribe2Nano
        let service = await TranscriptionModelService()
        await service.startDownload(model)
        while await service.isDownloading(model) {
            try await Task.sleep(for: .milliseconds(200))
        }
        let downloaded = await service.isDownloaded(model)
        try XCTSkipUnless(downloaded, "\(model.displayName) could not be downloaded")

        let transcriber = CohereTranscriber(model: model)
        try await transcriber.load()
        return transcriber
    }

    private func transcribe(_ sample: SyntheticSample, languages: [String]) async throws -> Transcription {
        let transcriber = try await loadedTranscriber()
        return try await transcriber.transcribe(try sample.load(), languages: languages, translatesUnsupported: false)
    }

    func testTranscribesSpeech() async throws {
        let text = try await transcribe(.sentenceEn, languages: ["en"]).text.lowercased()
        XCTAssertTrue(text.contains("quick") && text.contains("lazy"), "expected the fixture's words, got: \(text)")
    }

    /// R-98, in a third engine: Polish speech must not come back as English.
    func testPolishStaysPolish() async throws {
        let result = try await transcribe(.sentencePl, languages: ["pl"])
        XCTAssertFalse(result.text.isEmpty, "the utterance was dropped as the wrong language")
        XCTAssertEqual(result.language, "pl")
    }

    /// Told English, Cohere still writes Polish as Polish; the check after the
    /// fact is what keeps it out of an English-only user's document.
    func testSpeechOutsideTheSelectedLanguagesIsDropped() async throws {
        let result = try await transcribe(.sentencePl, languages: ["en"])
        XCTAssertTrue(result.text.isEmpty, "Polish reached an English-only document: \(result.text)")
    }

    func testFillerWordsAreLeftOut() async throws {
        let text = try await transcribe(.fillersEn, languages: ["en"]).text
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
        XCTAssertFalse(words.contains("um"), text)
        XCTAssertFalse(words.contains("uh"), text)
        XCTAssertTrue(text.lowercased().contains("leave at noon"), text)
    }

    /// An encoder-decoder can invent text for sound that is not speech, and in
    /// an always-on dictation app that text would be pasted.
    func testSoundThatIsNotSpeechTranscribesToNothing() async throws {
        for sample in [SyntheticSample.coughing, .silence, .backgroundNoise] {
            let text = try await transcribe(sample, languages: ["en"]).text
            XCTAssertTrue(text.isEmpty, "\(sample.rawValue) came back as: \(text)")
        }
    }

    func testTooShortAnUtteranceIsEmptyRatherThanAnError() async throws {
        let transcriber = try await loadedTranscriber()
        let result = try await transcriber.transcribe(Array(repeating: 0, count: 100),
                                                      languages: ["en"],
                                                      translatesUnsupported: false)
        XCTAssertTrue(result.text.isEmpty)
    }

    /// Longer than the model's 35 s window, which `transcribeLong` splits.
    func testAnUtteranceLongerThanTheModelsWindow() async throws {
        let text = try await transcribe(.monologueEn, languages: ["en"]).text.lowercased()
        XCTAssertTrue(text.contains("final sentence"), "the end of a long batch was lost: \(text)")
    }
}
