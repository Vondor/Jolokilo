# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The end of a rest on a real Android, called by check_on_emulator.py.

Alarms, sleep, notifications and their buttons exist only there. With the
screen off, the phone in its deepest sleep and the app ended by force: the
signal comes at most 2 seconds late after 1, 3 and 10 minutes, its buttons work
without opening the app, and a double tap stores one set. Then the clock is
changed during a rest, the workout is finished, and the phone restarts during a
rest. The 10 minutes run by themselves on a second emulator, beside the others,
so that nobody waits for both. Runs after DatabaseCheck, which has made adb root. It changes the battery
state, the clock and the sleep of the emulator.
"""

import re
import shutil
import sqlite3
import subprocess
import sys
import time

from emulator_database import become_root

COUNTDOWN, OVER = 1, 2
MOST_LATE_MS = 2_000

# One set of a long exercise is done. The app itself puts the rest of "now" in
# the place of this one, there is no other way to a workout from outside.
WORKOUT = [
    """INSERT INTO workout (id, plan_name, state, started_utc_ms, started_offset_min, started_day)
       VALUES ('w', 'Push', 'running', :now, 0, '2026-12-29')""",
    """INSERT INTO workout_exercise (id, workout_id, exercise_id, exercise_name, kind, position,
       planned_sets, planned_weight_g, planned_reps, planned_rest_s)
       VALUES ('we', 'w', 'bench_press', 'Bench press', 'weight_reps', 0, 90, 80000, 8, 45)""",
    """INSERT INTO logged_set (id, workout_exercise_id, position, weight_g, reps, is_warmup,
       logged_from, logged_utc_ms, logged_offset_min, logged_day)
       VALUES ('s', 'we', 1, 80000, 8, 0, 'app', :now, 0, '2026-12-29')""",
    "INSERT INTO setting VALUES ('open_workout_exercise', '\"we\"')",
]


class RestCheck:
    def __init__(self, adb, app_id, start, database, ui):
        """`database` is the DatabaseCheck, `ui` the SaveCheck, for what they
        can find and tap on the screen."""
        self.adb = adb
        self.app_id = app_id
        self.start = start
        self.database = database
        self.ui = ui
        self.api = int(self.shell("getprop ro.build.version.sdk"))

    def shell(self, command, **options):
        return self.adb("shell", command, **options)

    def fail(self, what):
        self.ui.picture("rest-failed")
        print(self.shell("dumpsys notification --noredact")[:6000])
        print(self.shell(f"dumpsys alarm | grep -A6 {self.app_id} | head -n 60; true"))
        print("\n".join(self.shell("logcat -d *:W").splitlines()[-60:]))
        sys.exit(f"FAILED  {what}")

    def now(self):
        """The clock of the phone. toybox on Android 7 has no milliseconds."""
        return int(self.shell("date +%s")) * 1000

    # What there is

    def shown(self):
        """The app's notifications: number -> what Android says about it."""
        text = self.shell("dumpsys notification --noredact")
        found = {}
        for record in text.split("NotificationRecord(")[1:]:
            head = record.split("\n", 1)[0]
            number = re.search(r"\bid=(\d+)", head)
            if f"pkg={self.app_id} " in head and number:
                found.setdefault(int(number.group(1)), record)
        return found

    def expect_shown(self, numbers, what, seconds=30):
        end = time.monotonic() + seconds
        while set(self.shown()) != set(numbers):
            if time.monotonic() > end:
                self.fail(f"{what}: expected {numbers}, there is {sorted(self.shown())}")
            time.sleep(1)
        print(f"{what}: notifications {sorted(numbers)}")

    def late(self, ends):
        """How long after the end the signal came, in milliseconds."""
        record = self.shown()[OVER]
        came = re.search(r"mCreationTimeMs=(\d+)", record)
        if not came:
            self.fail(f"Android does not say when it came: {record[:1500]}")
        return int(came.group(1)) - ends

    def ask(self, question):
        """Asks the database while the app may be writing."""
        file = self.database.folder / "live.db"
        for _ in range(10):
            file.write_bytes(self.adb("exec-out", f"cat {self.database.path}", text=False))
            database = sqlite3.connect(file)
            try:
                return database.execute(question).fetchall()
            except sqlite3.DatabaseError:
                time.sleep(1)
            finally:
                database.close()
        return self.fail("the database can't be read")

    def sets(self):
        return self.ask("SELECT id FROM logged_set WHERE logged_from = 'notification'")

    def rest(self):
        """(id of the set, end) of the rest that runs, or None."""
        found = self.ask("SELECT logged_set_id, ends_utc_ms FROM running_rest")
        return found[0] if found else None

    # What happens

    def unlock(self):
        """Closes the list of notifications and the lock screen."""
        for _ in range(8):
            self.shell("cmd statusbar collapse || service call statusbar 2")
            self.shell("input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard")
            time.sleep(2)
            if not self.is_covered():
                return
            # Off and on again: then the list is closed for sure.
            self.shell("input keyevent KEYCODE_SLEEP")
            time.sleep(2)
        self.fail("the lock screen stays")

    def is_covered(self):
        """Whether the lock screen or the list of notifications is in front."""
        focus = re.search(r"mCurrentFocus=.*", self.shell("dumpsys window")).group()
        return bool(re.search(r"StatusBar|NotificationShade|Keyguard|=null", focus))

    def begin(self, seconds):
        """Ends the app, stores a rest and opens the app. Returns the end."""
        file = self.database.pull("rest.db")
        database = sqlite3.connect(file)
        with database:
            now = self.now()
            database.execute("DELETE FROM running_rest")
            newest = database.execute(
                "SELECT id FROM logged_set ORDER BY position DESC LIMIT 1"
            ).fetchone()[0]
            ends = now + seconds * 1000
            database.execute(
                "INSERT INTO running_rest VALUES ('w', ?, ?, ?)", (newest, now, ends)
            )
        database.close()
        self.database.push(file)
        self.unlock()
        self.start()
        self.expect_shown([COUNTDOWN], f"a rest of {seconds} s starts")
        return ends

    def keep_processor_on(self):
        """A stopped processor gives adb no answer. Android's own sleep is not
        touched by this, nor are the alarms."""
        self.shell("echo jolokilo > /sys/power/wake_lock")

    def allow_sleep(self):
        """A phone with an alarm in the next hour does not fall into deep sleep
        by itself, and one that sleeps wakes up some minutes before. Here it
        sleeps until the alarm itself, the hardest case."""
        self.shell("dumpsys battery unplug; dumpsys deviceidle enable")
        self.shell("settings put global device_idle_constants min_time_to_alarm=1000")
        if self.api >= 31:
            self.shell("device_config put device_idle min_time_to_alarm 1000")
            self.shell("device_config put alarm_manager min_device_idle_fuzz 0")
            self.shell("device_config put alarm_manager max_device_idle_fuzz 0")
        time.sleep(2)

    def fall_asleep(self):
        for _ in range(5):
            said = self.shell("dumpsys deviceidle force-idle").strip()
            state = self.shell("dumpsys deviceidle get deep").strip()
            if state == "IDLE":
                return
        print(self.shell("dumpsys deviceidle | grep -iE 'min_time|mState|mScreen|mCharg'; true"))
        print(self.shell("dumpsys alarm | grep -iE 'fuzz|idle' | head -n 30; true"))
        self.fail(f"the phone does not sleep: {state}. {said}")

    def leave(self):
        """The screen goes off, and Android ends the app."""
        self.shell("input keyevent KEYCODE_HOME; input keyevent KEYCODE_SLEEP")
        time.sleep(1)
        self.shell(f"kill -9 $(pidof {self.app_id})")
        time.sleep(1)
        if self.shell(f"pidof {self.app_id}; true").strip():
            self.fail("the app still runs")

    def end_sleep(self):
        self.shell("dumpsys deviceidle unforce; dumpsys battery reset")

    def wait_until(self, moment):
        while self.now() < moment:
            time.sleep(min(20, max(0.5, (moment - self.now()) / 1000)))

    def check_time(self, minutes):
        self.allow_sleep()
        ends = self.begin(minutes * 60 + 20)
        self.leave()
        self.fall_asleep()
        self.wait_until(ends - 8000)
        self.fall_asleep()
        self.wait_until(ends + 4000)
        self.expect_shown([OVER], f"after {minutes} min, screen off, asleep, app ended")
        late = self.late(ends)
        print(f"after {minutes} min: {late} ms after the end")
        if not -500 <= late <= MOST_LATE_MS:
            self.fail(f"the signal came {late} ms after the end")
        self.end_sleep()

    def find_button(self, pattern):
        """On the lock screen, or in the list of notifications above it."""
        self.shell("input keyevent KEYCODE_WAKEUP")
        time.sleep(2)
        if not self.is_covered():
            self.fail("there is no lock screen")
        for where in ["on the lock screen", "in the list above the lock screen"]:
            for attempt in range(4):
                nodes = self.ui.nodes()
                for words, middle, is_on in nodes:
                    if is_on and re.search(pattern, words):
                        print(f"button {pattern}: {where}")
                        return middle
                expand = [middle for words, middle, _ in nodes if words.startswith("Expand")]
                if expand:
                    # On the lock screen of Android 7 only pulling opens it.
                    x, y = expand[0]
                    pull = f"input swipe {x} {y} {x} {y + 700} 400"
                    self.shell(pull if attempt % 2 else f"input tap {x} {y}")
                time.sleep(2)
            print(f"{where} without the button: {[words for words, _, _ in nodes if words]}")
            self.shell("cmd statusbar expand-notifications || service call statusbar 1")
            time.sleep(3)
        self.ui.wait_for(pattern, 5)  # Says what is there, and ends.

    def check_done(self):
        """Two quick taps on "Done, same again"."""
        before = len(self.sets())
        x, y = self.find_button(r"(?i)^done, same again")
        self.ui.picture("rest-over")
        self.shell(f"input tap {x} {y} & input tap {x} {y}; wait")
        end = time.monotonic() + 40
        while len(self.sets()) == before and time.monotonic() < end:
            time.sleep(1)
        # The second tap has had its time, too.
        time.sleep(8)
        sets = self.sets()
        if len(sets) != before + 1:
            self.fail(f"two taps stored {len(sets) - before} sets")
        rest = self.rest()
        if rest is None or (rest[0],) not in sets or rest[1] <= self.now():
            self.fail(f"no new rest after the set: {rest}")
        self.expect_shown([COUNTDOWN], "Done, same again: one set, and the next rest")
        self.expect_app_closed()
        if not self.is_covered():
            self.fail("the button has unlocked the phone")
        self.let_end(rest[1])

    def check_more(self):
        x, y = self.find_button(r"(?i)^\+ 30 s")
        now = self.now()
        self.shell(f"input tap {x} {y}")
        self.expect_shown([COUNTDOWN], "+ 30 s after the end", 40)
        _, ends = self.rest()
        if not now + 28_000 <= ends <= now + 50_000:
            self.fail(f"+ 30 s ends after {ends - now} ms")
        self.expect_app_closed()
        self.let_end(ends)

    def let_end(self, ends):
        """The rest that a button began. It has to be over before the next one:
        that begins with a forced stop of the app, and Android 7 then keeps the
        lost alarm in mind and never falls into deep sleep again."""
        self.wait_until(ends + 4000)
        self.expect_shown([OVER], "the rest that the button began is over")
        late = self.late(ends)
        if not -500 <= late <= MOST_LATE_MS:
            self.fail(f"its signal came {late} ms after the end")

    def expect_app_closed(self):
        if re.search(rf"mCurrentFocus=.*{re.escape(self.app_id)}/", self.shell("dumpsys window")):
            self.fail("the button opened the app")

    def set_clock(self, seconds):
        """Turns the clock forward or back."""
        moment = time.gmtime(self.now() / 1000 + seconds)
        self.shell(time.strftime("TZ=UTC date %m%d%H%M%Y.%S", moment))

    def check_clock(self):
        self.shell("settings put global auto_time 0")
        for seconds, expected, what in [
            (600, [OVER], "the clock goes 10 min forward"),
            (-3600, [], "the clock goes 1 h back"),
        ]:
            self.begin(180)
            self.leave()
            self.set_clock(seconds)
            self.expect_shown(expected, what)
            self.set_clock(-seconds)
        self.shell("settings put global auto_time 1")

    def check_finished(self):
        self.begin(180)
        file = self.database.pull("finished.db")
        kept = self.database.folder / "kept.db"
        shutil.copy(file, kept)
        database = sqlite3.connect(file)
        with database:
            database.execute("DELETE FROM running_rest")
            database.execute(
                "UPDATE workout SET state = 'finished', ended_utc_ms = started_utc_ms, "
                "ended_offset_min = 0, ended_day = started_day"
            )
        database.close()
        self.database.push(file)
        self.start()
        self.expect_shown([], "the workout is finished")
        self.database.pull("finished.db")
        self.database.push(kept)

    def check_restart(self):
        # Most of the time Android is back after 40 s. If it was so slow that
        # nothing of the rest was left to see, once more with a longer one.
        if not self.restart_during(180):
            self.restart_during(360)

    def restart_during(self, seconds):
        """Returns whether the rest still ran when Android was back."""
        ends = self.begin(seconds)
        self.leave()
        self.adb("reboot")
        time.sleep(15)
        end = time.monotonic() + 420
        while True:
            try:
                if self.shell("getprop sys.boot_completed", timeout=10).strip() == "1":
                    break
            except subprocess.SubprocessError:
                pass
            if time.monotonic() > end:
                sys.exit("FAILED  Android did not start again")
            time.sleep(3)
        become_root(self.adb)
        self.keep_processor_on()
        left = (ends - self.now()) // 1000
        print(f"the phone has started again, {left} s before the end")
        if left > 60:
            self.expect_shown([COUNTDOWN], "after a restart, app not opened", left - 20)
        self.wait_until(ends + 4000)
        self.expect_shown([OVER], "the end after a restart", 120)
        if left > 60 and self.late(ends) > MOST_LATE_MS:
            self.fail(f"after a restart the signal came {self.late(ends)} ms late")
        return left > 60

    def run(self, long_rest):
        """With `long_rest` only the 10 minutes, otherwise all but those."""
        self.keep_processor_on()
        # The emulator for Android 7 has no lock screen otherwise, and no
        # command for it: the call is setBoolean(name, no, first user).
        self.shell(
            "locksettings set-disabled false || "
            "service call lock_settings 1 s16 lockscreen.disabled i32 0 i32 0"
        )
        if self.api >= 33:
            self.shell(f"pm grant {self.app_id} android.permission.POST_NOTIFICATIONS")
        if self.api >= 31:
            self.shell(f"cmd appops set {self.app_id} SCHEDULE_EXACT_ALARM allow")
        fresh = self.database.folder / "fresh.db"
        shutil.copy(self.database.folder / "good.db", fresh)
        database = sqlite3.connect(fresh)
        with database:
            for statement in WORKOUT:
                database.execute(statement, {"now": self.now()})
        database.close()
        self.database.pull("before.db")
        self.database.push(fresh)
        self.database.clear_log()

        if long_rest:
            self.check_time(10)
        else:
            self.check_time(1)
            self.check_done()
            self.check_time(3)
            self.check_more()
            self.check_clock()
            self.check_finished()
            self.check_restart()

        crashes = [
            line
            for line in self.shell("logcat -d").splitlines()
            if re.search(rf"E/flutter|E flutter|ANR in {re.escape(self.app_id)}", line)
            or f"Process: {self.app_id}" in line
        ]
        if crashes:
            print("\n".join(crashes[:20]))
            sys.exit("FAILED  the log shows a crash or an error during the rest")
