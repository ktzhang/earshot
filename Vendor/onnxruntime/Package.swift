// swift-tools-version: 5.9

import PackageDescription

// ONNX Runtime's Objective-C bindings over Microsoft's own macOS build of the
// runtime. README.md says where each half comes from and how to move both to
// another release.
let package = Package(
    name: "onnxruntime",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "onnxruntime", type: .static, targets: ["OnnxRuntimeBindings"]),
    ],
    targets: [
        .target(
            name: "OnnxRuntimeBindings",
            dependencies: ["onnxruntime"],
            path: "objectivec",
            cxxSettings: [
                // Includes the runtime's headers as <onnxruntime/...>, which is
                // where the framework below puts them.
                .define("SPM_BUILD"),
            ]
        ),
        // Built by scripts/fetch-onnxruntime.sh rather than committed: 34MB of
        // Microsoft's binary, pinned there by version and checksum.
        .binaryTarget(name: "onnxruntime", path: "onnxruntime.xcframework"),
    ],
    cxxLanguageStandard: .cxx17
)
