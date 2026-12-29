#!/bin/sh
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Installs the pinned Flutter on a GitHub Actions runner, from Flutter's own
# repository. The tag must still point to the commit it had when it was chosen.
# A new version also changes pubspec.yaml, README.md and the reviewed engine
# entries in tools/check_licences.py.

set -eu

VERSION=3.50.4
COMMIT=fd84ba6db81a704a5cc59ea539c3ecc244c930b3

folder="$RUNNER_TEMP/flutter"
git -c advice.detachedHead=false clone -q --depth 1 -b "$VERSION" \
    https://github.com/flutter/flutter.git "$folder"
found=$(git -C "$folder" rev-parse HEAD)
if [ "$found" != "$COMMIT" ]; then
    echo "Flutter $VERSION is commit $found, expected $COMMIT."
    exit 1
fi
echo "$folder/bin" >> "$GITHUB_PATH"
"$folder/bin/flutter" --disable-analytics
"$folder/bin/dart" --disable-analytics
"$folder/bin/flutter" --version
