import FluidAudio
import XCTest
@testable import Earshot

/// `Specs/TranscriptionModel.md` for the third engine: that the catalogue
/// agrees with FluidAudio, that the service handles Cohere's layout, and that a
/// download counts only once `CoherePipeline` could load it.
@MainActor
final class CohereModelTests: EarshotTestCase {
    private let model = ModelCatalog.cohereTranscribe2Nano

    func testTheCatalogueAgreesWithTheLibrary() {
        XCTAssertEqual(model.engine, .cohere)
        XCTAssertEqual(model.variant, Repo.cohereTranscribe2NanoCoreml.folderName)
        XCTAssertEqual(CohereVariant(model: model), .transcribe2Nano)
        XCTAssertEqual(CohereVariant(model: model)?.checkpoint, .transcribe2Nano)
    }

    /// Every language claimed has to be one the model's prompt can name and the
    /// picker can show.
    func testEveryCohereLanguageIsOneTheModelAndThePickerKnow() {
        let claimed = model.languageCodes ?? []
        XCTAssertEqual(claimed, Set(CohereAsrConfig.Language.allCases.map(\.rawValue)))
        for code in claimed.sorted() {
            XCTAssertTrue(RecognitionLanguage.all.contains { $0.code == code }, "\(code) is not in the picker")
        }
    }

    func testCohereCannotTranslate() {
        XCTAssertFalse(TranscriptionEngineKind.cohere.canTranslate)
    }

    func testTheRowSaysWhatTheModelDoes() {
        XCTAssertEqual(model.displayName, "Cohere Transcribe 2 Nano")
        XCTAssertTrue(model.summary.contains("14 languages"), model.summary)
        XCTAssertTrue(model.summary.contains("drops filler words"), model.summary)
    }

    /// Where `ModelHub.download` puts it: beneath the engine's directory, under
    /// the repository's folder and its `q8` subfolder.
    func testTheModelLivesWhereModelHubPutsIt() {
        let service = makeModelService()
        XCTAssertEqual(service.folder(for: model).path,
                       tempDirectory.appendingPathComponent("cohere/cohere-transcribe-2.0-nano/q8").path)
    }

    func testDownloadsActivatesAndIsRemovedWithItsRepositoryFolder() async {
        let service = makeModelService()

        service.startDownload(model)
        await settle(service, model)
        XCTAssertTrue(service.isDownloaded(model))
        XCTAssertTrue(service.activate(model))
        XCTAssertEqual(service.activeModel, model)
        XCTAssertFalse(service.remove(model), "the active model cannot be removed")

        service.startDownload(ModelCatalog.whisperBase)
        await settle(service, ModelCatalog.whisperBase)
        service.activate(ModelCatalog.whisperBase)

        XCTAssertTrue(service.remove(model))
        XCTAssertFalse(service.isDownloaded(model))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: tempDirectory.appendingPathComponent("cohere/cohere-transcribe-2.0-nano").path),
            "the repository folder was left behind")
    }

    /// Three files, and without any one of them the model cannot load — so it
    /// must never be offered for activation, where it would load at every
    /// launch.
    func testAModelMissingAnyRequiredFileIsNotDownloaded() async {
        for missing in ModelNames.CohereTranscribe.requiredModels.sorted() {
            let service = makeModelService(download: { model, base, _ in
                FakeModelDownload.write(model, into: base, omitting: [missing])
            })

            service.startDownload(model)
            await settle(service, model)

            XCTAssertFalse(service.isDownloaded(model), "counted as downloaded without \(missing)")
            XCTAssertNotNil(service.failures[model.id], "no retry offered without \(missing)")
            XCTAssertFalse(FileManager.default.fileExists(atPath: service.folder(for: model).path),
                           "the download without \(missing) was not discarded")
        }
    }

    /// `ModelHub.download` reports the download as the first half of a load.
    func testTheDownloadFillsTheWholeRow() {
        XCTAssertEqual(CohereVariant.downloadFraction(0), 0)
        XCTAssertEqual(CohereVariant.downloadFraction(0.25), 0.5)
        XCTAssertEqual(CohereVariant.downloadFraction(0.5), 1)
        XCTAssertEqual(CohereVariant.downloadFraction(1), 1)
    }
}
