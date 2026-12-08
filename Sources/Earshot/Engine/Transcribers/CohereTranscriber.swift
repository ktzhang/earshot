import FluidAudio
import Foundation

/// Speech to text, via FluidAudio's CoreML port of Cohere Transcribe 2.
///
/// An encoder-decoder like Whisper, but like Parakeet where the language
/// selection is concerned: the language it is given steers it rather than
/// binds it. Told English, it still writes Polish speech as Polish, so what
/// keeps a transcription inside the selection is `TextLanguage`'s check after
/// the fact.
///
/// Every transcript is the clean kind, with fillers such as "um" left out.
actor CohereTranscriber: Transcribing {
    private let variant: CohereVariant
    private let pipeline = CoherePipeline()
    private var models: CoherePipeline.LoadedModels?

    /// Where the service puts Cohere's weights.
    static var downloadBase: URL {
        TranscriptionModelService.defaultBaseDirectory(for: .cohere)
    }

    init(model: TranscriptionModel = ModelCatalog.cohereTranscribe2Nano) {
        // A model from another engine here would be a programmer error at the
        // factory, not something to fail a dictation over.
        variant = CohereVariant(model: model) ?? .transcribe2Nano
    }

    /// Load the weights the service has already fetched.
    ///
    /// `loadModels` only reads the folder — a missing file is an error here,
    /// never a download. Compiling for the Neural Engine happens inside it,
    /// about 17 s the first time a new build loads the model and a fraction of
    /// a second after that, so the first transcription costs no more than any
    /// other.
    func load() async throws {
        guard models == nil else { return }

        let folder = Self.downloadBase.appendingPathComponent(variant.variant)
        models = try await CoherePipeline.loadModels(
            encoderDir: folder,
            decoderDir: folder,
            vocabDir: folder,
            model: variant.checkpoint
        )
    }

    /// Transcribe one batch of speech.
    ///
    /// `translatesUnsupported` is ignored: Cohere has no translate task, and the
    /// setting is disabled while one of its models is active.
    func transcribe(_ audio: [Float],
                    languages: [String],
                    translatesUnsupported: Bool) async throws -> Transcription {
        // Shorter than one mel hop and FluidAudio throws, which would put
        // "Transcription failed" in the menu bar for what was a click.
        guard let models, audio.count >= CohereAsrConfig.MelSpec.hopLength else {
            return Transcription(text: "", language: nil)
        }

        // One selected language is worth naming: on clips under about four
        // seconds Cohere is more accurate told the language than left to detect
        // it. Several are left to the model.
        let hint = languages.count == 1 ? CohereAsrConfig.Language(rawValue: languages[0]) : nil
        let result = try await pipeline.transcribeLong(
            audio: audio,
            models: models,
            language: hint,
            transcriptMode: .clean
        )

        let text = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return TextLanguage.checked(text, selected: languages, hint: hint?.rawValue)
    }
}
