#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Checks what a finished release APK really asks Android for.

    python3 tools/check_apk.py build/app/outputs/flutter-apk/app-release.apk

It reads the merged manifest inside the APK, so a permission or setting that a
library brings along is seen too. Needs aapt2 from the Android build tools.
"""

import os
import re
import subprocess
import sys
import zipfile
from pathlib import Path

# INTERNET is for the backup into the user's own Nextcloud and nothing else
# (D-066); test/platform/only_nextcloud_connects_test.dart looks at the code.
# Everything else about the network stays forbidden, also ACCESS_NETWORK_STATE.
# DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION comes from androidx.core. The app
# grants it to itself, it gives access to nothing and no user is asked.
# The others are for the signal at the end of a rest (D-034). None of them gives
# access to data.
INTERNET = "android.permission.INTERNET"
ALLOWED_PERMISSIONS = {
    "{id}.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION",
    INTERNET,
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.SCHEDULE_EXACT_ALARM",
    "android.permission.VIBRATE",
}
MIN_SDK = "24"
TARGET_SDK = "36"
DOMAINS = {
    f"{prefix}{name}"
    for prefix in ("", "device_")
    for name in ("root", "file", "database", "sharedpref")
} | {"external"}
WAYS_OUT = ("cloud-backup", "device-transfer", "cross-platform-transfer")


def find_aapt2():
    folder = Path(os.environ.get("ANDROID_HOME", "")) / "build-tools"
    versions = [p for p in folder.glob("*/aapt2") if re.fullmatch(r"[\d.]+", p.parent.name)]
    if not versions:
        sys.exit("aapt2 not found; set ANDROID_HOME to an Android SDK with build tools.")
    return max(versions, key=lambda p: [int(n) for n in p.parent.name.split(".")])


def manifest_problems(badging, manifest):
    """Problems in the output of `aapt2 dump badging` and `dump xmltree`."""

    def first(pattern, text):
        match = re.search(pattern, text, re.MULTILINE)
        return match.group(1) if match else None

    app_id = first(r"^package: name='([^']+)'", badging)
    if not app_id:
        yield "the application id cannot be read"
        return
    minimum = first(r"^(?:minSdkVersion|sdkVersion):'(\d+)'", badging)
    target = first(r"^targetSdkVersion:'(\d+)'", badging)
    if minimum != MIN_SDK:
        yield f"lowest Android version is API {minimum}, not {MIN_SDK}"
    if target != TARGET_SDK:
        yield f"target is API {target}, not {TARGET_SDK}"
    if re.search(r"^application-debuggable", badging, re.MULTILINE):
        yield "this is a debug build"

    allowed = {name.format(id=app_id) for name in ALLOWED_PERMISSIONS}
    asked = re.findall(r"^uses-permission[^:]*: name='([^']+)'", badging, re.MULTILINE)
    for name in asked:
        if name not in allowed:
            yield f"asks for the permission {name}"
    if INTERNET not in asked:
        yield "can't reach a Nextcloud, because it does not ask for the internet"

    if not re.search(r":allowBackup\(0x[0-9a-f]+\)=false", manifest):
        yield "android:allowBackup is not false"
    if not re.search(r":usesCleartextTraffic\(0x[0-9a-f]+\)=false", manifest):
        yield "android:usesCleartextTraffic is not false, so unencrypted connections are allowed"
    # From Android 7 on it would count instead.
    if ":networkSecurityConfig(" in manifest:
        yield "android:networkSecurityConfig is set, which nobody looks into"


def transfer_problems(rules):
    """Problems in `aapt2 dump xmltree` of the data extraction rules."""
    excluded = {}
    section = None
    for line in rules.splitlines():
        element = re.search(r"E: ([\w-]+)", line)
        if element and element.group(1) in WAYS_OUT:
            section = element.group(1)
            excluded[section] = set()
        elif element and element.group(1) == "include":
            yield f"{section} includes something"
        domain = re.search(r'A: domain="([^"]+)"', line)
        if domain and section:
            excluded[section].add(domain.group(1))
    for way in WAYS_OUT:
        missing = DOMAINS - excluded.get(way, set())
        if missing:
            yield f"{way} may copy {', '.join(sorted(missing))}"


def library_problems(names):
    """The tests bring their own SQLite; the app uses the one of Android."""
    for name in names:
        if re.search(r"^lib/.*sqlite", name):
            yield f"{name} is only for the tests"


def dump(aapt2, *arguments):
    return subprocess.run(
        [aapt2, "dump", *arguments], check=True, capture_output=True, text=True
    ).stdout


def apk_problems(apk, aapt2):
    """All problems of an APK; prints what they were read from."""
    badging = dump(aapt2, "badging", apk)
    manifest = dump(aapt2, "xmltree", "--file", "AndroidManifest.xml", apk)
    print(badging)
    problems = list(manifest_problems(badging, manifest))

    # The release build renames resource files, so the way to the rules goes
    # through their number: manifest -> resource table -> file.
    number = re.search(r":dataExtractionRules\(0x[0-9a-f]+\)=@(0x[0-9a-f]+)", manifest)
    if number:
        entry = re.search(
            rf"resource {number.group(1)} .*\n\s+\(\) \(file\) (\S+)",
            dump(aapt2, "resources", apk),
        )
        if not entry:
            sys.exit("The data extraction rules cannot be found in the APK.")
        rules = dump(aapt2, "xmltree", "--file", entry.group(1), apk)
        print(rules)
        problems += transfer_problems(rules)
    else:
        problems.append("android:dataExtractionRules is not set")

    return problems + list(library_problems(zipfile.ZipFile(apk).namelist()))


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    problems = apk_problems(sys.argv[1], find_aapt2())
    for problem in problems:
        print(f"PROBLEM  {problem}")
    if not problems:
        print(
            "The APK asks for the internet and the signal of a rest, allows nothing "
            "unencrypted and leaves nothing to Android's backup."
        )
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
