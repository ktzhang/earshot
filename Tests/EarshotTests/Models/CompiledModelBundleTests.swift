import XCTest
@testable import Earshot

/// What counts as a whole compiled bundle: the line between a Cohere model
/// that loads and one that would crash Core ML at launch.
final class CompiledModelBundleTests: EarshotTestCase {
    private var bundle: URL { tempDirectory.appendingPathComponent("cohere_encoder.mlmodelc") }

    /// How a compiled ML Program names its weights.
    private let program = """
        program(1.0)
        {
            func main() {
                tensor<fp16, [4]> w = const()[val = tensor<fp16, [4]>(BLOBFILE(path = string("@model_path/weights/weight.bin"), offset = uint64(64)))];
            }
        }
        """

    private func writeBundle(program: String? = nil,
                             weight: Data? = Data(repeating: 7, count: 4096),
                             coreMLData: Bool = true) throws {
        try FileManager.default.createDirectory(at: bundle.appendingPathComponent("weights"),
                                                withIntermediateDirectories: true)
        if coreMLData {
            try Data(repeating: 7, count: 4096).write(to: bundle.appendingPathComponent("coremldata.bin"))
        }
        try Data((program ?? self.program).utf8).write(to: bundle.appendingPathComponent("model.mil"))
        if let weight {
            try weight.write(to: bundle.appendingPathComponent("weights/weight.bin"))
        }
    }

    func testAWholeBundleIsLoadable() throws {
        try writeBundle()
        XCTAssertTrue(CompiledModelBundle.isLoadable(at: bundle))
    }

    func testNothingThereIsNotLoadable() {
        XCTAssertFalse(CompiledModelBundle.isLoadable(at: bundle))
    }

    func testABundleWithoutItsCoreMLDataIsNotLoadable() throws {
        try writeBundle(coreMLData: false)
        XCTAssertFalse(CompiledModelBundle.isLoadable(at: bundle))
    }

    /// A program cut short in a download stops before its closing brace.
    func testATruncatedProgramIsNotLoadable() throws {
        try writeBundle(program: "program(1.0)\n{\n    func main() {\n        tensor<fp16, [4]> w = const()[val = tens")
        XCTAssertFalse(CompiledModelBundle.isLoadable(at: bundle))
    }

    func testAMissingWeightFileIsNotLoadable() throws {
        try writeBundle(weight: nil)
        XCTAssertFalse(CompiledModelBundle.isLoadable(at: bundle))
    }

    func testAnEmptyWeightFileIsNotLoadable() throws {
        try writeBundle(weight: Data())
        XCTAssertFalse(CompiledModelBundle.isLoadable(at: bundle))
    }

    /// `ModelHub` keeps a file it is still fetching as `<name>.partial`.
    func testABundleStillBeingDownloadedIsNotLoadable() throws {
        try writeBundle()
        try Data(repeating: 7, count: 16).write(to: bundle.appendingPathComponent("weights/weight.bin.partial"))
        XCTAssertFalse(CompiledModelBundle.isLoadable(at: bundle))
    }
}
