import Foundation

/// Whether a compiled Core ML bundle holds everything it needs to load.
///
/// FluidAudio checks this for the models it loads itself
/// (`ModelCache.validateCompiledModelLayout`) but keeps the check internal, and
/// `CoherePipeline.loadModels` goes straight to `MLModel.load`. It matters more
/// than a missing-file check suggests: on the Neural Engine path a bundle
/// without its program or weights crashes in `MLModel(contentsOf:)` rather than
/// throwing, and the active model is loaded at every launch.
enum CompiledModelBundle {
    static func isLoadable(at bundle: URL) -> Bool {
        let programURL = bundle.appendingPathComponent("model.mil")
        guard isNonEmptyFile(bundle.appendingPathComponent("coremldata.bin")),
              let program = FileManager.default.contents(atPath: programURL.path),
              endsWithClosingBrace(program),
              !containsPartialDownload(bundle) else {
            return false
        }
        return weightPaths(in: program).allSatisfy {
            isNonEmptyFile(bundle.appendingPathComponent($0))
        }
    }

    /// A program ends with the brace that closes it, so one cut short in a
    /// download does not.
    private static func endsWithClosingBrace(_ program: Data) -> Bool {
        let whitespace: Set<UInt8> = [0x09, 0x0A, 0x0D, 0x20]
        guard let last = program.lastIndex(where: { !whitespace.contains($0) }) else { return false }
        return program[last] == UInt8(ascii: "}")
    }

    /// The bundle-relative files a program loads through `@model_path/`, such
    /// as `weights/weight.bin`.
    private static func weightPaths(in program: Data) -> Set<String> {
        let marker = Data("@model_path/".utf8)
        let quote = UInt8(ascii: "\"")
        var paths: Set<String> = []
        var searchStart = program.startIndex
        while let match = program.range(of: marker, in: searchStart..<program.endIndex),
              let end = program[match.upperBound...].firstIndex(of: quote) {
            if let path = String(data: program[match.upperBound..<end], encoding: .utf8), !path.isEmpty {
                paths.insert(path)
            }
            searchStart = end
        }
        return paths
    }

    /// `ModelHub` stages a file as `<name>.partial` until all of it has arrived.
    private static func containsPartialDownload(_ bundle: URL) -> Bool {
        guard let items = FileManager.default.enumerator(at: bundle, includingPropertiesForKeys: nil) else {
            return false
        }
        return items.contains { ($0 as? URL)?.pathExtension == "partial" }
    }

    private static func isNonEmptyFile(_ url: URL) -> Bool {
        let size = try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.fileSizeKey]).fileSize
        return (size ?? 0) > 0
    }
}
