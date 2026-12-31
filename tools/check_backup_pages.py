#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Backing up and getting it back, in the finished app on a running emulator.

    python3 tools/check_backup_pages.py app-release.apk screenshots/

Taps through the pages as a person would: turns the backup on, gets an older
state back, gets everything back on a phone that is new to the app, sets a
password, loses its key and enters it again, takes that to one more new phone,
and gets everything back once more after the database was damaged, which
Android's SQLite would delete. What is stored is looked at with adb, and a
locked backup is opened with tools/open_backup.py, without the app. That needs
the Python package `cryptography`. Needs an emulator that allows `adb root`.
"""

import base64
import re
import sqlite3
import subprocess
import sys
import time
import xml.etree.ElementTree as ElementTree
from pathlib import Path

from check_backup_folder import FOLDER, OLDER, ROOTS, SHOWN, FolderCheck, adb, expect, shell
from check_on_emulator import print_app_log, wait_for
from emulator_database import DatabaseCheck, become_root
from open_backup import PROTECTION, database_of, parts, prepared

ENDING = ".jolokilo"
USE = r"^Use this backup$"
BACK = r"^Everything is back"
REPLACE = r"^Yes, replace everything$"
PASSWORD = "three green lamps"

WORKOUT = """INSERT INTO workout (id, plan_name, state, started_utc_ms, started_offset_min,
    started_day, ended_utc_ms, ended_offset_min, ended_day)
    VALUES (?, 'Push', 'finished', 1796000000000, 60, '2026-11-30', 1796003600000, 60,
    '2026-11-30')"""


def backups(files):
    """Those of the files in the folder that are finished backups."""
    return {name: total for name, total in files.items() if name.endswith(ENDING)}


class PagesCheck(FolderCheck):
    def __init__(self, app_id, api, pictures):
        super().__init__(app_id, api, pictures)
        self.screen.pictures = pictures / f"api{api}-backup"
        self.database = DatabaseCheck(adb, app_id, self.start)

    def start(self):
        """The app itself, which answers no questions."""
        shell(f"monkey -p {self.app_id} -c android.intent.category.LAUNCHER 1")
        wait_for("the app starts", lambda: self.screen.is_in_front(self.app_id))

    def tap(self, pattern):
        self.screen.wait_for(pattern)
        # The app ignores taps on a page that has just opened.
        time.sleep(1.5)
        self.screen.tap(pattern)

    def backups(self):
        return backups(self.files())

    def wait_for_backups(self, count):
        """One is there under its last name only when it is whole."""
        wait_for(f"{count} backups", lambda: len(self.backups()) >= count, 90)
        time.sleep(3)
        expect("backups in the folder", len(self.backups()), count)
        expect("nothing unfinished", [it for it in self.files() if it.endswith(".part")], [])

    def stored(self):
        """The ids of the workouts and the names of the plans."""
        database = sqlite3.connect(self.database.pull("stored.db"))
        try:
            ids = {it for (it,) in database.execute("SELECT id FROM workout")}
            plans = {it for (it,) in database.execute("SELECT name FROM plan")}
        finally:
            database.close()
        return ids, plans

    def train(self, workout):
        """A workout that ended just before the app was closed."""
        file = self.database.pull("train.db")
        database = sqlite3.connect(file)
        with database:
            database.execute(WORKOUT, (workout,))
        database.close()
        self.database.push(file)

    def open_backup(self):
        self.tap(r"^More\b")
        self.tap(r"^Backup\b")

    def picked(self):
        self.pick([] if self.is_there() else self.way_to(FOLDER))

    def is_there(self):
        """Newer Androids open the window in the folder that was used last."""
        time.sleep(5)
        words = [words for words, _, _ in self.settled()]
        return any(re.search(OLDER, it) for it in words) and not any(
            re.search(ROOTS, it) for it in words
        )

    def run(self):
        self.make(f"{SHOWN}/{FOLDER}/Older")
        self.make(f"{SHOWN}/{FOLDER}/not ours.txt", "1234567")
        self.start()
        self.turn_on()
        self.after_a_workout()
        self.replace()
        self.new_phone()
        self.password()
        self.key_gone()
        self.new_phone_with_password()
        self.damaged()
        self.expect_no_crash()

    def turn_on(self):
        self.tap(r"^Make my first plan$")
        self.tap(r"^Push, pull, legs")
        self.open_backup()
        self.screen.wait_for(r"no password")
        self.screen.picture("off")
        self.tap(r"^A folder on this phone")
        self.picked()
        self.screen.wait_for(r"^Backed up")
        self.wait_for_backups(1)
        self.screen.picture("on")

    def after_a_workout(self):
        """The app was closed right after it, so the next start backs up."""
        self.train("first")
        self.start()
        self.wait_for_backups(2)
        workouts, plans = self.stored()
        expect("workouts", workouts, {"first"})
        self.plans = plans
        self.workouts = workouts

    def replace(self):
        # With nowhere to go this one is in the app only.
        folder, away = ("/sdcard/Documents/" + FOLDER, "/sdcard/Documents/away")
        shell(f"mv '{folder}' '{away}'")
        self.train("second")
        self.start()
        time.sleep(10)
        self.open_backup()
        self.screen.wait_for(r"didn’t work")
        self.screen.picture("gone")
        shell(f"mv '{away}' '{folder}'")
        before = self.backups()
        expect("backups that are still there", len(before), 2)

        # Coming back to the app would back up the second one by itself.
        self.tap(r"^Get a backup back")
        self.screen.wait_for(USE)
        self.screen.picture("list")
        self.tap(USE)
        self.screen.wait_for(REPLACE)
        self.screen.picture("question")
        self.tap(REPLACE)
        self.screen.wait_for(BACK)
        self.screen.picture("back")
        self.tap(r"^Done$")
        time.sleep(3)
        expect("the state of the backup", self.stored(), ({"first"}, self.plans))
        expect("the backups are untouched", self.backups(), before)
        copies = shell(f"ls {Path(self.database.path).parent}/copies-before-restore").split()
        expect("the way back", len([it for it in copies if it.endswith(".db")]), 1)

    def new_phone(self):
        """Without its data the app knows nothing, and has no right to the
        folder either: as on another phone the folder was copied to."""
        before = self.backups()
        shell(f"pm clear {self.app_id}")
        expect("no right is left", self.rights(), [])
        self.start()
        self.screen.picture("first-start")
        self.tap(r"^I have a backup$")
        self.screen.wait_for(r"^Where are your backups")
        self.tap(r"^Pick the folder$")
        self.picked()
        self.tap(USE)
        self.screen.wait_for(BACK)
        self.screen.picture("new-phone")
        self.tap(r"^Yes, turn backup on$")
        self.wait_for_backups(len(before) + 1)
        expect("everything is back", self.stored(), ({"first"}, self.plans))

    def restart(self):
        shell(f"am force-stop {self.app_id}")
        self.start()

    def fields(self):
        """The middle of each field for text, from top to bottom."""
        for _ in range(20):
            if self.screen.nodes():
                root = ElementTree.fromstring(shell("cat /data/local/tmp/ui.xml"))
                found = []
                for node in root.iter("node"):
                    if node.get("class") == "android.widget.EditText":
                        sides = map(int, re.findall(r"-?\d+", node.get("bounds")))
                        left, top, right, bottom = sides
                        found.append(((left + right) // 2, (top + bottom) // 2))
                if found:
                    return sorted(found, key=lambda it: it[1])
            time.sleep(1)
        self.screen.picture("failed")
        sys.exit("FAILED  no field for text")

    def type(self, text, place=0):
        """In the place of what is in the field."""
        time.sleep(1.5)
        x, y = self.fields()[place]
        shell(f"input tap {x} {y}")
        time.sleep(2)
        shell("input keyevent KEYCODE_MOVE_END; input keyevent " + "KEYCODE_DEL " * 30)
        shell("input text '" + text.replace(" ", "%s") + "'")
        time.sleep(1)
        self.screen.close_keyboard()

    def set_password(self):
        self.type(PASSWORD)
        self.type(PASSWORD, 1)
        self.screen.picture("password")
        self.tap(r"^Set password$")

    def newest(self):
        """What is in the newest backup of the folder."""
        folder = f"{SHOWN}/{FOLDER}"
        names = [it for it in shell(f"ls -t '{folder}'").splitlines() if it.endswith(ENDING)]
        return adb("exec-out", f"cat '{folder}/{names[0]}'", text=False)

    def expect_locked(self):
        """The newest one is, and it holds what is on the phone."""
        content = self.newest()
        _, header, _ = parts(content)
        expect("locked", header["protection"], PROTECTION)
        file = self.database.folder / "unlocked.db"
        file.write_bytes(database_of(content, lambda: PASSWORD))
        database = sqlite3.connect(file)
        ids = {it for (it,) in database.execute("SELECT id FROM workout")}
        database.close()
        expect("opened without the app", ids, self.workouts)
        return header

    def expect_no_secret(self, header):
        """Neither the password nor its key in any file of the app or in the log."""
        from cryptography.hazmat.primitives.kdf.argon2 import Argon2id

        key = Argon2id(
            salt=bytes.fromhex(header["salt"]), length=32, iterations=header["passes"],
            lanes=header["lanes"], memory_cost=header["memory_kib"],
        ).derive(prepared(PASSWORD).encode())
        secrets = [PASSWORD.encode(), key, key.hex().encode(), key.hex().upper().encode(),
                   base64.b64encode(key)[:42]]
        files = shell(f"find /data/data/{self.app_id} -type f").splitlines()
        found = {"the log": adb("exec-out", "logcat -d", text=False)}
        for path in files:
            found[path] = adb("exec-out", f"cat '{path}'", text=False)
        expect("the stored key is there", any("backup_key" in it for it in files), True)
        print(f"    looked into {len(files)} files")
        where = [path for path, content in found.items() if any(it in content for it in secrets)]
        expect("neither password nor key can be read", where, [])

    def password(self):
        before = len(self.backups())
        self.restart()
        self.open_backup()
        self.tap(r"^Password for the backup")
        self.screen.wait_for(r"^Forgotten means gone")
        self.set_password()
        self.screen.wait_for(r"^Backed up")
        self.wait_for_backups(before + 1)
        self.screen.picture("locked")
        self.expect_no_secret(self.expect_locked())

        # The app is ended and does not ask at its next start.
        self.train("third")
        self.workouts = {"first", "third"}
        self.start()
        self.wait_for_backups(before + 2)
        self.expect_locked()

    def key_gone(self):
        """As if Android had lost the key that locks the one of the app."""
        before = self.backups()
        self.train("fourth")
        store = f"/data/data/{self.app_id}/shared_prefs/backup_key.xml"
        text = shell(f"cat {store}")
        changed = re.sub(r"backup-\w", "backup-lost", text, count=1)
        expect("a name to change", changed != text, True)
        file = self.database.folder / "store.xml"
        file.write_text(changed)
        adb("push", str(file), "/data/local/tmp/store")
        shell(f"cat /data/local/tmp/store > {store}")
        self.start()
        self.screen.wait_for(r"^No backups without your password")
        time.sleep(10)
        self.screen.picture("key-gone")
        expect("no backup without the password", self.backups(), before)
        self.tap(r"^Enter password again$")
        self.set_password()
        self.workouts |= {"fourth"}
        self.wait_for_backups(len(before) + 1)
        self.expect_locked()

    def new_phone_with_password(self):
        before = self.backups()
        shell(f"pm clear {self.app_id}")
        self.start()
        self.tap(r"^I have a backup$")
        self.tap(r"^Pick the folder$")
        self.picked()
        self.tap(USE)
        self.screen.wait_for(r"^This backup has a password")
        self.type("three red lamps")
        self.tap(r"^Open$")
        time.sleep(3)
        # Only after the check does the button say this again.
        self.screen.wait_for(r"^Open$")
        self.screen.picture("wrong-password")
        self.type(PASSWORD)
        self.tap(r"^Open$")
        self.screen.wait_for(BACK)
        self.screen.picture("new-phone-password")
        self.tap(r"^Yes, turn backup on$")
        self.wait_for_backups(len(before) + 1)
        self.expect_locked()
        expect("everything is back", self.stored(), (self.workouts, self.plans))

    def damaged(self):
        good = self.database.pull("good.db").read_bytes()
        file = self.database.folder / "damaged.db"
        file.write_bytes(good[:4096] + b"\x55" * (len(good) - 4096))
        self.database.push(file)
        self.start()
        self.screen.wait_for(r"^Your training can’t be opened")
        self.screen.picture("damaged")
        self.tap(r"^Get a backup back$")
        self.tap(USE)
        self.screen.wait_for(r"^Use this backup\?")
        self.tap(USE)
        self.screen.wait_for(BACK)
        expect("everything is back once more", self.stored(), (self.workouts, self.plans))
        kept = f"{Path(self.database.path).parent}/damaged/000001.db"
        content = adb("exec-out", f"cat {kept}", text=False)
        expect("the damaged file is kept", content == file.read_bytes(), True)


def main():
    # So that the lines are in the right order beside those of a failure.
    sys.stdout.reconfigure(line_buffering=True)
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    apk, pictures = sys.argv[1], Path(sys.argv[2])
    pictures.mkdir(parents=True, exist_ok=True)
    api = int(shell("getprop ro.build.version.sdk"))
    before = set(shell("pm list packages").split())
    for attempt in range(3):
        try:
            adb("install", "-r", apk, timeout=100)
            break
        except subprocess.TimeoutExpired:
            # As in check_backup_folder.py.
            if attempt == 2:
                raise
            print("installing takes too long, once more")
    (app_id,) = set(shell("pm list packages").split()) - before
    app_id = app_id.removeprefix("package:")
    print(f"installed {app_id} on API {api}")
    become_root(adb)
    shell("logcat -c; true")
    check = PagesCheck(app_id, api, pictures)
    try:
        check.run()
    except BaseException:
        try:
            check.screen.picture("last")
            words = [words for words, _, _ in check.screen.nodes() if words]
            print("on the screen:\n" + "\n".join(words))
            print("\n".join(shell("logcat -d *:W").splitlines()[-60:]))
        except (subprocess.SubprocessError, OSError) as error:
            print(f"no picture: {error}")
        print_app_log(app_id)
        raise
    print("PASSED")


if __name__ == "__main__":
    main()
