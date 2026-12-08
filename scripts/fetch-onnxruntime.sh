#!/bin/bash
#
# Builds the xcframework Vendor/onnxruntime links against, from Microsoft's
# own macOS arm64 release of ONNX Runtime. See Vendor/onnxruntime/README.md for
# why the runtime is fetched here rather than resolved by SwiftPM.
#
# Does nothing when the framework for this version is already in place, so it
# is safe to run before every build. scripts/build.sh runs it; a plain
# `swift build` needs it run once first.
set -euo pipefail

VERSION="1.24.2"
SHA256="0af4fa503e8ea285245b47ee42d0a7461b8156a81270857da0c1d4ecf858abde"
URL="https://github.com/microsoft/onnxruntime/releases/download/v$VERSION/onnxruntime-osx-arm64-$VERSION.tgz"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENDOR_DIR="$(dirname "$SCRIPT_DIR")/Vendor/onnxruntime"
XCFRAMEWORK="$VENDOR_DIR/onnxruntime.xcframework"
STAMP="$VENDOR_DIR/.fetched-version"

if [ -d "$XCFRAMEWORK" ] && [ "$(cat "$STAMP" 2>/dev/null)" = "$VERSION" ]; then
    exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "Fetching ONNX Runtime $VERSION..."
curl -fsSL "$URL" -o "$WORK/onnxruntime.tgz"
echo "$SHA256  $WORK/onnxruntime.tgz" | shasum -a 256 -c - > /dev/null
tar -xzf "$WORK/onnxruntime.tgz" -C "$WORK"
RELEASE="$WORK/onnxruntime-osx-arm64-$VERSION"

# A framework rather than the bare dylib the release ships: SwiftPM puts a
# framework's headers on the search path as <onnxruntime/...>, which is where
# the bindings look for them, and codesign accepts a framework nested in an app
# only in the versioned layout.
FRAMEWORK="$WORK/onnxruntime.xcframework/macos-arm64/onnxruntime.framework"
mkdir -p "$FRAMEWORK/Versions/A/Headers" "$FRAMEWORK/Versions/A/Resources"
cp "$RELEASE/lib/libonnxruntime.$VERSION.dylib" "$FRAMEWORK/Versions/A/onnxruntime"
cp -R "$RELEASE/include/." "$FRAMEWORK/Versions/A/Headers/"
ln -s A "$FRAMEWORK/Versions/Current"
ln -s Versions/Current/onnxruntime "$FRAMEWORK/onnxruntime"
ln -s Versions/Current/Headers "$FRAMEWORK/Headers"
ln -s Versions/Current/Resources "$FRAMEWORK/Resources"

# The dylib names itself @rpath/libonnxruntime.$VERSION.dylib, and whatever
# links against it records that name and then looks for a file called that.
# Renaming it to where it now lives breaks the ad hoc signature it shipped
# with; the framework is signed afresh below, and scripts/build.sh signs it
# again with the app's identity.
install_name_tool -id "@rpath/onnxruntime.framework/Versions/A/onnxruntime" \
    "$FRAMEWORK/Versions/A/onnxruntime" 2> /dev/null

cat > "$FRAMEWORK/Versions/A/Resources/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>onnxruntime</string>
    <key>CFBundleIdentifier</key>
    <string>com.microsoft.onnxruntime</string>
    <key>CFBundleName</key>
    <string>onnxruntime</string>
    <key>CFBundlePackageType</key>
    <string>FMWK</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
</dict>
</plist>
PLIST
codesign --force --sign - "$FRAMEWORK"

cat > "$WORK/onnxruntime.xcframework/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>AvailableLibraries</key>
    <array>
        <dict>
            <key>LibraryIdentifier</key>
            <string>macos-arm64</string>
            <key>LibraryPath</key>
            <string>onnxruntime.framework</string>
            <key>SupportedArchitectures</key>
            <array>
                <string>arm64</string>
            </array>
            <key>SupportedPlatform</key>
            <string>macos</string>
        </dict>
    </array>
    <key>CFBundlePackageType</key>
    <string>XFWK</string>
    <key>XCFrameworkFormatVersion</key>
    <string>1.0</string>
</dict>
</plist>
PLIST

# The runtime carries third-party code of its own, so its notices travel with
# it. Beside the package rather than inside the framework, because that is
# where the GenerateAcknowledgements plugin looks for license files.
cp "$RELEASE/LICENSE" "$VENDOR_DIR/LICENSE.runtime.txt"
cp "$RELEASE/ThirdPartyNotices.txt" "$VENDOR_DIR/NOTICE.runtime.txt"

rm -rf "$XCFRAMEWORK"
mv "$WORK/onnxruntime.xcframework" "$XCFRAMEWORK"
echo "$VERSION" > "$STAMP"
echo "ONNX Runtime $VERSION is in Vendor/onnxruntime."
