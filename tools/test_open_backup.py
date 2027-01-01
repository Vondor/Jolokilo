# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import os
import sqlite3
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from open_backup import NotOpened, database_of, parts, prepared  # noqa: E402

try:
    from cryptography.hazmat.primitives.kdf import argon2  # noqa: F401

    CAN_UNLOCK = True
except ImportError:
    CAN_UNLOCK = False

# Made by the app; see test/data/backup/lock_test.dart.
LOCKED = Path(__file__).resolve().parent.parent / "test/data/backup/locked_for_ever.jolokilo"
PASSWORD = "Drei Kürbisse im Aufzug"


def summed(content):
    return content + b"%08x\n" % zlib.crc32(content)


class OpenBackupTest(unittest.TestCase):
    def test_ci_does_not_leave_the_important_part_out(self):
        if os.environ.get("CI"):
            self.assertTrue(CAN_UNLOCK)

    @unittest.skipUnless(CAN_UNLOCK, "needs cryptography 44 or later")
    def test_the_file_that_opens_for_ever(self):
        content = LOCKED.read_bytes()
        # As another keyboard writes it.
        typed = " Drei\u00a0Ku\u0308rbisse im Aufzug "
        database = database_of(content, lambda: typed)
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "database"
            file.write_bytes(database)
            opened = sqlite3.connect(file)
            count = opened.execute(
                "SELECT count(*) FROM plan WHERE deleted_utc_ms IS NULL"
            ).fetchone()[0]
            opened.close()
        self.assertEqual(count, parts(content)[1]["plans"])

    @unittest.skipUnless(CAN_UNLOCK, "needs cryptography 44 or later")
    def test_another_password_or_a_change(self):
        content = LOCKED.read_bytes()
        with self.assertRaisesRegex(NotOpened, "Another password"):
            database_of(content, lambda: PASSWORD + "!")
        changed = summed(content[:-9].replace(b'"plans":1', b'"plans":2'))
        with self.assertRaisesRegex(NotOpened, "Another password"):
            database_of(changed, lambda: PASSWORD)

    def test_without_a_password(self):
        head = b'JOLOKILO-BACKUP 1\n{"protection":"none","database_bytes":4}\n'
        self.assertEqual(database_of(summed(head + b"a\nb\n")), b"a\nb\n")

    def test_damaged(self):
        content = LOCKED.read_bytes()
        for bad in (b"", b"x" * 50, content[:-1], content[:5000], content[1:]):
            with self.assertRaisesRegex(NotOpened, "damaged"):
                database_of(bad)

    def test_what_counts_as_the_password(self):
        self.assertEqual(prepared("\u3000a\u00a0 b\u2003"), "a  b")
        self.assertEqual(prepared("z\u0307"), "ż")


if __name__ == "__main__":
    unittest.main()
