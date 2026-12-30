# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import subprocess
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from check_on_emulator import app_lines, install, installed_version  # noqa: E402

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


class VersionTest(unittest.TestCase):
    def test_the_name_exactly_as_built(self):
        package = "    versionCode=7 minSdk=24 targetSdk=36\n    versionName=0.261230.21-test\n"
        self.assertEqual(installed_version(package), "0.261230.21-test")


class InstallTest(unittest.TestCase):
    def tries(self, problem):
        calls = []

        def run(*arguments, timeout=60):
            calls.append(arguments)
            if len(calls) == 1 and problem:
                raise problem

        return calls, run

    def test_once_when_it_works(self):
        calls, run = self.tries(None)
        install("app.apk", run=run)
        self.assertEqual(calls, [("install", "app.apk")])

    def test_again_after_a_hang(self):
        calls, run = self.tries(subprocess.TimeoutExpired("adb", 150))
        install("-r", "app.apk", run=run)
        self.assertEqual(calls[-1], ("install", "-r", "app.apk"))
        self.assertEqual(calls.count(("install", "-r", "app.apk")), 2)

    def test_not_again_when_android_refuses(self):
        calls, run = self.tries(subprocess.CalledProcessError(1, "adb"))
        with self.assertRaises(subprocess.CalledProcessError):
            install("app.apk", run=run)
        self.assertEqual(len(calls), 1)


if __name__ == "__main__":
    unittest.main()
