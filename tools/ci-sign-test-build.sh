#!/bin/sh
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Signs APKs with the test key (docs/TEST_BUILD.md, D-037):
#
#   sh tools/ci-sign-test-build.sh first.apk second.apk
#
# KEYSTORE_BASE64 and KEYSTORE_PASSWORD come from the repository's secrets. If
# both are missing, a new key is made that is gone afterwards: enough to try an
# update on the emulator, useless on a phone. Prints which of the two it was,
# "key=test" or "key=throwaway", and nothing else about the key. The
# fingerprint of the certificate goes into certificate.sha256 beside the first
# APK. The key is a file only while this runs, readable only for this user.

set -eu
umask 077

alias=jolokilo-test
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
trap 'exit 1' HUP INT TERM
store="$folder/key.p12"

: "${KEYSTORE_BASE64:=}" "${KEYSTORE_PASSWORD:=}"
if [ -n "$KEYSTORE_BASE64" ] && [ -n "$KEYSTORE_PASSWORD" ]; then
    key="test"
    if ! printf '%s' "$KEYSTORE_BASE64" | base64 -d > "$store" 2> /dev/null; then
        echo "JOLOKILO_TEST_KEYSTORE_BASE64 is not base64." >&2
        exit 1
    fi
elif [ -z "$KEYSTORE_BASE64$KEYSTORE_PASSWORD" ]; then
    key=throwaway
    KEYSTORE_PASSWORD=$(openssl rand -hex 24)
    export KEYSTORE_PASSWORD
    keytool -genkeypair -keystore "$store" -storetype PKCS12 -alias "$alias" \
        -storepass:env KEYSTORE_PASSWORD -keyalg RSA -keysize 3072 -validity 2 \
        -dname "CN=Throwaway" > /dev/null 2>&1
else
    echo "Only one of the two secrets is there. Both are needed:" >&2
    echo "JOLOKILO_TEST_KEYSTORE_BASE64 and JOLOKILO_TEST_KEYSTORE_PASSWORD." >&2
    exit 1
fi

if ! keytool -exportcert -keystore "$store" -storetype PKCS12 -alias "$alias" \
    -storepass:env KEYSTORE_PASSWORD > "$folder/certificate" 2> /dev/null; then
    echo "The key can't be opened: it has to be a PKCS12 file with the alias" >&2
    echo "$alias, and the password has to fit." >&2
    exit 1
fi
sum=$(sha256sum < "$folder/certificate")
echo "${sum%% *}" > "$(dirname "$1")/certificate.sha256"

apksigner=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -n 1)
for apk in "$@"; do
    # It replaces the signature of the build, which is this runner's debug key.
    if ! "$apksigner" sign --ks "$store" --ks-type PKCS12 --ks-key-alias "$alias" \
        --ks-pass env:KEYSTORE_PASSWORD --v4-signing-enabled false "$apk" > /dev/null 2>&1; then
        echo "$apk could not be signed. The key needs the same password as its file." >&2
        exit 1
    fi
done
echo "key=$key"
