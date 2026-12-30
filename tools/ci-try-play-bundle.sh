#!/bin/sh
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Does in a pull request what play.yml does on main, with a key that is gone
# afterwards and without any secret (docs/GOOGLE_PLAY.md):
#
#   sh tools/ci-try-play-bundle.sh <unsigned.aab> <version> <version code>
#
# Needs a Java JDK and the Android build tools.

set -eu
umask 077
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT

SIGNING_KEY_ALIAS=throwaway
SIGNING_STORE_PASSWORD=$(openssl rand -hex 24)
SIGNING_KEY_PASSWORD=$SIGNING_STORE_PASSWORD
export SIGNING_KEY_ALIAS SIGNING_STORE_PASSWORD SIGNING_KEY_PASSWORD
keytool -genkeypair -keystore "$folder/key.p12" -storetype PKCS12 -alias "$SIGNING_KEY_ALIAS" \
    -storepass:env SIGNING_STORE_PASSWORD -keyalg RSA -keysize 4096 -validity 2 \
    -dname "CN=Throwaway" > /dev/null 2>&1
keytool -exportcert -keystore "$folder/key.p12" -alias "$SIGNING_KEY_ALIAS" \
    -storepass:env SIGNING_STORE_PASSWORD > "$folder/certificate" 2> /dev/null
sum=$(sha256sum < "$folder/certificate")
SIGNING_KEYSTORE_B64=$(base64 -w0 "$folder/key.p12")
export SIGNING_KEYSTORE_B64

here=$(dirname "$0")
sh "$here/ci-sign-play-bundle.sh" "$1" "$folder/signed.aab" "${sum%% *}"
python3 "$here/check_play_bundle.py" "$folder/signed.aab" "$2" "$3" "${sum%% *}"
