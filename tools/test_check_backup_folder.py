# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import subprocess
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_backup_folder  # noqa: E402
from check_backup_folder import not_responding, page_state  # noqa: E402

DUMP = """\
  * Task{1 #9 type=standard I=org.example.app/.MainActivity}
    * Hist  #1: ActivityRecord{2 u0 com.example.files/.PickActivity t9}
      mHaveState=false mIcicle=null
      state=RESUMED delayedResume=false finishing=false
    * Hist  #0: ActivityRecord{3 u0 org.example.app/.MainActivity t9}
      mHaveState=%s mIcicle=%s
      state=%s delayedResume=false finishing=false
"""


class PageStateTest(unittest.TestCase):
    def state(self, *values):
        return page_state(DUMP % values, "org.example.app")

    def test_only_the_page_of_the_app_counts(self):
        self.assertEqual(self.state("true", "Bundle[]", "STOPPED"), ("STOPPED", True))
        self.assertEqual(self.state("false", "null", "STOPPING"), ("STOPPING", False))

    def test_the_names_in_android_7(self):
        dump = (DUMP % ("true", "Bundle[]", "STOPPED")).replace("mHaveState", "haveState")
        self.assertEqual(page_state(dump, "org.example.app"), ("STOPPED", True))

    def test_no_page(self):
        self.assertEqual(page_state("", "org.example.app"), (None, False))

    def test_who_does_not_respond(self):
        asked = "  mCurrentFocus=Window{7ab u0 Application Not Responding: %s}\n"
        self.assertEqual(not_responding(asked % "system"), "system")
        self.assertEqual(not_responding(asked % "org.example.app"), "org.example.app")
        shown = "  mCurrentFocus=Window{7ab u0 org.example.app/org.example.app.MainActivity}\n"
        behind = "  Window #3 Window{7ab u0 Application Not Responding: system}\n"
        self.assertIsNone(not_responding(shown + behind))


class FilesTest(unittest.TestCase):
    """A backup may get its final name while the folder is being looked at."""

    GONE = subprocess.CalledProcessError(1, "md5sum")

    def files(self, *answers):
        with (
            mock.patch.object(check_backup_folder, "shell", side_effect=answers),
            mock.patch.object(check_backup_folder.time, "sleep"),
        ):
            return check_backup_folder.FolderCheck.files(None)

    def test_looks_again(self):
        self.assertEqual(self.files(self.GONE, "12ab  ./a b.jolo\n"), {"a b.jolo": "12ab"})

    def test_not_for_ever(self):
        with self.assertRaises(subprocess.CalledProcessError):
            self.files(self.GONE, self.GONE, self.GONE)


if __name__ == "__main__":
    unittest.main()
