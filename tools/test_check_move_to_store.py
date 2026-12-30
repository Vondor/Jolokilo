# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import json
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_move_to_store  # noqa: E402
import made_up_training  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent


class MoveTest(unittest.TestCase):
    def test_the_words_are_those_of_the_app(self):
        """A changed text would show only in the slow check otherwise."""
        texts = json.loads((ROOT / "lib/l10n/app_en.arb").read_text(encoding="utf-8")).values()
        texts = [f"{it}\n" for it in texts if isinstance(it, str)]
        source = Path(check_move_to_store.__file__).read_text(encoding="utf-8")
        patterns = re.findall(r'(?:(?<!screen)\.tap|wait_for)\(r"([^"]+)"', source)
        self.assertGreater(len(patterns), 15)
        for pattern in [*patterns, check_move_to_store.ELSEWHERE]:
            with self.subTest(pattern):
                self.assertTrue(any(re.search(pattern, it) for it in texts))

    def test_the_guide_names_the_same_buttons(self):
        """docs/TEST_BUILD.md tells people to tap what this check taps."""
        guide = (ROOT / "docs/TEST_BUILD.md").read_text(encoding="utf-8")
        texts = json.loads((ROOT / "lib/l10n/app_en.arb").read_text(encoding="utf-8"))
        for key in [
            "tabsMore", "backupTitle", "backupFolderRow", "backupDone", "backupHaveOne",
            "backupPick", "backupUse", "backupBackTitle", "backupKeepOnYes", "backupTurnOff",
            "homePlans", "historyTitle",
        ]:
            with self.subTest(key):
                self.assertIn(f"**{texts[key]}**", guide)

    def test_whose_backup_it_is(self):
        name = "jolokilo-2026-12-29-18.05-1a2b3c4d-12.jolokilo"
        self.assertEqual(check_move_to_store.series(name), ("1a2b3c4d", 12))


class DifferencesTest(unittest.TestCase):
    def rows(self, **settings):
        stored = [{"rowid": i, "key": key, "value_json": value}
                  for i, (key, value) in enumerate(settings.items())]
        return {"plan": [{"rowid": 1, "id": "a", "name": "Push"}], "setting": stored,
                "backup_run": [{"rowid": 1}]}

    def found(self, before, after):
        return list(made_up_training.differences(
            made_up_training.training(before), made_up_training.training(after)))

    def test_only_what_belongs_to_the_app_may_differ(self):
        before = self.rows(look='"dark"', backup="{}", backup_series="{}")
        after = self.rows(look='"dark"') | {"backup_run": []}
        self.assertEqual(self.found(before, after), [])

    def test_it_finds_what_is_lost_or_changed(self):
        before = self.rows(look='"dark"')
        self.assertEqual(len(self.found(before, self.rows())), 1)
        self.assertEqual(len(self.found(before, self.rows(look='"light"'))), 1)
        self.assertEqual(len(self.found(before, before | {"plan": []})), 1)
        self.assertEqual(len(self.found(before, {**before, "other": []})), 1)
        moved = [{"rowid": 2, "id": "a", "name": "Push"}]
        self.assertEqual(len(self.found(before, before | {"plan": moved})), 1)

    def test_the_time_in_the_bin(self):
        goes_on = made_up_training.bin_goes_on
        before = {"plan a": [5, 1000]}
        self.assertTrue(goes_on(before, {"plan a": [5, 61_000]}))
        self.assertFalse(goes_on(before, {"plan a": [5, 0]}))
        self.assertFalse(goes_on(before, {"plan a": [6, 1000]}))
        self.assertFalse(goes_on(before, {}))


if __name__ == "__main__":
    unittest.main()
