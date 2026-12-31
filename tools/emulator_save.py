# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Saving everything as a file on a real Android, called by check_on_emulator.py.

Android's own window for choosing a place, and what happens behind it, exists
only there. With ten years of made-up training: saves, closes the window without
saving, saves after Android has ended the app behind the window, saves with no
room left, and once more with room again. Every time it looks at the file, or that there is none.
Last it damages the database under the open app: there is no file, and the database is still there.
Runs after DatabaseCheck, which has made adb root.
"""

import hashlib
import json
import re
import sqlite3
import subprocess
import sys
import time
import xml.etree.ElementTree as ElementTree

DOWNLOADS = "/data/media/0/Download"
# The button of Android's window.
SAVE = r"^(SAVE|Save)$"

TEN_YEARS = [
    # 2,000 workouts of 6 exercises with 4 sets each; the last one is running.
    """INSERT INTO workout (id, plan_name, state, started_utc_ms, started_offset_min,
       started_day, ended_utc_ms, ended_offset_min, ended_day)
       WITH RECURSIVE n (i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < 1999)
       SELECT 'w' || i, '=Push, "A"' || char(10) || '\U0001F4AA', CASE i WHEN 1999 THEN 'running'
       ELSE 'finished' END, i * 1000, 60, '2016-12-01', CASE WHEN i < 1999 THEN i * 1000 END,
       CASE WHEN i < 1999 THEN 60 END, CASE WHEN i < 1999 THEN '2016-12-01' END FROM n""",
    """INSERT INTO workout_exercise (id, workout_id, exercise_name, kind, position)
       WITH RECURSIVE n (i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < 11999)
       SELECT 'we' || i, 'w' || (i / 6), 'Exercise', 'weight_reps', i % 6 FROM n""",
    """INSERT INTO workout_exercise_muscle SELECT id, 'chest', 'main' FROM workout_exercise""",
    """INSERT INTO logged_set (id, workout_exercise_id, position, weight_g, reps, is_warmup,
       logged_from, logged_utc_ms, logged_offset_min, logged_day)
       WITH RECURSIVE n (i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < 47999)
       SELECT 's' || i, 'we' || (i / 4), i % 4 + 1, 82500, 8, 0, 'app', i * 1000, 60,
       '2016-12-01' FROM n""",
]


class SaveCheck:
    def __init__(self, adb, app_id, start, database, pictures):
        """`pictures` is the beginning of the names of the screenshots."""
        self.adb = adb
        self.app_id = app_id
        self.start = start
        self.database = database
        self.pictures = pictures

    def shell(self, command, **options):
        return self.adb("shell", command, **options)

    def nodes(self):
        """What is on the screen: (words, middle, is switched on)."""
        try:
            self.shell("rm -f /data/local/tmp/ui.xml; uiautomator dump /data/local/tmp/ui.xml")
            root = ElementTree.fromstring(self.shell("cat /data/local/tmp/ui.xml"))
        except (subprocess.SubprocessError, ElementTree.ParseError):
            return []  # The screen is moving; the caller asks again.
        found = []
        for node in root.iter("node"):
            left, top, right, bottom = map(int, re.findall(r"-?\d+", node.get("bounds")))
            words = f"{node.get('text', '')}\n{node.get('content-desc', '')}".strip()
            middle = ((left + right) // 2, (top + bottom) // 2)
            found.append((words, middle, node.get("enabled") == "true"))
        return found

    def wait_for(self, pattern, seconds=90):
        """The middle of the first thing on the screen with these words."""
        end = time.monotonic() + seconds
        nodes = []
        while time.monotonic() < end:
            nodes = self.nodes()
            for words, middle, is_on in nodes:
                if is_on and re.search(pattern, words):
                    return middle
            time.sleep(1)
        self.picture("failed")
        print("\n".join(words for words, _, _ in nodes if words))
        sys.exit(f"FAILED  nothing on the screen says {pattern!r}")

    def tap(self, pattern):
        x, y = self.wait_for(pattern)
        self.shell(f"input tap {x} {y}")

    def tap_save(self, then=None):
        """The button does nothing while the window is still moving. `then` is
        the answer to Android's question whether to replace a file."""
        for _ in range(5):
            self.close_keyboard()
            self.tap(SAVE)
            time.sleep(4)
            if then:
                self.tap(then)
                time.sleep(4)
            nodes = self.nodes()
            while not nodes:
                time.sleep(1)
                nodes = self.nodes()
            if not any(re.search(SAVE, words) for words, _, _ in nodes):
                return
        self.picture("failed")
        print("\n".join(words for words, _, _ in self.nodes() if words))
        print(self.shell("ls -ld /sdcard/ /sdcard/Download 2>&1; df -k /sdcard/ 2>&1; true"))
        print("\n".join(self.shell("logcat -d *:W").splitlines()[-60:]))
        sys.exit("FAILED  Android's window does not save")

    def close_keyboard(self):
        """On Android 7 it sometimes opens by itself and lies over the button,
        which is still listed as if it could be tapped."""
        if "mInputShown=true" in self.shell("dumpsys input_method"):
            self.shell("input keyevent KEYCODE_BACK")
            time.sleep(1)

    def picture(self, name):
        file = self.pictures.with_name(f"{self.pictures.name}-save-{name}.png")
        file.write_bytes(self.adb("exec-out", "screencap -p", text=False))

    def saved(self):
        """The names of the files that are there."""
        listed = self.shell(f"find {DOWNLOADS} -name 'Jolokilo*'")
        return {line for line in listed.splitlines() if line}

    def open_window(self):
        self.shell(f"am force-stop {self.app_id}")
        self.start()
        self.tap(r"^More\b")
        self.tap(r"^My data")
        return self.open_window_from_page()

    def open_window_from_page(self):
        self.tap(r"^Save as a file$")
        started = time.monotonic()
        self.wait_for(r"^Jolokilo-.*\.json$")
        seconds = time.monotonic() - started
        time.sleep(2)
        if not self.can_save():
            # Android 7 starts with "Recent", where nothing can be saved.
            self.tap(r"^Show roots$")
            self.tap(r"^Downloads$")
        self.wait_for(SAVE)
        return seconds

    def close_window(self, seconds=60):
        """Back until the app says "Not saved". The first Back may only close the
        keyboard. A screen that says nothing yet is no reason for another one:
        with Android's window gone, it would leave the app. So Back is pressed
        again only if that window is still there 3 seconds after the last one."""
        end = time.monotonic() + seconds
        pressed = None
        is_open = True
        while time.monotonic() < end:
            if is_open and (pressed is None or time.monotonic() - pressed > 3):
                self.shell("input keyevent KEYCODE_BACK")
                pressed = time.monotonic()
            nodes = self.nodes()
            if any("Not saved" in words for words, _, _ in nodes):
                return
            is_open = any(re.search(SAVE, words) for words, _, _ in nodes)
            time.sleep(0.5)
        self.wait_for("Not saved", 1)

    def can_save(self):
        return any(is_on and re.search(SAVE, words) for words, _, is_on in self.nodes())

    def read(self, path):
        """The file as it is on the phone. A long answer of adb once came with
        a part missing, on Android 7; the phone's own sum tells whose fault a
        broken file is."""
        on_phone = self.shell(f"md5sum '{path}'").split()[0]
        for _ in range(3):
            content = self.adb("exec-out", f"cat '{path}'", text=False)
            if hashlib.md5(content).hexdigest() == on_phone:
                return content
            print(f"adb gave {len(content)} bytes that are not those of the phone, again")
        sys.exit(f"FAILED  adb does not give {path} as it is on the phone")

    def expect_whole(self, path, database):
        text = self.read(path)
        content = json.loads(text)

        def value(sql):
            return database.execute(sql).fetchone()[0]

        for name, table in [
            ("workouts", "workout"),
            ("workout_exercises", "workout_exercise"),
            ("sets", "logged_set"),
            ("exercises", "exercise"),
        ]:
            count = value(f"SELECT count(*) FROM {table}")
            if not len(content[name]) == content["counts"][name] == count > 0:
                sys.exit(f"FAILED  {name}: {len(content[name])} in the file, {count} stored")
        names = {it["plan_name"] for it in content["workouts"]}
        if names != {'=Push, "A"\n\U0001F4AA'} or content["settings"]["kept"] != "ä":
            sys.exit(f"FAILED  the texts are different in the file: {names}")
        print(f"{path}: {len(text)} bytes, everything is in it")

    def expect_no_new(self, before, what):
        after = self.saved()
        if after != before:
            sys.exit(f"FAILED  {what}: left {after - before}")

    def replace_older(self, files, older, database):
        # It has a number in its name, which is nowhere else on the screen.
        self.shell(f"head -c 3000000 /dev/zero | tr '\\0' 'x' >> '{older}'")
        self.open_window()
        self.tap(r"\(1\)")
        self.tap_save(then=r"^(OK|Ok|Overwrite|OVERWRITE|Replace|REPLACE)$")
        self.wait_for(r"\bSaved\b")
        self.picture("replaced")
        self.expect_no_new(files, "replacing an older file")
        self.expect_whole(older, database)
        print("a longer older file was replaced, and nothing of it is left")

    def damaged(self):
        """Android deletes a damaged database as soon as a connection that can
        write meets the damage. An export meets every damage there is."""
        good = self.database.pull("before-damage.db")
        pages = good.read_bytes()
        bad = good.with_name("damaged-while-open.db")
        bad.write_bytes(pages[:4096] + b"\x55" * (len(pages) - 4096))
        before = self.saved()
        self.start()
        self.tap(r"^More\b")
        self.tap(r"^My data")
        self.wait_for(r"^Save as a file$")
        # At the start the app would refuse it.
        self.database.push(bad)
        self.tap(r"^Save as a file$")
        self.wait_for(r"could not be made")
        self.picture("damaged")
        self.expect_no_new(before, "a damaged database")
        if "jolokilo.db" not in self.database.files():
            sys.exit(f"FAILED  the damaged database is gone: {self.database.files()}")
        if self.database.pull("after-damage.db").read_bytes() != bad.read_bytes():
            sys.exit("FAILED  the damaged database was changed")
        print("damaged while the app is open: the app says so, and the database is still there")
        self.database.push(good)

    def run(self):
        file = self.database.pull("years.db")
        database = sqlite3.connect(file)
        with database:
            for statement in TEN_YEARS:
                database.execute(statement)
        self.database.push(file)
        self.shell("mkdir -p /sdcard/Download")
        self.database.clear_log()

        seconds = self.open_window()
        print(f"ten years: the window was there after {seconds:.0f} s")
        self.picture("window")
        self.tap_save()
        self.wait_for(r"\bSaved\b")
        self.picture("saved")
        first = self.saved()
        if len(first) != 1:
            sys.exit(f"FAILED  expected one file, found {first}")
        self.expect_whole(*first, database)

        self.open_window()
        self.close_window()
        self.picture("cancelled")
        self.expect_no_new(first, "closing the window")
        print("window closed: the app says so, and there is no new file")

        self.open_window()
        self.shell(f"kill -9 $(pidof {self.app_id})")
        time.sleep(2)
        self.tap_save()
        time.sleep(3)
        self.picture("ended")
        end = time.monotonic() + 40
        while self.saved() == first and time.monotonic() < end:
            time.sleep(1)
        time.sleep(5)
        second = self.saved() - first
        if len(second) != 1:
            sys.exit(f"FAILED  after Android ended the app: expected one new file, found {second}")
        self.expect_whole(*second, database)
        print("saved although Android had ended the app behind the window")

        # Android 7 never replaces a file in Downloads: it makes one more.
        if int(self.shell("getprop ro.build.version.sdk")) > 24:
            self.replace_older(first | second, *second, database)

        # A small disk in the place of Downloads: room for the empty file of the
        # window, not for the 15 MB that go in.
        # (Filling the phone itself ends half of Android's other apps.) Removing
        # the file too soon after writing ends Android's list of downloads, and the
        # app with it: before the pause in SaveWindow.kt in about 1 of 5 tries.
        print(
            self.shell(
                f"(mount -t tmpfs -o size=2m tmpfs {DOWNLOADS} && "
                f"chown 1023:1023 {DOWNLOADS} && chmod 777 {DOWNLOADS} && "
                f"chcon u:object_r:media_rw_data_file:s0 {DOWNLOADS} && "
                f"ls -ldZ {DOWNLOADS} && id && getenforce) 2>&1; true"
            )
        )
        try:
            print(f"small disk: {self.shell('df -k /sdcard/Download | tail -n 1').strip()}")
            before = self.saved()
            self.open_window()
            process = self.shell(f"pidof {self.app_id}")
            self.tap_save()
            self.wait_for("not enough room")
            self.picture("full")
            self.expect_no_new(before, "no room left")
        finally:
            self.shell(f"umount -l {DOWNLOADS}")
        print("no room left: the app says so, and there is no half file")

        # There is room again, and the app goes on without a new start.
        before = self.saved()
        self.open_window_from_page()
        self.tap_save()
        self.wait_for(r"\bSaved\b")
        new = self.saved() - before
        if len(new) != 1:
            sys.exit(f"FAILED  with room again: expected one new file, found {new}")
        self.expect_whole(*new, database)
        if self.shell(f"pidof {self.app_id}") != process:
            sys.exit("FAILED  the app was ended when there was no room")
        print("room again: the same app saves everything")

        log = self.shell("logcat -d")
        crashes = [
            line
            for line in log.splitlines()
            if re.search(rf"E/flutter|E flutter|ANR in {re.escape(self.app_id)}", line)
            or (f"Process: {self.app_id}" in line)
        ]
        if crashes:
            print("\n".join(crashes[:20]))
            sys.exit("FAILED  the log shows a crash or an error while saving")
        # After the look at the log: here the app has an error to write there.
        self.damaged()
        self.database.clear_log()
        database.close()
