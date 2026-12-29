#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Compares the licence of every package in the app with the allowlist.

    flutter pub get
    python3 tools/check_licences.py                        # Dart packages
    python3 tools/check_licences.py --android libraries.txt  # Android too

libraries.txt is written by tools/list-android-libraries.gradle.kts. The
allowlist and the table of direct dependencies are read from
docs/THIRD_PARTY.md. A licence this script cannot name fails the check: read
the licence, then add it here or to REVIEWED in a pull request.

Not seen by this check: the build tools themselves (Gradle, compilers), which
are not part of the app.
"""

import argparse
import hashlib
import json
import re
import sys
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

BSD_TERMS = (
    r"(all rights reserved )?redistribution and use in source and binary forms with or "
    r"without modification are permitted provided that the following conditions are met "
    r"redistributions of source code must retain the above copyright notice this list of "
    r"conditions and the following disclaimer redistributions in binary form must reproduce "
    r"the above copyright notice this list of conditions and the following disclaimer in the "
    r"documentation and or other materials provided with the distribution "
)
BSD_NO_ENDORSEMENT = (
    r"neither the name of [a-z ]{1,60} nor the names of its contributors may be used to "
    r"endorse or promote products derived from this software without specific prior written "
    r"permission "
)
BSD_DISCLAIMER = (
    r"this software is provided by the copyright holders and contributors as is "
    r"and any express or implied warranties including but not limited to the implied "
    r"warranties of merchantability and fitness for a particular purpose are disclaimed in no "
    r"event shall the copyright (holder|owner) or contributors be liable for any direct "
    r"indirect incidental special exemplary or consequential damages including but not limited "
    r"to procurement of substitute goods or services loss of use data or profits or business "
    r"interruption however caused and on any theory of liability whether in contract strict "
    r"liability or tort including negligence or otherwise arising in any way out of the use of "
    r"this software even if advised of the possibility of such damage"
)
MIT = (
    r"permission is hereby granted free of charge to any person obtaining a copy of this "
    r"software and associated documentation files the software to deal in the software without "
    r"restriction including without limitation the rights to use copy modify merge publish "
    r"distribute sublicense and or sell copies of the software and to permit persons to whom "
    r"the software is furnished to do so subject to the following conditions the above "
    r"copyright notice and this permission notice shall be included in all copies or "
    r"substantial portions of the software the software is provided as is without warranty of "
    r"any kind express or implied including but not limited to the warranties of "
    r"merchantability fitness for a particular purpose and noninfringement in no event shall "
    r"the authors or copyright holders be liable for any claim damages or other liability "
    r"whether in an action of contract tort or otherwise arising from out of or in connection "
    r"with the software or the use or other dealings in the software"
)
# The whole text has to match, after an optional title.
TEXTS = {
    "BSD-3-Clause": BSD_TERMS + BSD_NO_ENDORSEMENT + BSD_DISCLAIMER,
    "BSD-2-Clause": r"(bsd 2 clause license )?" + BSD_TERMS + BSD_DISCLAIMER,
    "MIT": r"((the )?mit license( mit)? )?" + MIT,
}
# SHA-256 of the normalised text of the Apache License 2.0 up to "end of terms
# and conditions". What may follow is only the advice on how to apply it.
APACHE_2 = "3ed7d6acc328ae9cbc8f23b906e5cd2c7934f5349e1743dbe5b7b1940895ba46"

# Licences this script cannot read from the package. Each one was looked up.
REVIEWED = {
    # The notices of everything inside Flutter's engine, 1661 texts in one
    # file: BSD, MIT, Apache-2.0, zlib, ICU, libpng, FreeType and the like. For
    # Flutter 3.50.4 the file was searched for GPL, LGPL, AGPL, MPL, EPL, EUPL,
    # CDDL and non-commercial terms; none is in there. The hash makes a new
    # Flutter version fail here until that is done again.
    "dart:sky_engine": ("BSD-3-Clause", "0d5050142d6b4605704d8844fcd5656ac23e718cf8f7d1e41149950da5edb4ef"),
    # The same engine as an Android library; its POM names no licence. The
    # version ends in the engine's commit, which comes with Flutter 3.50.4.
    "android:io.flutter": ("BSD-3-Clause", "9cd60c2018612c4602571f959abc20236181c996"),
}

APACHE_NAMES = {
    "apache 2.0",
    "apache-2.0",
    "apache license 2.0",
    "apache license version 2.0",
    "the apache license version 2.0",
    "the apache software license version 2.0",
}


def normalise(text):
    """Lower-case words only, without copyright lines and list numbers."""
    lines = [
        re.sub(r"^\s*\d+\.\s", "", line)
        for line in text.splitlines()
        if not re.match(r"\s*(//\s*)?copyright\b.*\d{4}", line, re.IGNORECASE)
    ]
    text = re.sub(r"[^a-z0-9.]+", " ", " ".join(lines).lower())
    text = re.sub(r"\.(?!\d)", " ", text)
    return " ".join(text.split())


def name_licence(text):
    """The SPDX name of a licence text, or None if it is not known."""
    words = normalise(text)
    for name, pattern in TEXTS.items():
        if re.fullmatch(pattern, words):
            return name
    body, end, _ = words.partition("end of terms and conditions")
    if end and hashlib.sha256(body.encode()).hexdigest() == APACHE_2:
        return "Apache-2.0"
    return None


def read_allowlist(third_party):
    section = third_party.split("## Licence allowlist", 1)[1].split("\n## ", 1)[0]
    line = next(line for line in section.splitlines() if line.strip())
    # Whole entries: "GPL-2.0-only WITH ..." must not allow plain GPL-2.0-only.
    names = [" ".join(name.split()) for name in line.split(". (")[0].rstrip(". ").split(",")]
    if not all(re.fullmatch(r"[A-Za-z0-9.-]+( WITH [A-Za-z0-9.-]+)?", name) for name in names):
        sys.exit(f"An entry of the allowlist in docs/THIRD_PARTY.md is no licence: {names}")
    if len(names) < 5:
        sys.exit("The allowlist in docs/THIRD_PARTY.md cannot be read.")
    return set(names)


def dart_licences(config_path):
    """(name, licence or None) of every package the app or its tests use."""
    packages = {}
    for package in json.loads(config_path.read_text())["packages"]:
        uri = package["rootUri"]
        packages[package["name"]] = (
            Path(urllib.parse.unquote(urllib.parse.urlparse(uri).path))
            if uri.startswith("file:")
            else (config_path.parent / uri).resolve()
        )
    own = config_path.resolve().parent.parent
    sdk = packages["flutter"].parent.parent
    for name, folder in sorted(packages.items()):
        if folder == own:
            continue
        licence = folder / "LICENSE"
        # Parts of Flutter itself without their own file are under Flutter's.
        if not licence.exists() and sdk in folder.parents:
            licence = sdk / "LICENSE"
        if not licence.exists():
            yield name, None
            continue
        data = licence.read_bytes()
        reviewed = REVIEWED.get(f"dart:{name}")
        if reviewed and hashlib.sha256(data).hexdigest() == reviewed[1]:
            yield name, reviewed[0]
        else:
            yield name, name_licence(data.decode("utf-8", "replace"))


def android_licences(listing):
    """(name, licence or None) of every Android library in the release build."""
    for line in listing.splitlines():
        name, _, licences = line.partition("\t")
        group, _, version = name.split(":")
        reviewed = REVIEWED.get(f"android:{group}")
        if reviewed and version.endswith(reviewed[1]):
            yield name, reviewed[0]
            continue
        found = {
            " ".join(licence.lower().replace(",", " ").split())
            for licence in licences.split("|")
            if licence
        }
        yield name, "Apache-2.0" if found and found <= APACHE_NAMES else None


def direct_problems(pubspec, third_party):
    """Direct packages and overrides without an exact version or a row in the docs."""
    for section in re.findall(
        r"^(?:(?:dev_)?dependencies|dependency_overrides):\n((?:[ #].*\n|\n)*)", pubspec, re.MULTILINE
    ):
        entries = re.findall(
            r"^  (\w+):[ ]*(.*)\n(?:    (.*)\n)?", section, re.MULTILINE
        )
        for name, version, below in entries:
            if below == "sdk: flutter" and not version:
                version = "Flutter SDK"
            elif not re.fullmatch(r"\d+\.\d+\.\d+(\+\d+)?", version):
                yield f"{name}: '{version or below}' in pubspec.yaml is not one exact version"
                continue
            if f"| {name} | {version} |" not in third_party:
                yield f"{name} {version}: no row in docs/THIRD_PARTY.md"


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--android", type=Path, help="list of Android libraries")
    arguments = parser.parse_args()

    third_party = (ROOT / "docs/THIRD_PARTY.md").read_text()
    allowed = read_allowlist(third_party)
    found = list(dart_licences(ROOT / ".dart_tool/package_config.json"))
    if arguments.android:
        libraries = list(android_licences(arguments.android.read_text()))
        if not libraries:
            sys.exit(f"{arguments.android} names no library; the listing failed.")
        found += libraries

    problems = list(direct_problems((ROOT / "pubspec.yaml").read_text(), third_party))
    for name, licence in found:
        print(f"{licence or 'UNKNOWN':14} {name}")
        if licence not in allowed:
            problems.append(f"{name}: licence {licence or 'unknown'} is not on the allowlist")
    print(f"\n{len(found)} packages checked.")
    if not arguments.android:
        print("The Android libraries were not checked; CI does that with --android.")
    for problem in problems:
        print(f"PROBLEM  {problem}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
