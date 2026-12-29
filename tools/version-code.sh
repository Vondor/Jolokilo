#!/bin/sh
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Turns a build version (tools/build-version.sh) into Android's version code:
#
#   sh tools/version-code.sh 0.261229.4   -> 261229004
#
# Android installs an update only if its code is not lower than the one on the
# phone. Date and counter rise with every merge, so this does, too; three places
# for the counter leave room for 1000 merges a day. The highest code Android
# takes is 2100000000. MAJOR is left out: the date rises by itself.

set -eu

version=$1
if ! echo "$version" | grep -qE '^[0-9]+\.[0-9]{6}\.[0-9]{1,3}$'; then
    echo "Not a build version: '$version'" >&2
    exit 1
fi
rest=${version#*.}
printf '%s%03d\n' "${rest%.*}" "${rest#*.}"
