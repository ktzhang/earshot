import FluidAudio
import Foundation
import XCTest
@testable import Earshot

/// What a finished download leaves behind, in whichever layout the engine that
/// fetched it uses. Tests inject a downloader that calls this instead of
/// reaching the network.
enum FakeModelDownload {
    static func write(_ model: TranscriptionModel,
                      into base: URL,
                      includingVocabulary: Bool = true,
                      omitting omitted: Set<String> = []) {
        let folder: URL
        var parts: [String]

        switch model.engine {
        case .whisper:
            folder = base
                .appendingPathComponent("models/argmaxinc/whisperkit-coreml")
                .appendingPathComponent("openai_whisper-\(model.variant)")
            parts = ["AudioEncoder.mlmodelc", "TextDecoder.mlmodelc"]
        case .parakeet:
            folder = base.appendingPathComponent(model.variant)
            // Asked of the library rather than spelled out, so a rename upstream
            // fails the test that pins it rather than every test here.
            parts = Array(ModelNames.ASR.requiredModelsV3(precision: ParakeetVariant.encoderPrecision))
            if includingVocabulary {
                parts.append(ModelNames.ASR.vocabularyFile)
            }
        case .cohere:
            folder = base.appendingPathComponent(model.variant)
            parts = ModelNames.CohereTranscribe.requiredModels.sorted()
            if !includingVocabulary {
                parts.removeAll { $0 == ModelNames.CohereTranscribe.vocab }
            }
        }
        parts.removeAll { omitted.contains($0) }

        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for part in parts {
            let url = folder.appendingPathComponent(part)
            if model.engine != .whisper, part.hasSuffix(".mlmodelc") {
                writeCompiledBundle(at: url)
            } else {
                try? Data(repeating: 7, count: 4096).write(to: url)
            }
        }
    }

    /// The least FluidAudio — and `CompiledModelBundle` — counts as a complete
    /// compiled model: a directory holding `coremldata.bin` and a `model.mil`
    /// that ends with the brace closing its program. A file standing in for the
    /// bundle reads to it as a download that stopped part way.
    private static func writeCompiledBundle(at url: URL) {
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try? Data(repeating: 7, count: 4096).write(to: url.appendingPathComponent("coremldata.bin"))
        try? Data("program(1.0)\n{\n}\n".utf8).write(to: url.appendingPathComponent("model.mil"))
    }
}

extension EarshotTestCase {
    /// A service over the test's own temporary directory, with the network
    /// replaced by a downloader that writes what a finished download would.
    @MainActor
    func makeModelService(download: TranscriptionModelService.Downloader? = nil,
                          settings: AppSettings? = nil) -> TranscriptionModelService {
        TranscriptionModelService(
            rootDirectory: tempDirectory,
            settings: settings ?? AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn),
            download: download ?? { model, base, report in
                report(1)
                FakeModelDownload.write(model, into: base)
            }
        )
    }

    /// Wait for whatever the service is doing to a model to finish.
    @MainActor
    func settle(_ service: TranscriptionModelService, _ model: TranscriptionModel) async {
        await waitUntil("\(model.displayName) settles") { !service.isDownloading(model) }
    }
}

enum ModelTestError: Error, LocalizedError {
    case offline
    var errorDescription: String? { "The network connection was lost." }
}

/// A one-shot signal, for a download that has to be caught mid-flight.
actor DownloadStarted {
    private var fulfilled = false
    func fulfil() { fulfilled = true }
    func wait() async {
        while !fulfilled { await Task.yield() }
    }
}
