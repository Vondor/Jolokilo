#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A folder on the phone for backups, and the key for them, on a running emulator.

    python3 tools/check_backup_folder.py app-release.apk screenshots/

The APK holds the app's real Android part and test/platform/backup/
app_on_a_phone.dart instead of the pages. Android's own window for folders is
used as a person would, by looking for words on the screen. Everything after
that is asked for through files in the app's cache, and looked at in the folder
with adb. The key is in Android's Keystore, which only a real Android has.
Restarts the phone twice. Needs an emulator that allows `adb root`.
"""

import base64
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import check_on_emulator
from check_on_emulator import install, is_shown, print_app_log, wait_for
from emulator_database import become_root
from emulator_save import SaveCheck

FOLDER = "Gym copies"
SHOWN = "/data/media/0/Documents"
ROOTS = r"(?i)^show roots$"
USE = r"(?i)^(select|use this folder|allow access to .*)$"
ALLOW = r"(?i)^allow$"
# A folder that lies in every folder that is chosen here.
OLDER = r"^Older$"


def adb(*arguments, **options):
    """Again if the way to the phone broke off, as it does for a moment after
    `adb root` and a restart: then adb itself ends with 255."""
    for attempt in range(5):
        try:
            return check_on_emulator.adb(*arguments, **options)
        except subprocess.CalledProcessError as error:
            if error.returncode != 255 or attempt == 4:
                print(f"{error}: {error.stderr}")
                raise
            print(f"adb once more: {error.stderr}")
            time.sleep(3)


def shell(command, **options):
    return adb("shell", command, **options)


def fail(text):
    sys.exit(f"FAILED  {text}")


def page_state(dump, app_id):
    """What `dumpsys activity activities` says about the app's page: its state,
    and whether Android has what the page wants to know when it comes back."""
    for page in re.split(r"(?m)^\s*\* Hist\b", dump)[1:]:
        if f" {app_id}/" in page.splitlines()[0]:
            state = re.search(r"\bstate=(\w+)", page)
            kept = re.search(r"\bm?[hH]aveState=(\w+)", page)
            return (state and state[1], bool(kept) and kept[1] == "true")
    return (None, False)


def not_responding(windows):
    """Whom `dumpsys window` shows Android's question about, whether to wait
    for a program that does not answer. None if it is not in front."""
    found = re.search(r"mCurrentFocus=.*Application Not Responding: ([\w.:]+)", windows)
    return found and found[1]


def expect(what, found, wanted):
    if found != wanted:
        fail(f"{what}: expected {wanted!r}, found {found!r}")
    print(f"ok  {what}")


class Screen(SaveCheck):
    """After a restart Android itself is sometimes too busy to answer, and then
    asks about that, over everything else. A person would tap "Wait". If it asks
    about the app, the check has failed."""

    def nodes(self):
        self.go_on_waiting()
        return super().nodes()

    def is_in_front(self, package):
        self.go_on_waiting()
        return is_shown(package)

    def go_on_waiting(self):
        who = not_responding(self.shell("dumpsys window"))
        if who is None:
            return
        self.picture("not-responding")
        if who.split(":")[0] == self.app_id:
            fail("the app does not respond")
        print(f"    {who!r} of Android does not respond, waiting for it")
        for words, (x, y), _ in super().nodes():
            if re.search(r"(?i)^wait$", words):
                self.shell(f"input tap {x} {y}")
                time.sleep(2)
                return


class FolderCheck:
    def __init__(self, app_id, api, pictures):
        self.app_id = app_id
        self.api = api
        self.cache = f"/data/data/{app_id}/cache"
        self.count = 0
        self.local = Path(tempfile.mkdtemp()) / "source"
        self.screen = Screen(adb, app_id, self.start, None, pictures / f"api{api}-folder")

    # The app.

    def start(self):
        shell(f"monkey -p {self.app_id} -c android.intent.category.LAUNCHER 1")
        wait_for("the app starts", lambda: self.screen.is_in_front(self.app_id))
        self.ask("name")

    def restart(self):
        shell(f"am force-stop {self.app_id}")
        self.start()

    def send(self, do, **more):
        """Asks the app and does not wait; gives the number of the question."""
        self.count += 1
        number = f"answer{self.count}"
        text = json.dumps({"id": number, "do": do, **more})
        temporary = f"{self.cache}/question.new"
        end = time.monotonic() + 60
        while shell(f"ls -d {self.cache} 2>/dev/null; true").strip() != self.cache:
            if time.monotonic() > end:
                fail("the app has no cache")
            time.sleep(0.5)
        shell(f"printf %s {shlex.quote(text)} > {temporary}")
        self.hand_over(temporary)
        # adb can break off after the file was moved, and is then asked again.
        shell(f"[ ! -e {temporary} ] || mv {temporary} {self.cache}/question.json")
        return number

    def hand_over(self, path):
        """A file made by root as one of the app."""
        shell(
            f"chown $(stat -c %u:%g /data/data/{self.app_id}) {shlex.quote(path)} && "
            f"restorecon {shlex.quote(path)}"
        )

    def answer(self, number, seconds=90):
        path = f"{self.cache}/{number}.json"
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            text = shell(f"cat {path} 2>/dev/null; true")
            if text.strip():
                return json.loads(text)
            time.sleep(0.2)
        self.screen.picture("no-answer")
        fail(f"the app gives no {number}")

    def ask(self, do, **more):
        return self.answer(self.send(do, **more))

    def expect_value(self, what, wanted, do, **more):
        answer = self.ask(do, **more)
        if answer["problem"]:
            fail(f"{what}: {answer}")
        expect(what, answer["value"], wanted)
        return answer

    def expect_problem(self, what, wanted, do, **more):
        answer = self.ask(do, **more)
        print(f"    {answer['detail']}")
        expect(what, answer["problem"], wanted)

    def source(self, size):
        """A file of the app with `size` bytes that nothing can guess."""
        path = f"{self.cache}/source"
        # Made here, because Android 7 has no `head -c`.
        self.local.write_bytes(os.urandom(size))
        adb("push", str(self.local), path, timeout=300)
        self.hand_over(path)
        return path

    # The folder.

    def files(self, folder=FOLDER):
        """Name and sum of everything in the folder, seen without the app.

        The app may rename a finished backup between the listing and the sum.
        Then the sum fails, and only a new look says what is there."""
        found = {}
        path = shlex.quote(f"{SHOWN}/{folder}")
        look = f"cd {path} && find . -type f -exec md5sum {{}} +"
        for more in (2, 1, 0):
            try:
                seen = shell(look)
                break
            except subprocess.CalledProcessError:
                if not more:
                    raise
                time.sleep(1)
        for line in seen.splitlines():
            total, name = line.split(None, 1)
            found[name.removeprefix("./")] = total
        return found

    def sum(self, path):
        return shell(f"md5sum {shlex.quote(path)}").split()[0]

    def make(self, path, text=None):
        """Something in the phone's storage that is not from the app."""
        shown = shlex.quote(path.replace("/data/media/0", "/sdcard", 1))
        shell(f"mkdir -p {shown}" if text is None else f"printf %s {text} > {shown}")

    # Android's window.

    def pick(self, steps, inside=OLDER):
        """Goes from the list of storages through `steps` and takes the folder
        that is open then, once it shows `inside`."""
        self.walk(steps, inside)
        self.take()

    def walk(self, steps, inside):
        time.sleep(4)
        nodes = [words for words, _, _ in self.screen.nodes()]
        if any(re.search(ROOTS, words) for words in nodes):
            self.screen.tap(ROOTS)
            time.sleep(2)
        for step, following in zip(steps, [*steps[1:], inside]):
            self.go(step, following)

    def take(self):
        """Takes the folder that is open in the window."""
        self.screen.picture("window")
        self.screen.tap(USE)
        # From here on, because the way through the folders takes a slow phone
        # more than a minute. Android 11 and later ask once more.
        deadline = time.monotonic() + 120
        while time.monotonic() < deadline:
            time.sleep(2)
            nodes = self.screen.nodes()
            if any(re.search(ALLOW, words) for words, _, _ in nodes):
                self.screen.tap(ALLOW)
            elif nodes and self.screen.is_in_front(self.app_id):
                return
        self.screen.picture("failed")
        print("\n".join(words for words, _, _ in nodes if words))
        fail(f"the app does not come back after Android's window: {self.focus()}")

    def focus(self):
        """The window that is in front."""
        return " ".join(re.findall(r"mCurrentFocus=.*", shell("dumpsys window")))

    def end_behind_the_window(self):
        """Ends the app as Android does when it needs the memory. Android does
        that only to a page it has stopped, whose state it has. On a slow phone
        this comes many seconds after the window. A page that is ended before
        is forgotten ("app died, no saved state"), and then no app comes back."""
        end = time.monotonic() + 90
        while True:
            dump = shell("dumpsys activity activities")
            found = page_state(dump, self.app_id)
            if found == ("STOPPED", True):
                break
            if time.monotonic() > end:
                print(dump)
                fail(f"Android does not stop the page behind the window: {found}")
            time.sleep(1)
        shell(f"kill -9 $(pidof {self.app_id})")

    def settled(self):
        """The screen once it does not move any more."""
        nodes = self.screen.nodes()
        for _ in range(10):
            time.sleep(1)
            again = self.screen.nodes()
            if again and again == nodes:
                break
            nodes = again
        return nodes

    def finger(self, x, y):
        """The list of folders in Android 7 only takes a tap that says it comes
        from a finger, and that of `input` does not say so there. That of the
        emulator goes through its touch screen."""
        if self.api >= 26:
            shell(f"input tap {x} {y}")
            return
        for is_down in (1, 0):
            adb("emu", "event", "mouse", str(x), str(y), "0", str(is_down))
            time.sleep(0.1)

    def go(self, step, following):
        """Opens the folder `step`. The window ignores a tap while it moves, so
        this taps until `following` is there and the list of storages is gone,
        which can still lie over it."""
        self.screen.wait_for(step)
        for _ in range(6):
            # The last one: the title behind the list of storages can be the same.
            found = [middle for words, middle, _ in self.settled() if re.search(step, words)]
            if found:
                self.finger(*found[-1])
            time.sleep(1)
            after = self.settled()
            words = [words for words, _, _ in after if words]
            print(f"    after {step}: {words}")
            if "Open from" not in words and any(re.search(following, it) for it in words):
                return
        self.screen.picture("failed")
        print(shell("getevent -lp"))
        fail(f"Android's window does not go to {step}")

    def storage(self):
        """The phone's storage has the name of the phone."""
        phone = shell("settings get global device_name").strip()
        return rf"^({re.escape(phone)}|Internal storage)$"

    def way_to(self, folder):
        return [self.storage(), r"^Documents$", rf"^{re.escape(folder)}$"]

    def rights(self):
        """The lasting rights Android holds for the app."""
        text = shell("dumpsys activity permissions")
        parts = re.split(r"(?=UriPermission\{)", text)
        mine = [it for it in parts if f"targetPkg={self.app_id}" in it]
        return [it for it in mine if re.search(r"persisted=0x[1-9]", it)]

    def restart_phone(self, before=None):
        self.expect_no_crash()
        # Android writes a new right down only 10 seconds later. A phone that
        # goes off before that forgets it, and the app says "gone".
        time.sleep(15)
        old = shell("cat /proc/sys/kernel/random/boot_id")
        print(shell("ls -l /data/system/urigrants.xml").strip())
        if before:
            shell(f"am force-stop {self.app_id}")
            shell(before)
        shell("sync")
        adb("reboot")
        end = time.monotonic() + 300
        while time.monotonic() < end:
            time.sleep(3)
            try:
                direct = check_on_emulator.adb
                new = direct("shell", "cat /proc/sys/kernel/random/boot_id", timeout=10)
                is_up = direct("shell", "getprop sys.boot_completed", timeout=10).strip() == "1"
            except subprocess.SubprocessError:
                continue
            if new != old and is_up:
                break
        else:
            fail("the phone does not start again")
        become_root(adb)
        # Android is still busy with itself for a while.
        time.sleep(20)
        shell("input keyevent 82")
        self.start()

    def expect_no_crash(self):
        crashes = [
            line
            for line in shell("logcat -d").splitlines()
            if re.search(rf"E/flutter|E flutter|ANR in {re.escape(self.app_id)}", line)
            or f"Process: {self.app_id}" in line
        ]
        if crashes:
            print("\n".join(crashes[:20]))
            fail("the log shows a crash or an error")

    # The checks.

    def run(self):
        self.start()
        self.key()
        self.window()
        self.files_in_the_folder()
        self.big_file()
        self.ended_while_writing()
        self.no_room()
        self.folder_gone()
        self.card()
        self.expect_value("a key for after the restart", None, "write key", name="lasts")
        self.restart_phone()
        self.expect_value("the key after a restart of the phone", "lasts", "read key")
        self.expect_value("chosen after a restart of the phone", FOLDER, "name")
        self.write_and_look("after the restart.zip")
        self.folder_to_look_into()
        self.another_folder()
        self.right_taken_away()
        self.expect_no_crash()

    def key(self):
        """What the app stores for the backups with a password."""
        # Letters and signs whose two forms are different.
        self.expect_value(
            "signs of two parts become one",
            [ord(it) for it in "üżÅ가 ﬁ"], "composed", name="u\u0308z\u0307A\u030a\u1100\u1161 ﬁ",
        )
        self.expect_value("no key at first", None, "read key")
        self.expect_value("nothing to clear", None, "clear key")
        secret = "a secret of the check"
        self.expect_value("key stored", None, "write key", name=secret)
        self.expect_value("read", secret, "read key")
        self.restart()
        self.expect_value("read after the app was ended", secret, "read key")

        store = f"/data/data/{self.app_id}/shared_prefs/backup_key.xml"
        text = shell(f"cat {store}")
        for form in (secret, secret.encode().hex(), base64.b64encode(secret.encode()).decode()):
            expect("nobody can read it in the file", form[:20] in text, False)

        self.expect_value("another one", None, "write key", name="x" * 5000)
        self.expect_value("read", "x" * 5000, "read key")
        self.expect_value("two at once", None, "write two keys", name="second")
        self.expect_value("the last one counts", "second", "read key")

        # As if the phone had lost its own key, or the file is no longer whole.
        good = shell(f"cat {store}")
        for what, old, new in [
            ("the phone's key is gone", r"backup-\w", "backup-lost"),
            ("the stored one was changed", r'("locked">.)..', r"\1AA"),
            ("a part of it is missing", r'<string name="nonce">[^<]*</string>', ""),
        ]:
            changed = re.sub(old, new, good, count=1)
            if changed == good:
                fail(f"nothing to change: {good}")
            self.replace_store(store, changed)
            self.expect_problem(what, "key store", "read key")
            self.expect_problem("and still so", "key store", "read key")
        self.replace_store(store, good)
        self.expect_value("nothing was deleted", "second", "read key")
        self.replace_store(store, re.sub(r"backup-\w", "backup-lost", good, count=1))
        self.expect_value("a new one helps", None, "write key", name="new")
        self.expect_value("read", "new", "read key")

        # The sign-in to a Nextcloud lies beside it, and neither touches the other.
        self.expect_value("no sign-in at first", None, "read sign-in")
        self.expect_value("sign-in stored", None, "write sign-in", name=secret)
        self.expect_value("the key is still there", "new", "read key")
        self.expect_value("another key", None, "write key", name="newer")
        self.expect_value("the sign-in is still there", secret, "read sign-in")
        text = shell(f"cat {store.replace('backup_key', 'nextcloud_sign_in')}")
        for form in (secret, base64.b64encode(secret.encode()).decode()):
            expect("nobody can read it in the file", form[:20] in text, False)
        self.expect_value("the key is cleared", None, "clear key")
        self.expect_value("no key", None, "read key")
        self.expect_value("the sign-in stays", secret, "read sign-in")
        self.expect_value("sign-in cleared", None, "clear sign-in")
        self.expect_value("no sign-in", None, "read sign-in")
        self.expect_value("only https is opened", False, "open page", name="http://localhost")

    def replace_store(self, store, text):
        """Android keeps what is in the file, so the app is ended first."""
        shell(f"am force-stop {self.app_id}")
        self.local.write_text(text)
        adb("push", str(self.local), "/data/local/tmp/store")
        # Into the file that is there: it keeps its owner.
        shell(f"cat /data/local/tmp/store > {store}")
        self.start()

    def window(self):
        self.expect_value("no folder at first", None, "name")
        self.expect_problem("no folder, no list", "gone", "list")
        self.expect_problem(
            "no folder, no file", "gone", "write", name="a", path=self.source(10)
        )

        window = next(
            line.removeprefix("package:")
            for line in shell("pm list packages documentsui").split()
        )
        shell(f"pm disable {window}")
        try:
            self.expect_value("a phone without the window", "noWindow", "choose")
        finally:
            shell(f"pm enable {window}")
        time.sleep(3)

        number = self.send("choose")
        wait_for("the window opens", lambda: self.screen.is_in_front(window), 30)
        time.sleep(3)
        for _ in range(6):
            shell("input keyevent KEYCODE_BACK")
            time.sleep(2)
            if self.screen.is_in_front(self.app_id):
                break
        expect("window closed", self.answer(number)["value"], "cancelled")
        self.expect_value("still no folder", None, "name")

        self.make(f"{SHOWN}/{FOLDER}/Older")
        self.make(f"{SHOWN}/{FOLDER}/not ours.txt", "1234567")
        number = self.send("choose twice")
        self.pick(self.way_to(FOLDER))
        expect("folder chosen", self.answer(number)["value"], ["chosen", "chosen"])
        self.screen.picture("chosen")
        self.expect_value("its name", FOLDER, "name")
        expect("lasting rights", len(self.rights()), 1)

    def write_and_look(self, name, size=100_000):
        source = self.source(size)
        before = self.files()
        answer = self.expect_value(f"{name}: written", None, "write", name=name, path=source)
        expect(f"{name}: whole, and nothing else", self.files(),
               before | {name: self.sum(source)})
        return answer

    def files_in_the_folder(self):
        self.expect_value(
            "the list has the file of somebody else and no folder",
            {"not ours.txt": 7}, "list",
        )
        name = "Jolokilo 2026-12-30 Übung ł.zip"
        self.write_and_look(name, 3_000_001)
        self.write_and_look("empty.zip", 0)
        whole = self.files()
        self.expect_value(
            "list", {"not ours.txt": 7, name: 3_000_001, "empty.zip": 0}, "list"
        )

        back = f"{self.cache}/back"
        self.expect_value("read", None, "read", name=name, path=back)
        expect("read back the same", self.sum(back), whole[name])
        self.expect_value("read over it", None, "read", name="not ours.txt", path=back)
        expect("the last one", self.sum(back), whole["not ours.txt"])

        source = self.source(5000)
        for taken in [name, name.upper(), "not ours.txt", "NOT OURS.TXT", "Older"]:
            self.expect_problem(f"{taken!r} is taken", "failed", "write", name=taken, path=source)
        for bad in ["a/b.zip", "../b.zip", "x" * 300, ""]:
            self.expect_problem(
                f"{bad[:20]!r} is no name", "failed", "write", name=bad, path=source
            )
        self.expect_problem(
            "nothing to copy", "failed", "write", name="b.zip", path=f"{self.cache}/none"
        )
        self.expect_problem("no such file", "noSuchFile", "read", name="b.zip", path=back)
        self.expect_problem(
            "nowhere to copy to", "failed", "read", name=name, path=f"{self.cache}/none/a"
        )
        for other in ["b.zip", "Older", FOLDER, ".."]:
            self.expect_problem(f"{other!r} is no file", "noSuchFile", "delete", name=other)
        expect("nothing was touched", self.files(), whole)
        shell(f"ls -d {shlex.quote(f'{SHOWN}/{FOLDER}/Older')}")

        for gone in [name, "empty.zip"]:
            self.expect_value(f"{gone!r} deleted", None, "delete", name=gone)
            del whole[gone]
            expect("only that one", self.files(), whole)

    def big_file(self):
        answer = self.write_and_look("big.zip", 80_000_000)
        print(f"    80 MB in {answer['ms']} ms, longest pause {answer['longest_pause_ms']} ms")
        if answer["ms"] < 300 or answer["longest_pause_ms"] > 250:
            fail("the screen waited, or the file was too quick to say so")
        self.expect_value("deleted", None, "delete", name="big.zip")

    def ended_while_writing(self):
        before = self.files()
        folder = shlex.quote(f"{SHOWN}/{FOLDER}")
        # Ends the app as soon as the first bytes are there.
        catch = (
            f"cd {folder}; end=$((SECONDS + 60)); while [ $SECONDS -lt $end ]; do "
            "for f in *.part; do if [ -s \"$f\" ]; then "
            f"kill -9 $(pidof {self.app_id}); echo caught; exit; fi; done; done; echo missed"
        )
        source = self.source(150_000_000)
        waiting = subprocess.Popen(
            ["adb", "shell", catch], stdout=subprocess.PIPE, text=True
        )
        self.send("write", name="half.zip", path=source)
        expect("ended while it wrote", waiting.communicate(timeout=120)[0].strip(), "caught")
        left = {name: size for name, size in self.files().items() if name not in before}
        print(f"    left: {list(left)}")
        if len(left) != 1 or not re.fullmatch(r"half\.zip\.\w{8}\.part", *left):
            fail("not exactly one unfinished file that says so")
        time.sleep(1)
        self.restart()
        self.expect_value("chosen after the app was ended", FOLDER, "name")
        self.expect_value("list", {"not ours.txt": 7}, "list")
        expect("the rest was removed", self.files(), before)
        self.write_and_look("half.zip")
        self.expect_value("deleted", None, "delete", name="half.zip")

    def no_room(self):
        """A small disk in the place of the folder."""
        path = f"{SHOWN}/{FOLDER}"
        quoted = shlex.quote(path)
        shell(
            f"mount -t tmpfs -o size=2m tmpfs {quoted} && chown 1023:1023 {quoted} && "
            f"chmod 777 {quoted} && chcon u:object_r:media_rw_data_file:s0 {quoted}"
        )
        try:
            print(shell(f"df -k {quoted} | tail -n 1").strip())
            self.write_and_look("fits.zip")
            whole = self.files()
            self.expect_problem(
                "no room", "full", "write", name="big.zip", path=self.source(15_000_000)
            )
            expect("nothing is left", self.files(), whole)
            shell(f"dd if=/dev/zero of={quoted}/filler bs=65536 count=64 2>/dev/null; true")
            whole = self.files()
            self.expect_problem(
                "no room at all", "full", "write", name="small.zip", path=self.source(50_000)
            )
            expect("nothing is left", self.files(), whole)
        finally:
            shell(f"umount -l {quoted}")
        self.expect_value("the folder is back", {"not ours.txt": 7}, "list")

    def expect_gone(self, what):
        source = self.source(1000)
        self.expect_problem(f"{what}: list", "gone", "list")
        self.expect_problem(f"{what}: write", "gone", "write", name="a.zip", path=source)
        self.expect_problem(
            f"{what}: read", "gone", "read", name="a.zip", path=f"{self.cache}/back"
        )
        self.expect_problem(f"{what}: delete", "gone", "delete", name="a.zip")

    def folder_gone(self):
        folder = shlex.quote(f"/sdcard/Documents/{FOLDER}")
        shell(f"mv {folder} /sdcard/Documents/Renamed")
        self.expect_gone("folder renamed")
        self.expect_value("its name is still known", FOLDER, "name")
        shell(f"mv /sdcard/Documents/Renamed {folder}")
        self.write_and_look("renamed back.zip")

        shell(f"mv {folder} /sdcard/Documents/Renamed && printf x > {folder}")
        self.expect_gone("a file in its place")
        shell(f"rm -r {folder} /sdcard/Documents/Renamed")
        self.expect_gone("folder deleted")
        self.make(f"{SHOWN}/{FOLDER}/Older")
        self.make(f"{SHOWN}/{FOLDER}/not ours.txt", "1234567")
        self.expect_value("made again", {"not ours.txt": 7}, "list")

    def memory_card(self):
        """The volume and the id of the card, if one is in the phone."""
        for line in shell("sm list-volumes public").splitlines():
            volume, state, card = (line.split() + ["", "", ""])[:3]
            if state == "mounted":
                return volume, card
        return None

    def card(self):
        """A memory card that is taken out and comes back."""
        if not self.memory_card():
            print("no memory card, making one")
            shell("sm set-virtual-disk true")
            wait_for("a disk", lambda: shell("sm list-disks").strip(), 30)
            for disk in shell("sm list-disks").split():
                shell(f"sm partition {disk} public")
            wait_for("a memory card", self.memory_card, 60)
        print(shell("sm list-disks; sm list-volumes all"))
        volume, card = self.memory_card()
        title = r"(?i)\b(sd ?card|virtual)\b"
        shell(f"mkdir -p '/mnt/media_rw/{card}/On the card/Older'")

        if self.api < 30:
            # Later versions don't give the whole storage away.
            number = self.send("choose")
            self.pick([title], r"^On the card$")
            expect("whole card chosen", self.answer(number)["value"], "chosen")
            name = self.ask("name")["value"]
            if not name or card in name:
                fail(f"the whole card is called {name!r}")
            print(f"ok  the whole card is called {name!r}")

        number = self.send("choose")
        self.pick([title, r"^On the card$"])
        expect("folder on the card chosen", self.answer(number)["value"], "chosen")
        self.expect_value("its name", "On the card", "name")
        expect("only this right", len(self.rights()), 1)
        source = self.source(1_000_000)
        self.expect_value("written on the card", None, "write", name="a.zip", path=source)
        expect("whole", self.sum(f"/mnt/media_rw/{card}/On the card/a.zip"), self.sum(source))
        shell(f"sm unmount {volume}")
        time.sleep(3)
        self.expect_gone("card taken out")
        self.expect_value("its name is still known", "On the card", "name")
        shell(f"sm mount {volume}")
        time.sleep(3)
        self.expect_value("card is back", {"a.zip": 1_000_000}, "list")
        self.expect_value("deleted", None, "delete", name="a.zip")

        number = self.send("choose")
        self.pick(self.way_to(FOLDER))
        expect("the first folder again", self.answer(number)["value"], "chosen")
        self.expect_value("its name", FOLDER, "name")

    def folder_to_look_into(self):
        """A second one, only to get a backup back: the first stays."""
        self.make(f"{SHOWN}/Looked/Older")
        self.make(f"{SHOWN}/Looked/there.txt", "1234567")
        number = self.send("choose", looks=True)
        self.pick(self.way_to("Looked"))
        expect("a folder to look into", self.answer(number)["value"], "chosen")
        self.expect_value("its name", "Looked", "name", looks=True)
        self.expect_value("what is there", {"there.txt": 7}, "list", looks=True)
        self.expect_value("the backups stay", FOLDER, "name")
        self.write_and_look("while looking elsewhere.zip")
        expect("a right for each", len(self.rights()), 2)
        self.expect_value("looked enough", None, "forget", looks=True)
        expect("only the first right is left", len(self.rights()), 1)
        self.expect_value("nothing to look into", None, "name", looks=True)
        self.write_and_look("after looking elsewhere.zip")

    def another_folder(self):
        self.make(f"{SHOWN}/Second/Older")
        self.send("choose")
        wait_for("the window opens", lambda: not self.screen.is_in_front(self.app_id), 30)
        self.end_behind_the_window()
        self.pick(self.way_to("Second"))
        time.sleep(5)
        self.expect_value("chosen although the app had been ended", "Second", "name")
        self.expect_value("and used", {}, "list")
        rights = self.rights()
        expect("the right to the first folder is given back", len(rights), 1)

        self.expect_value("forget", None, "forget")
        expect("no right is left", self.rights(), [])
        self.expect_value("no folder", None, "name")
        self.expect_problem("no list", "gone", "list")

    def right_taken_away(self):
        number = self.send("choose")
        self.pick(self.way_to(FOLDER))
        expect("chosen again", self.answer(number)["value"], "chosen")
        self.restart_phone(before="rm /data/system/urigrants.xml*")
        expect("the right is gone", self.rights(), [])
        self.expect_gone("right taken away")
        self.expect_value("its name is still known", FOLDER, "name")
        self.expect_value("forget", None, "forget")


def main():
    # So that the lines are in the right order beside those of a failure.
    sys.stdout.reconfigure(line_buffering=True)
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    apk, pictures = sys.argv[1], Path(sys.argv[2])
    pictures.mkdir(parents=True, exist_ok=True)
    api = int(shell("getprop ro.build.version.sdk"))
    before = set(shell("pm list packages").split())
    install("-r", apk, run=adb)
    (app_id,) = set(shell("pm list packages").split()) - before
    app_id = app_id.removeprefix("package:")
    print(f"installed {app_id} on API {api}")
    become_root(adb)
    shell("logcat -c; true")
    check = FolderCheck(app_id, api, pictures)
    try:
        check.run()
    except BaseException:
        try:
            check.screen.picture("last")
            print("\n".join(shell("logcat -d *:W").splitlines()[-60:]))
        except (subprocess.SubprocessError, OSError) as error:
            print(f"no picture: {error}")
        print_app_log(app_id)
        raise
    print("PASSED")


if __name__ == "__main__":
    main()
