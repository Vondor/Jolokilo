# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import json
import sqlite3
import tempfile
import unittest
from pathlib import Path

import check_update as c

ROOT = Path(__file__).resolve().parent.parent


class Update(unittest.TestCase):
    def setUp(self):
        """The database as the app makes it, with its list of exercises."""
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.file = Path(folder.name) / "app.db"
        database = sqlite3.connect(self.file)
        database.executescript((ROOT / "test/data/version_1.sql").read_text(encoding="utf-8"))
        listed = json.loads((ROOT / "assets/exercises/exercises.json").read_text(encoding="utf-8"))
        with database:
            database.executemany(
                "INSERT INTO exercise (id, kind, check_state) VALUES (?, 'reps', 'not_checked')",
                [(it["key"],) for it in listed["exercises"]],
            )
        database.close()

    def change(self, statement):
        with sqlite3.connect(self.file) as database:
            database.execute(statement)
        database.close()

    def test_all_rows_go_in_and_nothing_changed_is_fine(self):
        kept = c.fill(self.file)
        self.assertEqual(len(kept), sum(map(len, c.ROWS.values())))
        self.change("ALTER TABLE workout ADD COLUMN new TEXT")
        self.assertEqual(list(c.losses(kept, c.read(self.file))), [])

    def test_a_lost_set_a_changed_weight_and_a_lost_column_are_seen(self):
        kept = c.fill(self.file)
        self.change("DELETE FROM logged_set WHERE id = 's11'")
        self.change("UPDATE logged_set SET weight_g = 80000 WHERE id = 's12'")
        self.change("ALTER TABLE workout_exercise RENAME COLUMN note TO words")
        self.assertEqual(len(list(c.losses(kept, c.read(self.file)))), 4)


if __name__ == "__main__":
    unittest.main()
