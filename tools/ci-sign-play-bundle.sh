#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa <dev@serpentsoftware.de>
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Signs the bundle for Google Play with one key and with no other
# (docs/GOOGLE_PLAY.md, D-057):
#
#   sh tools/ci-sign-play-bundle.sh <unsigned.aab> <signed.aab> <SHA-256 of the certificate>
#
# SIGNING_KEYSTORE_B64 (a PKCS12 file), SIGNING_STORE_PASSWORD,
# SIGNING_KEY_PASSWORD and SIGNING_KEY_ALIAS come from the environment. The key
# is a file only while this runs, readable only for this user. Prints nothing
# about the key. Needs a Java JDK.
#
# Adapted from android/tools/sign-release.sh in the same author's
# https://github.com/Vondor/Simple-RSS-Atom-Plasma-Feed (GPL-3.0-or-later).

set -eu
umask 077

fail() {
    echo "Nothing was signed: $1" >&2
    exit 1
}

[ $# -eq 3 ] || fail "it needs two files and a fingerprint."
echo "$3" | grep -Eqx '[0-9a-f]{64}' || fail "the expected fingerprint is not one."
for name in SIGNING_KEYSTORE_B64 SIGNING_STORE_PASSWORD SIGNING_KEY_PASSWORD SIGNING_KEY_ALIAS; do
    printenv "$name" | grep -q . || fail "$name is empty (docs/GOOGLE_PLAY.md)."
done
# A second signature would stay beside ours, and Google would refuse both.
if unzip -Z1 "$1" | grep -Eiq '^META-INF/[^/]+\.(SF|RSA|DSA|EC)$'; then
    fail "the bundle has a signature already."
fi

folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
trap 'exit 1' HUP INT TERM
store="$folder/key.p12"
printf '%s' "$SIGNING_KEYSTORE_B64" | base64 -d > "$store" 2> /dev/null ||
    fail "SIGNING_KEYSTORE_B64 is not base64."
unset SIGNING_KEYSTORE_B64

keytool -exportcert -keystore "$store" -storetype PKCS12 -alias "$SIGNING_KEY_ALIAS" \
    -storepass:env SIGNING_STORE_PASSWORD > "$folder/certificate" 2> /dev/null ||
    fail "the key can't be opened. It has to be a PKCS12 file, and password and alias have to fit."
sum=$(sha256sum < "$folder/certificate")
[ "${sum%% *}" = "$3" ] || fail "this is not the upload key of this app."

# The algorithms the Android build tools use for a bundle.
if ! jarsigner -keystore "$store" -storetype PKCS12 -storepass:env SIGNING_STORE_PASSWORD \
    -keypass:env SIGNING_KEY_PASSWORD -sigalg SHA256withRSA -digestalg SHA-256 \
    -signedjar "$2" "$1" "$SIGNING_KEY_ALIAS" > /dev/null 2>&1; then
    rm -f "$2"
    fail "jarsigner refused. SIGNING_KEY_PASSWORD may be wrong, or the bundle damaged."
fi
echo "Signed with the expected key."
