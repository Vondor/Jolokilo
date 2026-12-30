#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Checks the signed bundle for Google Play before anybody gets it.

    python3 tools/check_play_bundle.py <signed.aab> <version> <version code> <SHA-256>

The last one is the fingerprint of the only certificate that may have signed
it. Checked are also the id, the name and the version, everything check_apk.py
checks in an APK, and that the licences are in it. Needs aapt2 from the Android
build tools and a Java JDK. Never prints anything about the certificate.
"""

import re
import subprocess
import sys
import tempfile
import zipfile
import zlib
from pathlib import Path

from check_apk import apk_problems, dump, find_aapt2
from check_test_build import package

# Google Play and every phone know the app by this id. It can never change.
APP_ID = "de.serpentsoftware.jolokilo"
NAME = "Jolokilo"

# Shown under "Licences" in the app: those of all packages, and of the font.
NOTICES = "assets/flutter_assets/NOTICES.Z"
FONT_LICENCE = "assets/flutter_assets/assets/fonts/LICENSE.txt"
# Google Play makes error reports readable with these; the build adds them.
FOR_ERROR_REPORTS = ("com.android.tools.build.debugsymbols/", "com.android.tools.build.obfuscation/")


def as_apk(bundle, folder, aapt2):
    """The bundle's one module as an APK, which aapt2 can look into."""
    raw, apk = Path(folder, "raw.apk"), Path(folder, "bundle.apk")
    with zipfile.ZipFile(bundle) as source, zipfile.ZipFile(raw, "w") as target:
        for name in source.namelist():
            place = re.sub(r"^base/(manifest/|root/|dex/|(?=res/|resources\.pb$|assets/|lib/))", "", name)
            if place != name and not name.endswith("/"):
                target.writestr(place, source.read(name))
    command = [aapt2, "convert", "--output-format", "binary", "-o", apk, raw]
    subprocess.run(command, check=True, capture_output=True)
    return apk


def signature_problems(names, verified, printed, expected):
    """From the names in the file, `jarsigner -verify` and `keytool -printcert`."""
    blocks = [it for it in names if re.fullmatch(r"META-INF/[^/]+\.(RSA|DSA|EC)", it, re.I)]
    if len(blocks) != 1:
        yield f"has {len(blocks)} signatures instead of one"
    if not re.search(r"^jar verified", verified, re.M) or "unsigned entries" in verified:
        yield "is not signed, or not completely"
    if "CN=Android Debug" in printed:
        yield "is signed with a debug key"
    found = {
        it.replace(":", "").lower() for it in re.findall(r"SHA-?256: ((?:[0-9A-F]{2}:){31}[0-9A-F]{2})", printed)
    }
    if found != {expected}:
        yield "is not signed with the expected key, or not only with it"


def module_problems(names):
    """A second module would escape the checks of the first."""
    others = {it.split("/")[0] for it in names} - {
        "base", "BUNDLE-METADATA", "BundleConfig.pb", "META-INF",
    }
    if others:
        yield f"has parts nobody looks into: {', '.join(sorted(others))}"


def identity_problems(badging, version, code):
    found = package(badging)
    if found[0] != APP_ID:
        yield f"the app id is {found[0]}, not {APP_ID}"
    if found[1:] != (code, version):
        yield f"the version is {found[2]} ({found[1]}), not {version} ({code})"
    names = set(re.findall(r"^application-label[^:]*:'(.*)'$", badging, re.M))
    if names != {NAME}:
        yield f"the name of the app is {sorted(names)}, not {NAME}"


def licence_problems(apk):
    names = apk.namelist()
    for name in (NOTICES, FONT_LICENCE):
        if name not in names:
            yield f"{name} with licences is missing"
    if NOTICES in names:
        text = zlib.decompress(apk.read(NOTICES), wbits=47).decode()
        for part in ("flutter", "sqflite"):
            if not re.search(rf"^{part}$", text, re.M):
                yield f"the licence of {part} is missing"


def main():
    if len(sys.argv) != 5 or not re.fullmatch(r"\d+", sys.argv[3]):
        sys.exit(__doc__)
    bundle, version, code, expected = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
    if not re.fullmatch(r"[0-9a-f]{64}", expected):
        sys.exit("There is no fingerprint to compare with.")

    def java(*command):
        # Their words count, so in English. Not `check=True`: the result says it.
        return subprocess.run(command, capture_output=True, text=True).stdout

    aapt2 = find_aapt2()
    names = zipfile.ZipFile(bundle).namelist()
    problems = [
        *signature_problems(
            names,
            java("jarsigner", "-J-Duser.language=en", "-verify", bundle),
            java("keytool", "-J-Duser.language=en", "-printcert", "-jarfile", bundle),
            expected,
        ),
        *module_problems(names),
    ]
    with tempfile.TemporaryDirectory() as folder:
        apk = as_apk(bundle, folder, aapt2)
        problems += identity_problems(dump(aapt2, "badging", apk), version, code)
        problems += apk_problems(apk, aapt2)
        problems += licence_problems(zipfile.ZipFile(apk))
    for part in FOR_ERROR_REPORTS:
        there = any(it.startswith(f"BUNDLE-METADATA/{part}") for it in names)
        print(f"{part.rstrip('/')}: {'yes' if there else 'no'}")
    for problem in problems:
        print(f"PROBLEM  {problem}")
    if not problems:
        print(f"{APP_ID} {version} ({code}) is signed with the right key and asks for nothing new.")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
