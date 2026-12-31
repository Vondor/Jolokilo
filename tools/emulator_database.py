# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The database on a real Android, called by check_on_emulator.py.

The tests in test/data/ run with a new SQLite on a computer. Android brings its
own, on Android 7 one from 2015, and deletes a file it finds damaged. So this
puts the database of the finished app into the states that matter and looks at
the file after the next start. Needs an emulator that allows `adb root`.
"""

import hashlib
import json
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
from pathlib import Path

EXERCISE_LIST = Path(__file__).resolve().parent.parent / "assets/exercises/exercises.json"
LAYOUT_VERSION = 2
APPLICATION_ID = 0x4A4F4C4F

# Leaves a file in the state it has when the phone goes off inside a write.
STOPPED_WRITE = """
import os, sqlite3, sys
database = sqlite3.connect(sys.argv[1], isolation_level=None)
database.execute("PRAGMA cache_size = 5")
database.execute("BEGIN IMMEDIATE")
database.executemany(
    "INSERT INTO setting VALUES (?, ?)", ((f"half {i}", "x" * 1000) for i in range(3000))
)
os._exit(9)
"""


def become_root(adb):
    """adb starts again on the phone for this, and often fails while it does."""
    for _ in range(20):
        try:
            adb("root", timeout=20)
            adb("wait-for-device", timeout=20)
            if adb("shell", "id -u", timeout=20).strip() == "0":
                return
        except subprocess.SubprocessError:
            pass
        time.sleep(3)
    sys.exit("FAILED  adb does not become root")


def difference(before, after):
    """Where two files differ, for the log of a failure."""
    pairs = zip(before, after)
    places = [i for i, (old, new) in enumerate(pairs) if old != new]
    first = f", first at byte {places[0]}" if places else ""
    return f"{len(before)} bytes before, {len(after)} after, {len(places)} differ{first}"


class DatabaseCheck:
    def __init__(self, adb, app_id, start):
        """`start` starts the app and waits until it shows something."""
        self.adb = adb
        self.app_id = app_id
        self.start = start
        self.path = f"/data/data/{app_id}/databases/jolokilo.db"
        self.folder = Path(tempfile.mkdtemp())

    def shell(self, command):
        return self.adb("shell", command)

    def clear_log(self):
        """Android 7 sometimes refuses this while something else writes."""
        for attempt in range(5):
            try:
                self.shell("logcat -c")
                return
            except subprocess.CalledProcessError:
                if attempt == 4:
                    raise
                time.sleep(1)

    def pull(self, name):
        """The stopped app's file as a file here."""
        self.shell(f"am force-stop {self.app_id}")
        file = self.folder / name
        # What arrives here must be what lies there. Otherwise a copy that broke
        # on the way would look like a file that the app has changed.
        for _ in range(5):
            there = self.shell(f"md5sum {self.path}").split()[0]
            data = self.adb("exec-out", f"cat {self.path}", text=False)
            if hashlib.md5(data).hexdigest() == there:
                file.write_bytes(data)
                return file
            print(f"{name}: {len(data)} bytes arrived, not what the phone has; once more")
        sys.exit(f"FAILED  {name} does not arrive as it lies on the phone")

    def push(self, file, suffix=""):
        target = self.path + suffix
        self.adb("push", str(file), "/data/local/tmp/pushed")
        # Writing into the file keeps its owner; a new one gets the same.
        self.shell(
            f"cat /data/local/tmp/pushed > {target} && "
            f"chown $(stat -c %u:%g {self.path}) {target} && restorecon {target} && "
            "rm /data/local/tmp/pushed"
        )

    def files(self):
        return sorted(self.shell(f"ls $(dirname {self.path})").split())

    def problems(self):
        """Kinds of the problems the app has logged since the log was cleared."""
        log = self.shell("logcat -d")
        return [line.split("Database problem: ")[1].strip()
                for line in log.splitlines() if "Database problem: " in line]

    def expect_healthy(self, file, what):
        database = sqlite3.connect(file)

        def value(sql):
            return database.execute(sql).fetchone()[0]

        found = (
            value("PRAGMA quick_check"),
            value("PRAGMA user_version"),
            value("PRAGMA application_id"),
            value("SELECT count(*) FROM setting WHERE key <> 'exercise_list_version'"),
        )
        exercises = value("SELECT count(*) FROM exercise")
        tables = value("SELECT count(*) FROM sqlite_master WHERE type = 'table'")
        print(f"{what}: {found}, {tables} tables, {exercises} exercises, files {self.files()}")
        database.close()
        if found != ("ok", LAYOUT_VERSION, APPLICATION_ID, 1) or tables < 20:
            sys.exit(f"FAILED  {what}: the database is not as expected")
        listed = json.loads(EXERCISE_LIST.read_text(encoding="utf-8"))["exercises"]
        if exercises != len(listed):
            sys.exit(f"FAILED  {what}: the list has {len(listed)} exercises")

    def expect_refused(self, file, problem):
        """The app says why, and the file stays as it is."""
        self.push(file)
        self.clear_log()
        self.start()
        end = time.monotonic() + 30
        while not self.problems() and time.monotonic() < end:
            time.sleep(1)
        said = self.problems()
        after = self.pull("after.db").read_bytes()
        print(f"{problem}: the app says {said}, files {self.files()}")
        if said != [problem]:
            sys.exit(f"FAILED  the app does not say that the file is {problem}")
        before = file.read_bytes()
        if after != before:
            print(difference(before, after))
            sys.exit(f"FAILED  the app changed a file that is {problem}")

    def run(self):
        become_root(self.adb)
        if self.problems():
            sys.exit(f"FAILED  the app could not open its database: {self.problems()}")

        good = self.pull("good.db")
        with sqlite3.connect(good) as database:
            database.execute("""INSERT INTO setting VALUES ('kept', '"ä"')""")
        database.close()
        self.push(good)
        self.start()
        self.expect_healthy(self.pull("again.db"), "opened again")

        half = self.folder / "half.db"
        shutil.copy(good, half)
        subprocess.run([sys.executable, "-c", STOPPED_WRITE, str(half)], check=False)
        journal = Path(f"{half}-journal")
        if half.stat().st_size < good.stat().st_size + 1_000_000 or not journal.stat().st_size:
            sys.exit("FAILED  the half written file could not be made")
        self.push(half)
        self.push(journal, "-journal")
        self.start()
        self.expect_healthy(self.pull("undone.db"), "after a write that was cut off")
        if self.problems():
            sys.exit(f"FAILED  the app says {self.problems()}")

        newer = self.folder / "newer.db"
        shutil.copy(good, newer)
        with sqlite3.connect(newer) as database:
            database.execute(f"PRAGMA user_version = {LAYOUT_VERSION + 1}")
        database.close()
        self.expect_refused(newer, "newer")

        damaged = self.folder / "damaged.db"
        pages = good.read_bytes()
        damaged.write_bytes(pages[:4096] + b"\x55" * (len(pages) - 4096))
        self.expect_refused(damaged, "damaged")

        self.push(good)
        self.clear_log()
        self.start()
        self.expect_healthy(self.pull("last.db"), "put back by hand")
        if self.problems():
            sys.exit(f"FAILED  the app says {self.problems()}")
