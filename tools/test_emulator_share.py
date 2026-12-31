# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import json
import re
import tempfile
import unittest
from pathlib import Path

import emulator_share

ROOT = Path(__file__).resolve().parent.parent

DUMP = """
  * Task{1 #12 type=standard A=10093 U=0 visible=true}
    * Hist  #1: ActivityRecord{a1b2c3 u0 org.example.app/.Other t12}
    * Hist #0: ActivityRecord{d4e5f6 u0 org.example.app/some.MainActivity t12}
  * Task{2 #13}
    * Hist #0: ActivityRecord{777777 u0 org.example.app2/.Main t13}
"""


class ShareTest(unittest.TestCase):
    def test_pages_of_the_app(self):
        self.assertEqual(emulator_share.activities(DUMP, "org.example.app"), {"a1b2c3", "d4e5f6"})
        self.assertEqual(emulator_share.activities("", "org.example.app"), set())

    def test_the_newest_of_the_sdk(self):
        with tempfile.TemporaryDirectory() as folder:
            for name in ["9.0.0", "36.0.0", "36.1.0-rc1", "35.0.1"]:
                (Path(folder) / name).mkdir()
            self.assertEqual(
                emulator_share.newest(Path(folder), r"\d+\.\d+\.\d+").name, "36.0.0"
            )
            with self.assertRaises(SystemExit):
                emulator_share.newest(Path(folder), r"android-\d+")

    def test_the_words_it_waits_for_are_those_of_the_app(self):
        texts = json.loads((ROOT / "lib/l10n/app_en.arb").read_text(encoding="utf-8"))
        for key, words in {
            "shareOnlyAdds": emulator_share.NOT_YOURS,
            "homePlans": "Plans and folders",
            "plansAdd": "New plan or folder",
            "plansMoreForFolder": "More for this folder",
            "shareRow": "Share with a friend",
            "shareWeights": "Include my weights",
            "shareTitle": "Share",
            "shareTaken": "You already have",
            "shareAdd": "Add to my plans",
            "commonUndo": "Undo",
            "shareNotPlans": "no plans from Jolokilo",
            "shareTooBig": "too much in this file",
            "shareNotRead": "can’t be read",
            "shareGet": "Get a plan from a file",
            "shareIsExport": "all of somebody’s training",
        }.items():
            self.assertIn(words, texts[key])
            source = Path(emulator_share.__file__).read_text(encoding="utf-8")
            self.assertIn(words, source)

    def test_the_ending_is_the_one_of_the_app(self):
        manifest = (ROOT / "android/app/src/main/AndroidManifest.xml").read_text()
        dart = (ROOT / "lib/domain/share/shared_plans.dart").read_text()
        ending = re.search(r"shareFileEnding = '\.(\w+)'", dart).group(1)
        self.assertEqual(ending, "jolokiloplan")
        self.assertEqual(manifest.count(f".{ending}\""), 4)


if __name__ == "__main__":
    unittest.main()
