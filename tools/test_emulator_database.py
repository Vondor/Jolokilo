# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import hashlib
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from emulator_database import DatabaseCheck, difference  # noqa: E402

ON_PHONE = b"the file on the phone"


class PullTest(unittest.TestCase):
    def pull(self, arriving):
        def adb(*arguments, text=True, timeout=60):
            if arguments[0] == "exec-out":
                return arriving.pop(0)
            if "md5sum" in arguments[1]:
                return f"{hashlib.md5(ON_PHONE).hexdigest()}  jolokilo.db\n"
            return ""

        return DatabaseCheck(adb, "org.example.app", lambda: None).pull("a.db").read_bytes()

    def test_a_broken_copy_is_fetched_again(self):
        self.assertEqual(self.pull([ON_PHONE[:5], ON_PHONE]), ON_PHONE)

    def test_a_copy_that_never_arrives_is_a_failure(self):
        with self.assertRaises(SystemExit):
            self.pull([b""] * 5)


class DifferenceTest(unittest.TestCase):
    def test_says_where(self):
        self.assertEqual(
            difference(b"abcd", b"abXYe"),
            "4 bytes before, 5 after, 2 differ, first at byte 2",
        )
        self.assertEqual(difference(b"ab", b"a"), "2 bytes before, 1 after, 0 differ")
