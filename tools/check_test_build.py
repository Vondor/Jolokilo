#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Checks that a signed test build can update the one before it.

    python3 tools/check_test_build.py new.apk before.apk certificate.sha256

Both have the same app id and are signed with the expected certificate only,
never with a debug key, and the version code of the new one is higher. Needs
aapt2 and apksigner from the Android build tools. What the APK asks Android for
is checked by check_apk.py. Never prints anything about the certificate.
"""

import re
import subprocess
import sys
from pathlib import Path

from check_apk import find_aapt2


def signature_problems(certificates, expected):
    """Problems in the output of `apksigner verify --print-certs`."""
    found = set(re.findall(r"certificate SHA-256 digest: ([0-9a-f]{64})", certificates))
    if re.search(r"certificate DN:.*CN=Android Debug", certificates):
        yield "is signed with a debug key"
    if found != {expected}:
        yield "is not signed with the expected key, or not only with it"


def package(badging):
    """(id, version code, version name) from `aapt2 dump badging`."""
    found = re.search(
        r"^package: name='([^']+)' versionCode='(\d+)' versionName='([^']*)'", badging, re.M
    )
    if not found:
        sys.exit("The id and the version of the APK cannot be read.")
    return found[1], int(found[2]), found[3]


def update_problems(new, before):
    """Reasons why Android would not take `new` as an update of `before`."""
    if new[0] != before[0]:
        yield f"the app id is {new[0]}, before it was {before[0]}"
    if new[1] <= before[1]:
        yield f"the version code {new[1]} is not higher than {before[1]}"
    if not new[2].endswith("-test"):
        yield f"the version {new[2]} does not say that this is a test build"


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    apks = sys.argv[1:3]
    expected = Path(sys.argv[3]).read_text().strip()
    if not re.fullmatch(r"[0-9a-f]{64}", expected):
        sys.exit("There is no fingerprint to compare with.")
    aapt2 = find_aapt2()

    def run(*command):
        return subprocess.run(command, check=True, capture_output=True, text=True).stdout

    problems = []
    for apk in apks:
        certificates = run(aapt2.with_name("apksigner"), "verify", "--print-certs", apk)
        problems += [f"{apk} {it}" for it in signature_problems(certificates, expected)]
    new, before = (package(run(aapt2, "dump", "badging", apk)) for apk in apks)
    print(f"new: {new}\nbefore: {before}")
    problems += update_problems(new, before)
    for problem in problems:
        print(f"PROBLEM  {problem}")
    if not problems:
        print("Signed with the right key, and an update of the build before.")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
