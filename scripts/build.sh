#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
APP_DIR="$PROJECT_DIR/dist/Earshot.app"
ENTITLEMENTS="$PROJECT_DIR/Resources/Earshot.entitlements"

# The certificate is the caller's, never this repository's. Given none, the
# first Developer ID in the keychain is used, so a build on the machine that
# ships the app needs no arguments — and failing that, the local identity
# scripts/create-signing-identity.sh makes.
IDENTITY="${SIGNING_IDENTITY:-}"
LOCAL_IDENTITY="Earshot Local Signing"
LOCAL_KEYCHAIN="earshot-signing.keychain-db"
LOCAL_KEYCHAIN_PASSWORD="$HOME/Library/Application Support/Earshot/signing/keychain-password"

usage() {
    cat <<'USAGE'
Usage: ./scripts/build.sh [options]

Builds the release binary and wraps it in dist/Earshot.app.

Signing identity (optional):
  --identity NAME           e.g. "Developer ID Application: Jane Doe (AB12CD34EF)"
  SIGNING_IDENTITY=NAME     same, as an environment variable

Given neither, the first Developer ID Application certificate in the keychain
is used, then the "Earshot Local Signing" identity that
scripts/create-signing-identity.sh makes; with neither the bundle is left
unsigned.
USAGE
}

while [ $# -gt 0 ]; do
    case "$1" in
        --identity) IDENTITY="$2"; shift 2 ;;
        -h|--help)  usage; exit 0 ;;
        *)          echo "Error: unknown option $1" >&2; echo >&2; usage >&2; exit 1 ;;
    esac
done

if [ -z "$IDENTITY" ]; then
    IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
        | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p' | head -1)"
fi
# Not -v: a self-signed certificate is not trusted, which is all -v filters on,
# and codesign signs with it regardless.
if [ -z "$IDENTITY" ] && [ -s "$LOCAL_KEYCHAIN_PASSWORD" ] \
    && security find-identity -p codesigning "$LOCAL_KEYCHAIN" 2>/dev/null | grep -q "\"$LOCAL_IDENTITY\""; then
    security unlock-keychain -p "$(cat "$LOCAL_KEYCHAIN_PASSWORD")" "$LOCAL_KEYCHAIN"
    IDENTITY="$LOCAL_IDENTITY"
fi

cd "$PROJECT_DIR"

echo "=== Building Earshot ==="

# Clean previous build
rm -rf "$PROJECT_DIR/dist"

# The runtime the wake word models run on, which SwiftPM cannot fetch itself.
# See Vendor/onnxruntime/README.md.
"$SCRIPT_DIR/fetch-onnxruntime.sh"

# Build release binary
echo "Compiling..."
swift build -c release 2>&1

# Create app bundle
echo "Creating app bundle..."
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp .build/release/Earshot "$APP_DIR/Contents/MacOS/Earshot"
cp Resources/Info.plist "$APP_DIR/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP_DIR/Contents/Resources/AppIcon.icns"

# Resource bundles the dependencies expect beside the binary. SwiftPM leaves
# them in .build/release; `Bundle.module` looks for them next to the executable
# or in Contents/Resources, and a package that reaches for one it cannot find
# traps — in the packaged app only, never in `swift run` or the tests.
for bundle in .build/release/*.bundle; do
    [ -e "$bundle" ] || continue
    cp -R "$bundle" "$APP_DIR/Contents/Resources/"
done

# ONNX Runtime is the one dependency that is a framework rather than part of
# the binary, which looks for it here (the rpath in Package.swift). ditto keeps
# the symlinks a versioned framework is made of.
mkdir -p "$APP_DIR/Contents/Frameworks"
ditto Vendor/onnxruntime/onnxruntime.xcframework/macos-arm64/onnxruntime.framework \
    "$APP_DIR/Contents/Frameworks/onnxruntime.framework"

# Signing is what makes the accessibility grant survive a rebuild. TCC
# remembers the permission against the app's signing identity, and the ad-hoc
# signature the linker leaves has none — only the hash of the binary, which
# every build changes. The grant then belongs to the build that asked for it,
# the switch in System Settings stays on for a bundle that no longer exists,
# and the new build is told it has no permission. A certificate — a Developer
# ID or the local one — keeps the identity the same from one build to the
# next, so the grant keeps applying.
#
# The hardened runtime, which needs the entitlements beside it, is here so a
# Developer ID build behaves the way the notarized one will. Only there: its
# library validation loads nothing signed without a Team ID, which a
# self-signed certificate does not have, so under it a local build could not
# load ONNX Runtime. No --timestamp: that is notarization's business, and it
# would make this build need the network.
if [ -n "$IDENTITY" ]; then
    echo "Signing..."
    echo "Identity: $IDENTITY"
    RUNTIME_OPTIONS=""
    case "$IDENTITY" in
        "Developer ID Application:"*) RUNTIME_OPTIONS="--options runtime" ;;
    esac
    # The framework first, with the same identity: nested code is signed
    # before the bundle that seals it.
    # shellcheck disable=SC2086 # RUNTIME_OPTIONS is two words or none
    codesign --force $RUNTIME_OPTIONS \
        --sign "$IDENTITY" \
        "$APP_DIR/Contents/Frameworks/onnxruntime.framework"
    # shellcheck disable=SC2086
    codesign --force $RUNTIME_OPTIONS \
        --entitlements "$ENTITLEMENTS" \
        --sign "$IDENTITY" \
        "$APP_DIR"
    codesign --verify --strict "$APP_DIR"
else
    echo ""
    echo "Warning: no signing identity found — leaving the bundle unsigned."
    echo "macOS will forget the accessibility permission every time you rebuild,"
    echo "and granting it again means first deleting the stale Earshot row from"
    echo "System Settings > Privacy & Security > Accessibility. Run"
    echo "scripts/create-signing-identity.sh once, or pass --identity."
    echo ""
fi

# Create zip (from inside dist/ so paths aren't prefixed with dist/)
echo "Packaging..."
(cd "$PROJECT_DIR/dist" && zip -r Earshot.zip Earshot.app -x "*.DS_Store" > /dev/null)

echo ""
echo "=== Build complete ==="
echo ""
ls -lh dist/Earshot.zip
echo ""
echo "Distribution contents:"
ls -lh dist/
echo ""
echo "To install on a new Mac:"
echo "  1. Unzip Earshot.zip"
echo "  2. Run: xattr -cr Earshot.app"
echo "  3. Open Earshot.app — it downloads its models on first launch"
