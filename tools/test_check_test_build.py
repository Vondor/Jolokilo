# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import subprocess
import unittest
from pathlib import Path

import check_test_build as c

OURS = "a" * 64
OTHER = "b" * 64


def certificates(digest, name="CN=Example"):
    return (
        f"Signer #1 certificate DN: {name}\n"
        f"Signer #1 certificate SHA-256 digest: {digest}\n"
        f"Signer #1 certificate SHA-1 digest: {'c' * 40}\n"
    )


class Signature(unittest.TestCase):
    def problems(self, text):
        return list(c.signature_problems(text, OURS))

    def test_only_our_key_passes(self):
        self.assertEqual(self.problems(certificates(OURS)), [])
        self.assertEqual(len(self.problems(certificates(OTHER))), 1)
        self.assertEqual(len(self.problems(certificates(OURS) + certificates(OTHER))), 1)
        self.assertEqual(len(self.problems("")), 1)

    def test_a_debug_key_is_named(self):
        text = certificates(OTHER, "C=US, O=Android, CN=Android Debug")
        self.assertIn("is signed with a debug key", self.problems(text))


class Update(unittest.TestCase):
    before = ("org.example.app", 261229003, "0.261229.3-test")

    def test_a_later_build_passes(self):
        new = ("org.example.app", 261229004, "0.261229.4-test")
        self.assertEqual(list(c.update_problems(new, self.before)), [])

    def test_the_same_code_another_id_or_no_mark_fails(self):
        self.assertEqual(len(list(c.update_problems(self.before, self.before))), 1)
        new = ("org.example.other", 261229004, "0.261229.4")
        self.assertEqual(len(list(c.update_problems(new, self.before))), 2)

    def test_the_package_line_is_read(self):
        line = "package: name='org.example.app' versionCode='7' versionName='0.1.2-test' x='1'\n"
        self.assertEqual(c.package(line), ("org.example.app", 7, "0.1.2-test"))


class VersionCode(unittest.TestCase):
    def code(self, version):
        return subprocess.run(
            ["sh", str(Path(c.__file__).with_name("version-code.sh")), version],
            capture_output=True,
            text=True,
        )

    def test_it_rises_with_every_build(self):
        versions = ["0.261229.0", "0.261229.8", "0.261229.9", "0.261229.10", "0.261229.999",
                    "0.261230.0", "0.270101.0", "1.270101.1"]
        codes = [int(self.code(it).stdout) for it in versions]
        self.assertEqual(codes[1], 261229008)
        self.assertEqual(codes, sorted(set(codes)))
        self.assertLess(int(self.code("9.991231.999").stdout), 2100000000)

    def test_anything_else_is_refused(self):
        for version in ["", "0.0.0", "0.261229", "0.261229.1000", "0.261229.4-test"]:
            self.assertNotEqual(self.code(version).returncode, 0, version)


if __name__ == "__main__":
    unittest.main()
