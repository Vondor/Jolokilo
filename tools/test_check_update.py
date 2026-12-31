# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import json
import shutil
import sqlite3
import tempfile
import unittest
from pathlib import Path

import check_update as c

ROOT = Path(__file__).resolve().parent.parent


class Update(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.file = self.database(2)

    def database(self, version):
        """One as the app made it with this layout, with its list of exercises."""
        file = self.folder / f"{version}.db"
        file.unlink(missing_ok=True)
        layout = ROOT / f"test/data/version_{version}.sql"
        database = sqlite3.connect(file)
        database.executescript(layout.read_text(encoding="utf-8"))
        listed = json.loads((ROOT / "assets/exercises/exercises.json").read_text(encoding="utf-8"))
        with database:
            database.executemany(
                "INSERT INTO exercise (id, kind, check_state) VALUES (?, 'reps', 'not_checked')",
                [(it["key"],) for it in listed["exercises"]],
            )
        database.close()
        return file

    def change(self, statement):
        with sqlite3.connect(self.file) as database:
            database.execute(statement)
        database.close()

    def test_all_rows_go_in_and_nothing_changed_is_fine(self):
        kept = c.fill(self.file)
        self.assertEqual(len(kept), sum(map(len, c.ROWS.values())))
        self.change("ALTER TABLE workout ADD COLUMN new TEXT")
        self.assertEqual(list(c.losses(kept, c.read(self.file))), [])

    def test_the_build_before_does_not_need_the_new_tables(self):
        old = self.database(1)
        kept = c.fill(old)
        self.assertEqual(
            c.ROWS.keys() - {table for table, *_ in kept}, {"plan_set_goal", "workout_set_goal"}
        )
        self.assertEqual(len(kept), sum(len(c.ROWS[it]) for it in {table for table, *_ in kept}))
        with sqlite3.connect(old) as database:
            database.execute("CREATE TABLE plan_set_goal (plan_exercise_id TEXT, position INTEGER)")
        database.close()
        self.assertEqual(list(c.losses(kept, c.read(old))), [])

    def test_the_goals_fit_the_exercise_as_the_app_stores_them(self):
        for table, owner in {"plan_set_goal": "plan_exercise",
                             "workout_set_goal": "workout_exercise"}.items():
            for row in c.ROWS[owner]:
                goals = [it for it in c.ROWS[table] if it[f"{owner}_id"] == row["id"]]
                heaviest = max(goals, key=lambda it: it["weight_g"])
                planned = "planned_" if owner == "workout_exercise" else ""
                self.assertEqual(len(goals), row[f"{planned}sets"])
                self.assertEqual(heaviest["weight_g"], row[f"{planned}weight_g"])
                self.assertEqual(heaviest["reps"], row[f"{planned}reps"])

    def test_a_lost_set_a_changed_weight_and_a_lost_column_are_seen(self):
        kept = c.fill(self.file)
        self.change("DELETE FROM logged_set WHERE id = 's11'")
        self.change("UPDATE logged_set SET weight_g = 80000 WHERE id = 's12'")
        self.change("ALTER TABLE workout_exercise RENAME COLUMN note TO words")
        self.assertEqual(len(list(c.losses(kept, c.read(self.file)))), 4)

    def test_every_lost_or_changed_goal_is_seen(self):
        kept = c.fill(self.file)
        self.change("DELETE FROM plan_set_goal WHERE position = 2")
        self.change("UPDATE workout_set_goal SET reps = 9 WHERE position = 3")
        self.assertEqual(len(list(c.losses(kept, c.read(self.file)))), 3)

    def test_every_lost_or_emptied_table_is_seen(self):
        kept = c.fill(self.file)
        for do in "DELETE FROM", "DROP TABLE":
            for table, rows in c.ROWS.items():
                with self.subTest(table, do=do):
                    copy = self.folder / "copy.db"
                    shutil.copy(self.file, copy)
                    with sqlite3.connect(copy) as database:
                        database.execute(f"{do} {table}")
                    database.close()
                    lost = list(c.losses(kept, c.read(copy)))
                    self.assertEqual(len(lost), len(rows))
                    self.assertTrue(all(f"('{table}'," in it for it in lost))

    def test_every_table_of_every_layout_is_compared_or_has_a_reason(self):
        layouts = sorted((ROOT / "test/data").glob("version_*.sql"))
        self.assertGreaterEqual(len(layouts), 2)
        for layout in layouts:
            with self.subTest(layout.name):
                version = int(layout.stem.removeprefix("version_"))
                c.expect_known_tables(self.database(version), "this layout")
        self.assertTrue(all(c.NOT_COMPARED.values()))
        self.assertFalse(c.NOT_COMPARED.keys() & c.ROWS.keys())

    def test_an_unknown_new_table_fails(self):
        self.change("CREATE TABLE android_metadata (locale TEXT)")
        self.assertEqual(c.unknown_tables(self.file), [])
        self.change("CREATE TABLE something_new (id TEXT)")
        with self.assertRaisesRegex(SystemExit, "FAILED  the new build .*: something_new. "):
            c.expect_known_tables(self.file, "the new build")

    def test_the_rows_keep_the_foreign_keys(self):
        c.fill(self.file)
        with sqlite3.connect(self.file) as database:
            self.assertEqual(database.execute("PRAGMA foreign_key_check").fetchall(), [])
        database.close()


if __name__ == "__main__":
    unittest.main()
