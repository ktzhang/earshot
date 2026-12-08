import FluidAudio
import Foundation

/// The one place that knows FluidAudio's names for the models Earshot offers.
///
/// `TranscriptionModel.variant` holds the directory name FluidAudio lays a model
/// out in, so the catalogue and the library agree on one string rather than two
/// that have to be kept in step.
enum ParakeetVariant: CaseIterable {
    case v2
    case v3
    /// moondream's post-training of v3: the same architecture, tokenizer and
    /// component contract, more accurate in every language v3 covers.
    case ultra

    /// The encoder build to fetch, check for and load.
    ///
    /// A single constant rather than three call sites choosing for themselves:
    /// `download`, `modelsExist` and `load` each take a precision and name a
    /// different encoder file per value, so disagreement means the service
    /// reports a model downloaded that the transcriber then cannot find.
    static let encoderPrecision: ParakeetEncoderPrecision = .int8

    init?(variant: String) {
        guard let match = ParakeetVariant.allCases.first(where: { $0.variant == variant }) else {
            return nil
        }
        self = match
    }

    init?(model: TranscriptionModel) {
        guard model.engine == .parakeet else { return nil }
        self.init(variant: model.variant)
    }

    var version: AsrModelVersion {
        switch self {
        case .v2: return .v2
        case .v3: return .v3
        case .ultra: return .ultra
        }
    }

    private var repo: Repo {
        switch self {
        case .v2: return .parakeetV2
        case .v3: return .parakeetV3
        case .ultra: return .parakeetUltra
        }
    }

    /// The directory FluidAudio puts this model in, taken from the library
    /// rather than spelled out here — a repository renamed upstream would
    /// otherwise silently re-download into a directory nothing reads.
    var variant: String { repo.folderName }
}

// MARK: - On disk

extension ParakeetVariant {
    /// Whether `folder` holds the whole model: four compiled bundles plus a
    /// vocabulary fetched separately, asked of FluidAudio rather than guessed
    /// at — "contains something compiled" would call it finished as soon as the
    /// first bundle landed.
    func isComplete(at folder: URL) -> Bool {
        AsrModels.modelsExist(at: folder, version: version, encoderPrecision: Self.encoderPrecision)
    }

    /// Fetch the model into `base`, reporting progress from 0 to 1.
    func download(to base: URL, report: @escaping @Sendable (Double) -> Void) async throws {
        // `AsrModels.download(to:)` writes to the *parent* of what it is given,
        // under the repository's own folder name, so the directory passed has
        // to already end in that name for what was asked for and what arrives
        // to be the same place.
        let target = base.appendingPathComponent(variant)
        // Four models and a vocabulary are fetched in turn, each sweeping its
        // own 0 to 1, so the raw fractions would drive the row's progress
        // backwards four times. The encoder is the great majority of the
        // download, which makes the highest fraction seen a close enough
        // approximation without a table of weights that would go stale.
        let furthest = HighWaterMark()
        _ = try await AsrModels.download(
            to: target,
            version: version,
            encoderPrecision: Self.encoderPrecision,
            progressHandler: { progress in
                report(furthest.advance(to: progress.fractionCompleted))
            }
        )
    }
}
