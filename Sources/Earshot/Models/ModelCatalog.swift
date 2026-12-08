import Foundation

/// Every model Earshot can run, in the order the pane lists them.
enum ModelCatalog {
    static let whisperTiny = TranscriptionModel(
        id: "whisper-tiny",
        engine: .whisper,
        name: "Tiny",
        variant: "tiny",
        downloadSize: 75 * 1_000_000,
        languageCodes: nil,
        note: "fastest"
    )

    static let whisperBase = TranscriptionModel(
        id: "whisper-base",
        engine: .whisper,
        name: "Base",
        variant: "base",
        downloadSize: 145 * 1_000_000,
        languageCodes: nil,
        note: nil
    )

    /// Whisper's English-only build of Base. The same size and speed, more
    /// accurate on English, and unable to transcribe anything else — which is
    /// what makes the language selection narrow when it is activated.
    static let whisperBaseEnglish = TranscriptionModel(
        id: "whisper-base-en",
        engine: .whisper,
        name: "Base English",
        variant: "base.en",
        downloadSize: 145 * 1_000_000,
        languageCodes: ["en"],
        note: nil
    )

    static let whisperSmall = TranscriptionModel(
        id: "whisper-small",
        engine: .whisper,
        name: "Small",
        variant: "small",
        downloadSize: 480 * 1_000_000,
        languageCodes: nil,
        note: nil
    )

    static let whisperLargeTurbo = TranscriptionModel(
        id: "whisper-large-v3-turbo",
        engine: .whisper,
        name: "Large v3 Turbo",
        variant: "large-v3-v20240930_turbo",
        downloadSize: 1_600 * 1_000_000,
        languageCodes: nil,
        note: "most accurate"
    )

    /// NVIDIA's transducer model, English only. Faster than Whisper at
    /// comparable accuracy on English, and unable to transcribe anything else.
    static let parakeetV2 = TranscriptionModel(
        id: "parakeet-tdt-0.6b-v2",
        engine: .parakeet,
        name: "TDT 0.6B v2",
        variant: ParakeetVariant.v2.variant,
        downloadSize: 452 * 1_000_000,
        languageCodes: ["en"],
        note: nil
    )

    /// The multilingual build of the same model.
    ///
    /// The languages are the twenty-four the model was trained on that Earshot
    /// also lists — not FluidAudio's `Language`, which is a script classifier
    /// for the decode hint and names several the model never saw. Claiming one
    /// of those would put a language in the picker that comes back as noise,
    /// which is R-98 in a new engine. The twenty-fifth, Maltese, is missing from
    /// `RecognitionLanguage.all` rather than from the model.
    static let parakeetV3 = TranscriptionModel(
        id: "parakeet-tdt-0.6b-v3",
        engine: .parakeet,
        name: "TDT 0.6B v3",
        variant: ParakeetVariant.v3.variant,
        downloadSize: 470 * 1_000_000,
        languageCodes: [
            "bg", "cs", "da", "de", "el", "en", "es", "et", "fi", "fr", "hr", "hu",
            "it", "lt", "lv", "nl", "pl", "pt", "ro", "ru", "sk", "sl", "sv", "uk",
        ],
        note: nil
    )

    /// moondream's post-training of v3, converted by FluidInference: the same
    /// languages, and a lower error rate in every one of them (FLEURS 11.7%
    /// against 14.8% for v3, LibriSpeech test-other 3.8% against 4.1%) at the
    /// same speed, for 160 MB more on disk.
    static let parakeetUltra = TranscriptionModel(
        id: "parakeet-ultra",
        engine: .parakeet,
        name: "Ultra",
        variant: ParakeetVariant.ultra.variant,
        downloadSize: 631 * 1_000_000,
        languageCodes: parakeetV3.languageCodes,
        note: "most accurate"
    )

    /// Cohere's encoder-decoder, the smaller of the two Transcribe 2 models:
    /// fewer errors than Ultra in English and in every language the two share,
    /// at a few times Ultra's time per batch — about a tenth of a second for a
    /// sentence. Its transcripts are always the clean kind, with fillers such
    /// as "um" left out.
    static let cohereTranscribe2Nano = TranscriptionModel(
        id: "cohere-transcribe-2.0-nano",
        engine: .cohere,
        name: "Transcribe 2 Nano",
        variant: CohereVariant.transcribe2Nano.variant,
        downloadSize: 530 * 1_000_000,
        languageCodes: ["ar", "de", "el", "en", "es", "fr", "it", "ja", "ko", "nl", "pl", "pt", "vi", "zh"],
        note: "drops filler words"
    )

    private static let whisperModels: [TranscriptionModel] = [
        whisperTiny, whisperBase, whisperBaseEnglish, whisperSmall, whisperLargeTurbo,
    ]

    private static let parakeetModels: [TranscriptionModel] = [parakeetV2, parakeetV3, parakeetUltra]

    private static let cohereModels: [TranscriptionModel] = [cohereTranscribe2Nano]

    static let all: [TranscriptionModel] = cohereModels + parakeetModels + whisperModels

    /// The most accurate model Earshot runs, and still back in about a tenth of
    /// a second for a sentence — well before the user has finished their next
    /// one. Its fourteen languages are the price: setup preselects it, and
    /// anyone who needs another language picks a Whisper model there instead.
    static let defaultModel = cohereTranscribe2Nano

    static func model(id: String) -> TranscriptionModel? {
        all.first { $0.id == id }
    }

    /// The catalogue as the pane draws it: engines in a fixed order, each with
    /// its models, and no heading for an engine that offers nothing.
    static func grouped(_ models: [TranscriptionModel] = all) -> [(engine: TranscriptionEngineKind, models: [TranscriptionModel])] {
        TranscriptionEngineKind.allCases.compactMap { engine in
            let inEngine = models.filter { $0.engine == engine }
            return inEngine.isEmpty ? nil : (engine, inEngine)
        }
    }
}
