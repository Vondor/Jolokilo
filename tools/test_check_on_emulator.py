# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import subprocess
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from check_on_emulator import (  # noqa: E402
    app_lines,
    install,
    installed_version,
    wait_until_gone,
    watch_opening,
)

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
        self.assertEqual(calls, [("install", "--no-streaming", "app.apk")])

    def test_again_after_a_hang(self):
        calls, run = self.tries(subprocess.TimeoutExpired("adb", 150))
        install("-r", "app.apk", run=run)
        self.assertEqual(calls[-1], ("install", "--no-streaming", "-r", "app.apk"))
        self.assertEqual(calls.count(("install", "--no-streaming", "-r", "app.apk")), 2)

    def test_not_again_when_android_refuses(self):
        calls, run = self.tries(subprocess.CalledProcessError(1, "adb"))
        with self.assertRaises(subprocess.CalledProcessError):
            install("app.apk", run=run)
        self.assertEqual(len(calls), 1)


LIGHT, DARK, HOME = (250, 250, 247), (18, 20, 22), (90, 60, 120)


class LightFlashTest(unittest.TestCase):
    def looks(self, *shown):
        """The screen shows these one after the other, then stays."""
        self.left = list(shown)
        return lambda: self.left.pop(0) if len(self.left) > 1 else self.left[0]

    def test_a_page_that_fades_out_slowly_is_waited_for(self):
        light, home = (LIGHT, 0.8), (HOME, 0.4)
        # One look in between, in which the fading hides it.
        look = self.looks(light, light, home, light, home, home, home, (DARK, 0.9))
        wait_until_gone(LIGHT, look, pause=0)
        self.assertEqual(self.left, [(DARK, 0.9)])
        self.assertEqual(len(watch_opening("dark", LIGHT, look)), 12)

    def test_a_page_that_stays_is_a_failure(self):
        with self.assertRaises(SystemExit):
            wait_until_gone(LIGHT, self.looks((LIGHT, 0.8)), seconds=0.05, pause=0)

    def test_one_light_picture_after_the_start_is_still_a_flash(self):
        for before in range(12):
            look = self.looks(*[(DARK, 0.9)] * before, (LIGHT, 0.51), (DARK, 0.9))
            with self.assertRaisesRegex(SystemExit, "light flash"):
                watch_opening("dark", LIGHT, look)

    def test_light_is_right_in_light(self):
        self.assertEqual(len(watch_opening("light", DARK, self.looks((LIGHT, 0.8)))), 12)


if __name__ == "__main__":
    unittest.main()
