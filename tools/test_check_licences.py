# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools   (after `flutter pub get`)"""

import json
import unittest
from pathlib import Path
from urllib.parse import unquote, urlparse

import check_licences as c

THIRD_PARTY = (c.ROOT / "docs/THIRD_PARTY.md").read_text()
PUBSPEC = "dependencies:\n  flutter:\n    sdk: flutter\n  intl: {}\n\ndev_dependencies:\n"


class Licences(unittest.TestCase):
    def test_the_allowlist_is_read_from_the_docs(self):
        allowed = c.read_allowlist(THIRD_PARTY)
        self.assertLessEqual({"MIT", "BSD-3-Clause", "Apache-2.0", "GPL-3.0-or-later"}, allowed)
        self.assertNotIn("GPL-2.0-only", allowed)

    def test_an_exception_does_not_allow_the_licence_without_it(self):
        entry = "GPL-2.0-only WITH Classpath-exception-2.0"
        allowed = c.read_allowlist(
            f"## Licence allowlist\n\nMIT, ISC, Zlib, {entry}, OFL-1.1. (Note, with a comma.)\n"
        )
        self.assertEqual(allowed, {"MIT", "ISC", "Zlib", entry, "OFL-1.1"})

    def test_an_unlisted_licence_text_is_unknown(self):
        self.assertIsNone(c.name_licence((c.ROOT / "LICENSE").read_text()))
        self.assertIsNone(c.name_licence(""))

    def test_an_added_condition_makes_a_licence_unknown(self):
        config = json.loads((c.ROOT / ".dart_tool/package_config.json").read_text())
        folder = next(p["rootUri"] for p in config["packages"] if p["name"] == "intl")
        text = (Path(unquote(urlparse(folder).path)) / "LICENSE").read_text()
        self.assertEqual(c.name_licence(text), "BSD-3-Clause")
        self.assertIsNone(c.name_licence(text + "\nNot for commercial use."))

    def test_the_licences_of_the_database_packages_are_told_apart(self):
        config = json.loads((c.ROOT / ".dart_tool/package_config.json").read_text())
        folders = {p["name"]: Path(unquote(urlparse(p["rootUri"]).path)) for p in config["packages"]}
        for name, licence in {"sqflite": "BSD-2-Clause", "sqlite3": "MIT", "yaml": "MIT"}.items():
            text = (folders[name] / "LICENSE").read_text()
            self.assertEqual(c.name_licence(text), licence)
            self.assertIsNone(c.name_licence(text + "\nNot for commercial use."))

    def test_android_libraries(self):
        found = dict(
            c.android_licences(
                "a:one:1\tThe Apache Software License, Version 2.0\n"
                "a:two:1\t\n"
                "a:three:1\tApache License 2.0|GNU General Public License v2\n"
                "io.flutter:arm64_v8a_release:1.0.0-anotherengine\t\n"
            )
        )
        self.assertEqual(found.pop("a:one:1"), "Apache-2.0")
        self.assertEqual(set(found.values()), {None})
        self.assertEqual(len(found), 3)


class DirectPackages(unittest.TestCase):
    def problems(self, version):
        table = "| flutter | Flutter SDK |\n| intl | 0.20.3 |"
        return list(c.direct_problems(PUBSPEC.format(version), table))

    def test_an_exact_listed_version_is_fine(self):
        self.assertEqual(self.problems("0.20.3"), [])

    def test_a_version_range_fails(self):
        for version in ("^0.20.3", "any", "", "'>=0.20.0 <0.21.0'"):
            self.assertEqual(len(self.problems(version)), 1, version)

    def test_an_override_needs_an_exact_listed_version_too(self):
        table = "| flutter | Flutter SDK |\n| intl | 0.20.3 |"
        for entry, count in {
            "intl: 0.20.3": 0,
            "intl: ^0.20.3": 1,
            "intl:\n    path: ../intl": 1,
            "other: 1.0.0": 1,
        }.items():
            pubspec = f"{PUBSPEC.format('0.20.3')}\ndependency_overrides:\n  {entry}\n"
            self.assertEqual(len(list(c.direct_problems(pubspec, table))), count, entry)

    def test_an_unlisted_version_fails(self):
        self.assertEqual(len(self.problems("0.20.4")), 1)


if __name__ == "__main__":
    unittest.main()
