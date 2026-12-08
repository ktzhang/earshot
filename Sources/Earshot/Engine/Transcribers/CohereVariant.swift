import FluidAudio
import Foundation

/// The one place that knows FluidAudio's names for the Cohere models Earshot
/// offers, and how they sit on disk.
///
/// `TranscriptionModel.variant` holds the folder `ModelHub` downloads the model
/// into, as Parakeet's does, so the catalogue and the library agree on one
/// string rather than two that have to be kept in step.
enum CohereVariant: CaseIterable {
    /// Cohere Transcribe 2 Nano: 450M parameters, an INT8 encoder and an FP16
    /// decoder.
    case transcribe2Nano

    init?(model: TranscriptionModel) {
        guard model.engine == .cohere,
              let match = Self.allCases.first(where: { $0.variant == model.variant }) else {
            return nil
        }
        self = match
    }

    /// The checkpoint `CoherePipeline` builds its prompt for. Every Cohere
    /// export uses the same file names, so this is also what `loadModels`
    /// checks the decoder's shape against.
    var checkpoint: CohereAsrConfig.Model {
        switch self {
        case .transcribe2Nano: return .transcribe2Nano
        }
    }

    /// The folder beneath the engine's directory that `ModelHub` puts the model
    /// in — `cohere-transcribe-2.0-nano/q8` — taken from the library so that a
    /// rename upstream cannot strand a download.
    var variant: String { checkpoint.repo.folderName }
}

// MARK: - On disk

extension CohereVariant {
    /// Whether `folder` holds a model `CoherePipeline.loadModels` can load:
    /// every file the library requires, each compiled bundle whole.
    func isComplete(at folder: URL) -> Bool {
        ModelNames.CohereTranscribe.requiredModels.allSatisfy { name in
            let url = folder.appendingPathComponent(name)
            return name.hasSuffix(".mlmodelc")
                ? CompiledModelBundle.isLoadable(at: url)
                : FileManager.default.fileExists(atPath: url.path)
        }
    }

    /// Fetch the model into `base`, reporting progress from 0 to 1.
    func download(to base: URL, report: @escaping @Sendable (Double) -> Void) async throws {
        try await ModelHub.download(checkpoint.repo, to: base, progressHandler: { progress in
            report(Self.downloadFraction(progress.fractionCompleted))
        })
    }

    /// `ModelHub.download` reports a repository as the first half of a load —
    /// downloading takes 0 to 0.5, compiling the rest — and a download on its
    /// own never compiles, so left alone the row would stop half full.
    static func downloadFraction(_ reported: Double) -> Double {
        min(1, reported * 2)
    }

    /// The repository's folder, which holds the model's `q8` subfolder and
    /// nothing else, so that removing the model leaves nothing behind.
    func repositoryFolder(in base: URL) -> URL {
        base.appendingPathComponent(variant.split(separator: "/").first.map(String.init) ?? variant)
    }
}
