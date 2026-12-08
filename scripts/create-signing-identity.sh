#!/bin/bash
#
# Creates the self-signed identity scripts/build.sh signs local builds with.
#
# macOS keeps the Microphone and Accessibility grants against an app's signing
# identity. An ad hoc signature is a hash of the binary, which every build
# changes, so every build would have to be granted again; a certificate that
# stays the same keeps the grant. Self-signed is enough for that, because the
# grant is only ever checked against the certificate it was given to, and it
# needs no Apple developer account.
#
# It lives in a keychain of its own rather than the login keychain, so signing
# never stops to ask for a password: the keychain's password is generated here
# and kept beside it, readable only by you, and build.sh unlocks it with that.
# To remove everything this creates:
#
#   security delete-keychain earshot-signing.keychain-db
#   rm -r ~/Library/Application\ Support/Earshot/signing
#
# Does nothing when the identity already exists.
set -euo pipefail

NAME="Earshot Local Signing"
KEYCHAIN="earshot-signing.keychain-db"
SECRETS_DIR="$HOME/Library/Application Support/Earshot/signing"
PASSWORD_FILE="$SECRETS_DIR/keychain-password"

if security find-identity -p codesigning "$KEYCHAIN" 2> /dev/null | grep -q "\"$NAME\""; then
    echo "\"$NAME\" already exists."
    exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# /usr/bin/openssl rather than whatever is first on PATH: the system's writes
# a PKCS#12 that `security import` reads, which OpenSSL 3's defaults are not.
cat > "$WORK/openssl.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = codesign
prompt = no

[dn]
CN = $NAME

[codesign]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
subjectKeyIdentifier = hash
CNF
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$WORK/openssl.cnf" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2> /dev/null
P12_PASSWORD="$(/usr/bin/openssl rand -hex 16)"
/usr/bin/openssl pkcs12 -export -name "$NAME" \
    -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -passout "pass:$P12_PASSWORD" -out "$WORK/identity.p12"

mkdir -p "$SECRETS_DIR"
chmod 700 "$SECRETS_DIR"
if [ ! -s "$PASSWORD_FILE" ]; then
    (umask 077 && /usr/bin/openssl rand -hex 24 > "$PASSWORD_FILE")
fi
PASSWORD="$(cat "$PASSWORD_FILE")"

if ! security show-keychain-info "$KEYCHAIN" > /dev/null 2>&1; then
    security create-keychain -p "$PASSWORD" "$KEYCHAIN"
fi
# No arguments: no lock after a timeout, none on sleep.
security set-keychain-settings "$KEYCHAIN"
security unlock-keychain -p "$PASSWORD" "$KEYCHAIN"
security import "$WORK/identity.p12" -k "$KEYCHAIN" -P "$P12_PASSWORD" -T /usr/bin/codesign > /dev/null
# Without this, codesign's first use of the key puts up a dialog.
security set-key-partition-list -S apple-tool:,apple: -s -k "$PASSWORD" "$KEYCHAIN" > /dev/null

# codesign looks for identities in the user's keychain search list.
SEARCH_LIST=()
while IFS= read -r keychain; do
    keychain="${keychain#"${keychain%%[![:space:]]*}"}"
    keychain="${keychain#\"}"
    keychain="${keychain%\"}"
    SEARCH_LIST+=("$keychain")
done < <(security list-keychains -d user)
if ! printf '%s\n' "${SEARCH_LIST[@]}" | grep -q "/$KEYCHAIN\$"; then
    security list-keychains -d user -s "${SEARCH_LIST[@]}" "$KEYCHAIN"
fi

echo "Created \"$NAME\". scripts/build.sh signs with it whenever there is no Developer ID."
