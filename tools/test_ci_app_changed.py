# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later

import re
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent / "ci-app-changed.sh"


class FolderTest(unittest.TestCase):
    """`folder`: does a change need the check of the folder for backups?"""

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.git("init", "-q")
        self.base = self.commit("README.md")

    def git(self, *arguments):
        who = ["-c", "user.name=Test", "-c", "user.email=test@example.org"]
        return subprocess.run(
            ["git", *who, *arguments], cwd=self.root, check=True, capture_output=True, text=True
        ).stdout.strip()

    def commit(self, *files):
        for name in files:
            file = self.root / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text("x")
        self.git("add", ".")
        self.git("commit", "-qm", "x")
        return self.git("rev-parse", "HEAD")

    def folder(self, *files, part="folder"):
        self.git("checkout", "-q", "--detach", self.base)
        said = subprocess.run(
            ["sh", str(SCRIPT), self.base, self.commit(*files)],
            cwd=self.root, check=True, capture_output=True, text=True,
        ).stdout.split()
        return dict(line.split("=") for line in said)[part] == "true"

    def test_these_need_it(self):
        for file in [
            "lib/platform/backup/backup_folder.dart",
            "lib/platform/files/save_window.dart",
            "lib/data/backup/backups.dart",
            "lib/features/backup/backup_page.dart",
            "lib/app/backup_job.dart",
            "lib/app/database_gate.dart",
            "tools/check_backup_pages.py",
            "lib/data/database.dart",
            "lib/something_new/a.dart",
            "android/app/build.gradle.kts",
            "test/platform/backup/app_on_a_phone.dart",
            "tools/check_backup_folder.py",
            "tools/check_on_emulator.py",
            "tools/emulator_save.py",
            "tools/ci-start-emulator.sh",
            "tools/ci-app-changed.sh",
            ".github/workflows/ci.yml",
            "pubspec.yaml",
            "pubspec.lock",
        ]:
            with self.subTest(file):
                self.assertTrue(self.folder(file, "lib/l10n/app_en.arb"))

    def test_these_do_not(self):
        self.assertFalse(
            self.folder(
                "docs/ROADMAP.md",
                "lib/main.dart",
                "lib/app/routes.dart",
                "lib/domain/muscles/balance.dart",
                "lib/features/muscles/muscles_page.dart",
                "lib/data/workouts/workout_service.dart",
                "lib/l10n/app_en.arb",
                "assets/exercises/exercises.json",
                "test/features/muscles_page_test.dart",
                "tools/pictures/movements.py",
                "tools/test_convert_pictures.py",
            )
        )

    def test_a_document_that_tests_read_runs_the_tests(self):
        root = SCRIPT.parent.parent
        read = set()
        for folder, pattern in (("test", "*.dart"), ("tools", "*.py")):
            for file in (root / folder).rglob(pattern):
                read |= set(
                    re.findall(r"""(?:File\(|/ )['"](docs/\w+\.md)['"]\)""", file.read_text("utf-8"))
                )
        self.assertIn("docs/DATA_FORMAT.md", read)
        self.assertIn("docs/THIRD_PARTY.md", read)
        for name in sorted(read):
            with self.subTest(name):
                self.assertTrue(self.folder(name, part="app"))
        self.assertFalse(self.folder("docs/ROADMAP.md", "README.md", part="app"))

    def test_the_bundle_is_tried_only_if_its_making_changes(self):
        for file in [
            "android/app/build.gradle.kts",
            ".github/workflows/play.yml",
            "pubspec.lock",
            "tools/ci-sign-play-bundle.sh",
            "tools/check_play_bundle.py",
            "tools/check_apk.py",
            "tools/check_test_build.py",
            "tools/version-code.sh",
            "tools/build-version.sh",
            "tools/ci-install-flutter.sh",
            "tools/test-build/test-build.gradle",
        ]:
            with self.subTest(file):
                self.assertTrue(self.folder(file, part="bundle"))
        others = ("lib/main.dart", "docs/GOOGLE_PLAY.md", "tools/pictures/movements.py")
        self.assertFalse(self.folder(*others, part="bundle"))

    def test_the_update_is_tried_only_if_the_layout_or_its_check_changes(self):
        for file in [
            "lib/data/layout.dart",
            "lib/data/layout_v3.dart",
            "lib/data/database_opener.dart",
            "lib/data/columns.dart",
            "lib/data/patience.dart",
            "pubspec.lock",
            "tools/check_update.py",
            "tools/ci-app-changed.sh",
            ".github/workflows/ci.yml",
        ]:
            with self.subTest(file):
                self.assertTrue(self.folder(file, part="update"))
                self.assertTrue(self.folder(file, part="app"))
        others = (
            "lib/main.dart",
            "lib/data/tables.dart",
            "lib/data/plans/plan_editor.dart",
            "test/data/layout_test.dart",
            "docs/DATA_FORMAT.md",
            "tools/emulator_save.py",
            ".github/workflows/play.yml",
        )
        self.assertFalse(self.folder(*others, part="update"))


if __name__ == "__main__":
    unittest.main()
