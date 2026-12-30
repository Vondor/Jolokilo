# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import json
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_backup_pages  # noqa: E402

TEXTS = Path(__file__).resolve().parent.parent / "lib/l10n/app_en.arb"


class PagesTest(unittest.TestCase):
    def test_only_finished_backups_count(self):
        files = {
            "jolokilo-a.jolokilo": "1",
            "jolokilo-b.jolokilo.part": "2",
            "not ours.txt": "3",
        }
        self.assertEqual(check_backup_pages.backups(files), {"jolokilo-a.jolokilo": "1"})

    def test_the_words_are_those_of_the_app(self):
        """A changed text would show only in the slow check otherwise."""
        texts = json.loads(TEXTS.read_text(encoding="utf-8")).values()
        texts = [it for it in texts if isinstance(it, str)]
        source = Path(check_backup_pages.__file__).read_text(encoding="utf-8")
        patterns = re.findall(r'(?:tap|wait_for|USE =|BACK =|REPLACE =)\(? ?r"([^"]+)"', source)
        self.assertGreater(len(patterns), 15)
        for pattern in patterns:
            with self.subTest(pattern):
                self.assertTrue(any(re.search(pattern, it) for it in texts))


if __name__ == "__main__":
    unittest.main()
