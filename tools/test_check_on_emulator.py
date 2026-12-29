# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from check_on_emulator import app_lines  # noqa: E402

LOG = """\
--------- beginning of main
12-29 10:00:00.000   500   520 I ActivityManager: Start proc 4711:org.example.app/u0a99 for activity
12-29 10:00:01.000  4711  4711 I flutter : first
12-29 10:00:02.000   900   900 I Other   : 4711 bananas
12-29 10:00:03.000   500   530 I ActivityManager: Process org.example.app (pid 4711) has died
12-29 10:00:04.000   500   520 I ActivityManager: Start proc 4800:org.example.app/u0a99 for activity
12-29 10:00:05.000  4800  4822 E flutter : second"""


class AppLinesTest(unittest.TestCase):
    def test_all_processes_of_the_app_and_what_android_says(self):
        lines = LOG.splitlines()
        self.assertEqual(
            app_lines(LOG, "org.example.app"),
            [lines[1], lines[2], lines[4], lines[5], lines[6]],
        )


if __name__ == "__main__":
    unittest.main()
