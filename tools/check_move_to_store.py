#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The training moves from "Jolokilo Test" to the app from the store.

    python3 tools/check_move_to_store.py test.apk store.apk screenshots/ [--all]

Goes the way of docs/TEST_BUILD.md on a running emulator, with two apps that
have different ids and keys: weeks of made-up training in the test build, a
backup into a new folder, the store version beside it, the backup back into
that one. Then every row of both databases is compared, the test build is
removed, and the store version has to go on alone. With --all it also compares
what the pages say, and lets both go on with the same folder for a while. That
takes four minutes more, so CI leaves it out: tests of the app look at the same
in test/data/backup/backups_test.dart. Needs an emulator that allows `adb root`.
"""

import json
import re
import subprocess
import sys
import time
from pathlib import Path

import made_up_training
from check_backup_folder import adb, expect, fail, shell
from check_backup_pages import BACK, USE, PagesCheck
from check_on_emulator import install, print_app_log, wait_for
from emulator_database import become_root

TEST = "io.github.vondor.jolokilo.test"
STORE = "de.serpentsoftware.jolokilo"
FOLDER = "Jolokilo"
ELSEWHERE = r"From another phone, or from before"
# So many of its own the app keeps, `Backups.kept`.
KEPT = 10
# Of Android's window.
NEW_FOLDER = r"(?i)^(create )?new folder$"


def series(name):
    """By its name, whose backup it is and which number it has there."""
    whose, number = re.search(r"-([0-9a-f]{8})-(\d+)\.jolokilo$", name).groups()
    return whose, int(number)


def workouts(text):
    return [int(it) for it in re.findall(r"(\d+) workouts", text)]


class AppCheck(PagesCheck):
    """One of the two apps, and the folder both use."""

    def __init__(self, app_id, api, pictures, name):
        super().__init__(app_id, api, pictures)
        self.screen.pictures = pictures / f"api{api}-{name}"

    def files(self):
        return super().files(f"../{FOLDER}")

    def start_anew(self):
        shell(f"am force-stop {self.app_id}")
        self.start()

    def says(self, pattern=r"\S"):
        return [it for it, _, _ in self.settled() if re.search(pattern, it)]

    def snapshot(self):
        return made_up_training.everything(self.database.pull("now.db"))

    def picked(self):
        self.pick([self.storage(), rf"^{FOLDER}$"], inside=rf"^(Files in {FOLDER}|Older)$")

    def make_folder(self):
        """As the page says: make a new one, open it, the button at the bottom."""
        self.walk([self.storage()], inside=r"^(Android|Download)$")
        self.screen.picture("window-storage")
        if not self.says(NEW_FOLDER):
            self.screen.tap(r"^More options$")
        self.screen.tap(NEW_FOLDER)
        time.sleep(2)
        shell(f"input text {FOLDER}")
        self.screen.wait_for(rf"^{FOLDER}$")
        self.screen.picture("window-name")
        self.screen.tap(r"(?i)^ok$")
        time.sleep(2)
        print(f"    after its name: {self.says()}")
        self.take()

    def fill(self):
        self.start()
        self.tap(r"^Make my first plan$")
        self.tap(r"^Push, pull, legs")
        self.screen.wait_for(r"^Start workout$")
        file = self.database.pull("filled.db")
        made_up_training.fill(file, int(shell("date +%s")) * 1000)
        self.database.push(file)

    def pages(self):
        """What the history and a plan say."""
        self.start_anew()
        self.tap(r"^Past workouts\n")
        self.screen.wait_for(r"^Past workouts$")
        history = self.says()
        self.screen.picture("history")
        shell("input keyevent KEYCODE_BACK")
        self.tap(r"^Plans and folders$")
        self.tap(r"^Push\n")
        self.screen.wait_for(r"^Start workout$")
        plan = self.says()
        self.screen.picture("plan")
        return history + plan

    def own(self, whose):
        """The numbers of the backups of one app."""
        return sorted(number for it, number in map(series, self.backups()) if it == whose)

    def header(self, whose):
        """What the newest backup of one app says about itself in its second line."""
        name = max(self.backups(), key=lambda it: (series(it)[0] == whose, series(it)[1]))
        return json.loads(shell(f"head -n 2 '/data/media/0/{FOLDER}/{name}' | tail -n 1"))

    def back_up_now(self, times):
        self.start_anew()
        self.open_backup()
        x, y = self.screen.wait_for(r"^Back up now$")
        made = set(self.backups())
        wanted = len(made) + times
        end = time.monotonic() + 120
        # The button stays where it is, and does nothing while a backup runs.
        while len(made) < wanted and time.monotonic() < end:
            shell(f"input tap {x} {y}")
            time.sleep(0.5)
            made |= self.backups().keys()
        expect("backups made", len(made), wanted)

    def offered(self):
        """The rows of the list, and what the app would take without a tap on
        one of them."""
        self.start_anew()
        self.open_backup()
        self.tap(r"^Get a backup back")
        self.screen.wait_for(USE)
        rows = self.says(r"\d+ workouts")
        self.screen.picture("list")
        self.tap(USE)
        self.screen.wait_for(r"^Replace everything in the app\?")
        question = "\n".join(self.says(r"In the backup"))
        self.screen.picture("question")
        self.tap(r"^No, leave it as it is$")
        print(f"    {rows}\n    {question!r}")
        return rows, question

    def turn_off(self):
        self.start_anew()
        self.open_backup()
        self.tap(r"^Turn backup off\n")
        self.screen.wait_for(r"^Turn backup off\?")
        self.screen.picture("turn-off")
        self.tap(r"^Turn backup off$")
        self.screen.wait_for(r"^A folder on this phone")
        expect("the right to the folder is given back", self.rights(), [])


class MoveCheck:
    def __init__(self, api, pictures, store_apk, is_all):
        self.test = AppCheck(TEST, api, pictures, "test")
        self.store = AppCheck(STORE, api, pictures, "store")
        self.store_apk = store_apk
        self.is_all = is_all

    def run(self):
        started = time.monotonic()
        parts = [self.move_out, self.move_in, self.same_folder, self.alone]
        for part in parts if self.is_all else [self.move_out, self.move_in, self.alone]:
            part()
            print(f"--- {part.__name__}: done after {time.monotonic() - started:.0f} s")
        self.store.expect_no_crash()

    def move_out(self):
        test = self.test
        # The way to the folder with the backups goes through one, and the window
        # has to show something. Android 7 makes them only when they are needed.
        shell("mkdir -p /sdcard/Documents /sdcard/Download")
        test.fill()
        if self.is_all:
            self.pages = test.pages()
        test.start_anew()
        test.open_backup()
        test.tap(r"^A folder on this phone")
        test.make_folder()
        test.screen.wait_for(r"^Backed up")
        test.wait_for_backups(1)
        test.screen.picture("on")
        ((self.of_test, _),) = map(series, test.backups())
        self.training = test.snapshot()
        empty = [table for table, rows in self.training.items() if not rows]
        expect("the only table without rows", empty, ["running_rest"])

    def move_in(self):
        store = self.store
        install(self.store_apk)
        installed = shell("pm list packages").split()
        expect("both apps", {f"package:{TEST}", f"package:{STORE}"} <= set(installed), True)
        if store.api < 30:
            # The window shows no files there.
            store.make(f"/data/media/0/{FOLDER}/Older")
        store.start()
        store.tap(r"^I have a backup$")
        store.tap(r"^A folder on this phone")
        store.picked()
        store.screen.wait_for(USE)
        store.screen.picture("found")
        store.tap(USE)
        store.screen.wait_for(BACK)
        store.screen.picture("back")
        store.tap(r"^Yes, turn backup on$")
        # Only then it has stored that everything is backed up. Ended before that,
        # it would make one more at the next start.
        store.open_backup()
        store.screen.wait_for(r"^Backed up")
        store.wait_for_backups(2)
        (self.of_store,) = {it for it, _ in map(series, store.backups())} - {self.of_test}
        self.expect_training("everything has moved")
        if self.is_all:
            expect("the pages say the same", store.pages(), self.pages)

    def expect_training(self, what):
        stored = self.store.snapshot()
        problems = list(
            made_up_training.differences(
                made_up_training.training(self.training), made_up_training.training(stored)
            )
        )
        if problems:
            print("\n".join(problems[:20]))
            fail(f"{what}: {len(problems)} differences between the two databases")
        print(f"ok  {what}: { {table: len(rows) for table, rows in stored.items()} }")
        runs_on = made_up_training.bin_goes_on(
            made_up_training.in_the_bin(self.training), made_up_training.in_the_bin(stored)
        )
        expect("the time in the bin runs on", runs_on, True)

    def same_folder(self):
        test, store = self.test, self.store
        test.train("later in the test build")
        test.start()
        test.wait_for_backups(3)
        rows, question = store.offered()
        expect(
            "only those of the test build say so",
            [bool(re.search(ELSEWHERE, it)) for it in rows],
            [True, False, True],
        )
        # Of the newest it would be one workout more than there are in the app.
        own = workouts(rows[1])[0]
        expect("the newest one is not its own", workouts(rows[0]), [own + 1])
        expect("its own one is offered", workouts(question), [own, own])

        store.back_up_now(KEPT)
        last_ten = list(range(2, KEPT + 2))
        wait_for("only the last ten of its own", lambda: store.own(self.of_store) == last_ten)
        expect("and all of the test build", store.own(self.of_test), [1, 2])

    def alone(self):
        test, store = self.test, self.store
        before = test.backups()
        test.turn_off()
        adb("uninstall", TEST)
        expect("the test build is gone", f"package:{TEST}" in shell("pm list packages").split(),
               False)
        expect("the backups are still there", store.backups(), before)
        self.expect_training("everything is still there")
        store.start()
        store.screen.wait_for(r"^Past workouts\n")
        store.screen.picture("alone")
        expect("nothing new, no new backup", store.backups(), before)

        stored = len(store.stored()[0])
        counted = store.header(self.of_store)["workouts"]
        store.train("the first one without the test build")
        number = max(store.own(self.of_store)) + 1
        store.start()
        wait_for("its backup", lambda: number in store.own(self.of_store), 90)
        expect("the workouts now", len(store.stored()[0]), stored + 1)
        expect("the new one is in it", store.header(self.of_store)["workouts"], counted + 1)


def main():
    # So that the lines are in the right order beside those of a failure.
    sys.stdout.reconfigure(line_buffering=True)
    is_all = sys.argv[4:] == ["--all"]
    if len(sys.argv) != 4 + is_all:
        sys.exit(__doc__)
    test_apk, store_apk, pictures = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    pictures.mkdir(parents=True, exist_ok=True)
    install(test_apk)
    become_root(adb)
    shell("logcat -c; true")
    api = int(shell("getprop ro.build.version.sdk"))
    check = MoveCheck(api, pictures, store_apk, is_all)
    try:
        check.run()
    except BaseException:
        try:
            check.store.screen.picture("last")
            words = [words for words, _, _ in check.store.screen.nodes() if words]
            print("on the screen:\n" + "\n".join(words))
        except (subprocess.SubprocessError, OSError) as error:
            print(f"no picture: {error}")
        for app_id in (TEST, STORE):
            print_app_log(app_id)
        raise
    print("PASSED")


if __name__ == "__main__":
    main()
