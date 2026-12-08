# ONNX Runtime

The runtime the wake word models run on, and the Objective-C bindings
`Engine/WakeWord` calls it through.

Overhear, which Earshot started from, got both from
[microsoft/onnxruntime-swift-package-manager](https://github.com/microsoft/onnxruntime-swift-package-manager),
which was taken down in November 2026 — and with it went the pod archive that
package downloaded from `download.onnxruntime.ai`, whose certificate no longer
covers the domain. Both halves now come straight from
[microsoft/onnxruntime](https://github.com/microsoft/onnxruntime), which is where
that package was mirrored from in the first place:

- **`objectivec/`** is `objectivec/` at tag `v1.24.2`
  (`058787ceead760166e3c50a0a4cba8a833a6f53f`), unmodified, without the training
  API, the tests and the docs. Its blobs are identical to the ones the Swift
  package shipped at `b7fb7f7`, the revision Overhear pinned.
- **`onnxruntime.xcframework`** is not committed. `scripts/fetch-onnxruntime.sh`
  builds it from the `onnxruntime-osx-arm64-1.24.2.tgz` asset of the same
  release, checked against a pinned SHA-256 that matches the digest GitHub
  publishes for it. The script also leaves the release's `LICENSE` and
  `ThirdPartyNotices.txt` here, as `LICENSE.runtime.txt` and
  `NOTICE.runtime.txt`, so the acknowledgements plugin ships them with the app.

The runtime is a dynamic framework, unlike every other dependency, which
SwiftPM links into the one binary. `scripts/build.sh` copies it into
`Contents/Frameworks`, where the rpath `Package.swift` gives the binary looks.

## Moving to another release

1. Set `VERSION` and `SHA256` in `scripts/fetch-onnxruntime.sh` to the new
   release's `onnxruntime-osx-arm64` asset.
2. Replace `objectivec/` with that tag's, leaving out what is left out here.
3. Run the script and build.
