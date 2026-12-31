# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sharing plans on a real Android, called by check_on_emulator.py.

What happens between two apps exists only there: Android's share window, the
permission for one file, "Open with", and its window for picking a file. The
other app is a small made-up messenger, tools/test-messenger, built here with
the Android SDK of the runner. It is given a folder with plans, sends it back
under changed names and kinds, to the running and to the ended app, and gives
the app files it must refuse.
Runs after SaveCheck, whose files are still in Downloads.
"""

import json
import os
import re
import shlex
import sqlite3
import subprocess
import sys
import tempfile
import time
from pathlib import Path

SOURCE = Path(__file__).resolve().parent / "test-messenger"
MESSENGER = "org.example.messenger"
INBOX = f"/data/data/{MESSENGER}/files"
FOLDER = "Friday split"
NOT_YOURS = "Your own plans stay as they are"

# A folder with one plan: a pyramid and an own exercise.
PLANS = [
    f"""INSERT INTO folder (id, name, position, is_current)
        VALUES ('share', '{FOLDER}', 900, 0)""",
    """INSERT INTO plan (id, folder_id, name, position, times_per_week, created_utc_ms)
       VALUES ('share', 'share', 'Heavy day', 0, 1, 0)""",
    """INSERT INTO exercise (id, own_name, kind) VALUES ('share', 'Rope climb', 'reps')""",
    """INSERT INTO exercise_muscle VALUES ('share', 'chest', 'main')""",
    """INSERT INTO plan_exercise (id, plan_id, exercise_id, position, sets, weight_g, reps,
       rest_s, weight_in_all_plans) VALUES ('share1', 'share', 'bench_press', 0, 2, 81250, 8, 90, 0)""",
    """INSERT INTO plan_exercise (id, plan_id, exercise_id, position, sets, reps,
       rest_s, weight_in_all_plans) VALUES ('share2', 'share', 'share', 1, 3, 10, 60, 0)""",
    """INSERT INTO plan_set_goal (plan_exercise_id, position, weight_g, reps)
       VALUES ('share1', 1, 61250, 12)""",
]
SETS = [
    {"exercise": "bench_press", "sets": [{"reps": 12}, {"reps": 8}], "rest_s": 90},
    {"own_exercise": 0, "sets": [{"reps": 10}] * 3, "rest_s": 60},
]


def newest(folder, pattern):
    """The newest build tools or platform of the Android SDK."""
    found = [it for it in folder.glob("*") if re.fullmatch(pattern, it.name)]
    if not found:
        sys.exit(f"FAILED  nothing like {pattern} in {folder}")
    return max(found, key=lambda it: [int(n) for n in re.findall(r"\d+", it.name)])


def build_messenger(folder):
    """The APK of the made-up messenger, signed with a throwaway key."""
    sdk = Path(os.environ["ANDROID_HOME"])
    tools = newest(sdk / "build-tools", r"\d+\.\d+\.\d+")
    android = newest(sdk / "platforms", r"android-\d+") / "android.jar"
    classes = folder / "classes"
    classes.mkdir()
    bare, aligned, apk = (folder / name for name in ("bare.apk", "aligned.apk", "messenger.apk"))
    key = folder / "throwaway"

    def run(*command):
        done = subprocess.run([str(it) for it in command], cwd=folder, capture_output=True, text=True)
        if done.returncode:
            sys.exit(f"FAILED  {command[0]}: {done.stdout}{done.stderr}")

    run("javac", "-source", "11", "-target", "11", "-classpath", android, "-d", classes,
        *SOURCE.rglob("*.java"))
    run(tools / "d8", "--min-api", "24", "--lib", android, "--output", folder,
        *classes.rglob("*.class"))
    run(tools / "aapt2", "link", "-I", android, "--manifest", SOURCE / "AndroidManifest.xml",
        "-o", bare)
    run("zip", "-q", bare, "classes.dex")
    run(tools / "zipalign", "4", bare, aligned)
    run("keytool", "-genkeypair", "-keystore", key, "-storepass", "throwaway", "-alias", "key",
        "-keyalg", "RSA", "-dname", "CN=Test", "-validity", "2")
    run(tools / "apksigner", "sign", "--ks", key, "--ks-pass", "pass:throwaway",
        "--out", apk, aligned)
    return apk


def activities(dump, app_id):
    """The open pages of the app in `dumpsys activity activities`: each once."""
    found = re.findall(rf"\* Hist +#\d+: ActivityRecord\{{(\w+) \S+ {re.escape(app_id)}/", dump)
    return set(found)


class ShareCheck:
    def __init__(self, app_id, database, save, install):
        """`save` knows how to look at the screen and tap."""
        self.app_id = app_id
        self.database = database
        self.save = save
        self.install = install
        self.shell = save.shell

    def picture(self, name):
        self.save.picture(f"share-{name}")

    def find(self, pattern):
        """Taps it, also if the page has to be moved up first."""
        for _ in range(4):
            nodes = self.save.nodes()
            if any(is_on and re.search(pattern, words) for words, _, is_on in nodes):
                break
            if nodes:
                self.shell("input swipe 500 1500 500 900 500")
                time.sleep(2)
        self.save.tap(pattern)

    def to_plans(self):
        self.shell(f"am force-stop {self.app_id}")
        self.save.start()
        self.find(r"^Plans and folders\b")
        self.save.wait_for(r"^New plan or folder$")

    def open(self, name, kind, file="received", secret=False):
        """A tap on the file in the messenger."""
        extras = {"app": self.app_id, "file": file, "name": name, "type": kind}
        if secret:
            extras["secret"] = "yes"
        words = " ".join(f"--es {key} {shlex.quote(value)}" for key, value in extras.items())
        # Quoted once for the phone's shell; adb hands the line over as it is.
        print(self.shell(f"am start -n {MESSENGER}/.Open {words}").strip())

    def counts(self, name):
        """The folders with this name, and the own exercises, outside the bin."""
        database = sqlite3.connect(self.database.pull(name))
        found = tuple(
            database.execute(sql).fetchone()[0]
            for sql in (
                f"SELECT count(*) FROM folder WHERE name LIKE '{FOLDER}%'",
                "SELECT count(*) FROM exercise WHERE own_name = 'Rope climb'",
            )
        )
        database.close()
        return found

    def expect_counts(self, expected, what):
        found = self.counts("shared.db")
        if found != expected:
            sys.exit(f"FAILED  {what}: {found} folders and own exercises, not {expected}")

    def share(self):
        self.to_plans()
        self.find(rf"^{FOLDER}\b")
        self.save.tap(r"^More for this folder$")
        self.save.tap(r"^Share with a friend\b")
        self.save.wait_for(r"^Include my weights\b")
        self.picture("page")
        # The title says the same; the button is the last of them.
        found = []
        while not found:
            found = [it for words, it, _ in self.save.nodes() if words == "Share"]
        self.shell(f"input tap {found[-1][0]} {found[-1][1]}")
        end = time.monotonic() + 90
        has_picture = False
        while "report" not in self.shell(f"ls {INBOX} 2>/dev/null; true").split():
            if time.monotonic() > end:
                self.picture("failed")
                print("\n".join(words for words, _, _ in self.save.nodes() if words))
                sys.exit("FAILED  the messenger got no file")
            target = [it for words, it, _ in self.save.nodes()
                      if re.search(r"^Test messenger$", words, re.M)]
            if target:
                if not has_picture:
                    self.picture("window")
                    has_picture = True
                self.shell(f"input tap {target[0][0]} {target[0][1]}")
            time.sleep(2)
        report = dict(line.split("=", 1) for line in
                      self.shell(f"cat {INBOX}/report").strip().splitlines())
        content = self.shell(f"cat {INBOX}/received")
        expected = {
            "name": f"{FOLDER}.jolokiloplan",
            "size": str(len(content.encode())),
            "write": "refused",
            "other": "refused",
        }
        if report != expected:
            sys.exit(f"FAILED  the messenger could do {report}, not {expected}")
        plans = json.loads(content)
        if plans["folder"] != FOLDER or plans["plans"] != [{"name": "Heavy day", "exercises": SETS}]:
            sys.exit(f"FAILED  this was shared: {content}")
        if "weight_g" in content:
            sys.exit("FAILED  the file has weights in it")
        print(f"shared: {len(content)} bytes, without weights; nothing else can be read or changed")

    def add_and_undo(self):
        """The app is open, and Android must not start it a second time."""
        for _ in range(3):
            self.open("document (1)", "application/octet-stream")
            self.save.wait_for(NOT_YOURS)
            self.save.wait_for(rf"You already have .{FOLDER}")
            self.picture("open")
            pages = activities(self.shell("dumpsys activity activities"), self.app_id)
            if len(pages) != 1:
                sys.exit(f"FAILED  the app has {len(pages)} pages in Android's list, not 1")
            self.save.tap(r"^Add to my plans$")
            # The message goes after 8 seconds, and a slow emulator needs longer
            # to say what is on the screen. Then the next one is taken back.
            end = time.monotonic() + 8
            while time.monotonic() < end:
                undo = [it for words, it, _ in self.save.nodes() if words == "Undo"]
                if undo:
                    self.shell(f"input tap {undo[0][0]} {undo[0][1]}")
                    time.sleep(3)
                    return
            self.missed += 1
        sys.exit("FAILED  no Undo after adding")

    def run(self):
        with tempfile.TemporaryDirectory() as folder:
            self.install("-r", str(build_messenger(Path(folder))))
        file = self.database.pull("share.db")
        database = sqlite3.connect(file)
        with database:
            for statement in PLANS:
                database.execute(statement)
        database.close()
        self.database.push(file)
        self.database.clear_log()

        self.share()

        self.missed = 0
        self.add_and_undo()
        there = 1 + self.missed
        self.expect_counts((there, 1), "after Undo")
        print("opened in the running app, added and taken back: nothing is left")

        # `pull` has ended the app. A kind nobody knows: the ending decides.
        self.open("my.new plan.jolokiloplan", "application/x-something")
        self.save.wait_for(NOT_YOURS)
        self.save.tap(r"^Add to my plans$")
        time.sleep(4)
        self.picture("added")
        self.shell("input keyevent KEYCODE_HOME")
        time.sleep(2)
        self.shell(f"kill -9 $(pidof {self.app_id})")
        self.save.start()
        if any(NOT_YOURS in words for words, _, _ in self.save.nodes()):
            sys.exit("FAILED  the file opens again with every start of the app")
        self.expect_counts((there + 1, 1), "after adding in an ended app")
        print("opened with the app ended, added once; its own exercise is used again")

        self.shell(f"echo hello > {INBOX}/other")
        # Android 7 has no `head -c`.
        self.shell(f"dd if=/dev/zero of={INBOX}/huge bs=1000000 count=3")
        # A file of its own user, or the messenger could not read it.
        self.shell(f"chmod 644 {INBOX}/other {INBOX}/huge; restorecon {INBOX}/other {INBOX}/huge")
        for what, words, options in [
            ("other", "no plans from Jolokilo", {}),
            ("huge", "too much in this file", {}),
            ("received", "can’t be read", {"secret": True}),
        ]:
            self.open("a.jolokiloplan", "application/octet-stream", file=what, **options)
            self.save.wait_for(words)
            print(f"{what}: refused, the page says {words!r}")
        self.picture("refused")

        self.pick()
        self.expect_counts((there + 1, 1), "after files that were refused")
        self.expect_no_crash()

    def pick(self):
        """The whole export of SaveCheck lies in Downloads. The app must get at
        it through Android's window, and refuse it with its own words."""
        self.to_plans()
        self.save.tap(r"^New plan or folder$")
        self.save.tap(r"^Get a plan from a file$")
        time.sleep(5)
        # Android 7 puts the number of a copy behind the ending.
        name = r"^Jolokilo-.*\.json( \(\d+\))?$"
        if not any(re.search(name, words) for words, _, _ in self.save.nodes()):
            self.save.tap(r"^Show roots$")
            self.save.tap(r"^Downloads$")
        self.save.wait_for(name)
        self.picture("pick")
        # A tap does nothing while the window is still moving, and Android 7 does
        # not take one without any length for a file.
        for way in ["tap", "press", "press", "keys", "press"]:
            files = [it for words, it, _ in self.save.nodes() if re.search(name, words, re.M)]
            if files:
                x, y = files[0]
                if way == "tap":
                    self.shell(f"input tap {x} {y}")
                elif way == "press":
                    self.shell(f"input swipe {x} {y} {x} {y} 120")
                else:
                    self.shell("input keyevent DPAD_DOWN DPAD_DOWN ENTER")
                print(f"picked by {way}")
            time.sleep(6)
            nodes = self.save.nodes()
            if nodes and not any(re.search(name, words, re.M) for words, _, _ in nodes):
                break
        else:
            import base64
            print("\n".join(l for l in self.shell("logcat -d -v threadtime").splitlines()[-150:]))
            print(self.shell("dumpsys activity activities | head -80"))
            print("PICTURE", base64.b64encode(self.save.adb("exec-out", "screencap -p", text=False)).decode())
        self.save.wait_for("all of somebody’s training")
        print("picked in Android's window: a saved export is refused with its own words")

    def expect_no_crash(self):
        crashes = [
            line
            for line in self.shell("logcat -d").splitlines()
            if re.search(rf"E/flutter|E flutter|ANR in {re.escape(self.app_id)}", line)
            or f"Process: {self.app_id}" in line
        ]
        if crashes:
            print("\n".join(crashes[:20]))
            sys.exit("FAILED  the log shows a crash or an error while sharing")
