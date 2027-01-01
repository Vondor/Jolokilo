#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Starts the finished APK on a running emulator and closes it again.

    python3 tools/check_on_emulator.py app-release.apk screenshots/ [--long-rest]

Checks: the app installs, shows its start page, fills the screen in the light
and the dark background colour when the phone says so, never flashes in the
other one while opening, goes away with the back button, and logs no crash.
Android before 10 has no dark mode, so there only light is checked. Then the
database, see emulator_database.py, saving everything as a file, see
emulator_save.py, sharing plans with another app, see emulator_share.py, the
version in the settings, and the end of a rest, see emulator_rest.py. With --long-rest only the rest of 10 minutes, which would
double the time of the others. Uses only adb; it clears the emulator's log, changes its dark mode setting and restarts adb as root.
"""

import re
import struct
import subprocess
import sys
import time
from collections import Counter
from pathlib import Path

from emulator_database import DatabaseCheck, become_root
from emulator_rest import RestCheck
from emulator_save import SaveCheck
from emulator_share import ShareCheck

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"


def adb(*arguments, text=True, timeout=60):
    return subprocess.run(
        ["adb", *arguments], check=True, capture_output=True, text=text, timeout=timeout
    ).stdout


def install(*arguments, run=adb):
    """Puts an app on the emulator, with one more try only if adb hangs.

    adb sometimes never comes back from an install, although Android is fine
    (Android 7, 2026-12-29), and the second try hung as well (2026-12-31). So
    the file is copied to the phone first, instead of being sent into the
    install while that runs. An app that Android refuses still fails at once.
    """
    try:
        run("install", "--no-streaming", *arguments, timeout=150)
    except subprocess.TimeoutExpired:
        print("the install hung for 150 s; adb starts again and tries once more")
        run("kill-server")
        run("wait-for-device")
        # -r, because the first try may have got through after all.
        again = [a for a in arguments if a != "-r"]
        try:
            run("install", "--no-streaming", "-r", *again, timeout=300)
        except subprocess.TimeoutExpired:
            print(run("shell", "logcat -d -t 200"))
            raise


def shell(command, **options):
    return adb("shell", command, **options)


def background(folder):
    """The colour the app paints while it opens; a test ties it to the theme."""
    xml = (RES / folder / "colors.xml").read_text()
    value = re.search(r'name="app_background">#([0-9A-F]{6})<', xml).group(1)
    return tuple(bytes.fromhex(value))


def main_colour(raw):
    """The most common colour of `screencap` output and its share."""
    width, height = struct.unpack_from("<II", raw)
    pixels = raw[len(raw) - width * height * 4 :]
    # Every 37th pixel is enough and quick.
    sample = Counter(pixels[i : i + 3] for i in range(0, len(pixels), 4 * 37))
    colour, count = sample.most_common(1)[0]
    return tuple(colour), count / sample.total()


def screen():
    return main_colour(adb("exec-out", "screencap", text=False))


def is_shown(app_id):
    """Whether the app's own window has the focus."""
    return bool(re.search(rf"mCurrentFocus=.*\b{re.escape(app_id)}/", shell("dumpsys window")))


def wait_for(what, condition, seconds=60):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if condition():
            return
        time.sleep(1)
    print(shell("dumpsys window | grep -E 'mCurrentFocus|mFocusedApp'"))
    print(f"main colour of the screen: {screen()}")
    raise SystemExit(f"FAILED  {what} (waited {seconds} s)")


def in_colour(shown, colour):
    """Whether a page in this background colour fills the screen. `shown` is
    what `screen` gives."""
    main, share = shown
    return main == colour and share > 0.5


def wait_until_gone(colour, look=screen, seconds=30, pause=0.5):
    """Until no page in this colour is on the screen any more.

    The window of the app loses the focus, and even its process ends, before
    Android has finished fading the page out: on a slow emulator that was once
    seen after the next start and taken for a flash (2026-12-30). Several looks in
    a row, because a picture of the fading can come before one of the page.
    """
    end = time.monotonic() + seconds
    without = 0
    while without < 3:
        if time.monotonic() > end:
            raise SystemExit(f"FAILED  the page before is still on the screen after {seconds} s")
        without = 0 if in_colour(look(), colour) else without + 1
        time.sleep(pause)


def watch_opening(mode, other, look=screen):
    """From the first moment after the start on: no picture in the colour of
    the other mode. One is enough to fail."""
    seen = []
    for _ in range(12):
        shown = look()
        seen.append(f"#{bytes(shown[0]).hex()} {shown[1]:.0%}")
        if mode == "dark" and in_colour(shown, other):
            sys.exit(f"FAILED  a light flash while opening in dark: {seen}")
    return seen


def app_lines(log, app_id):
    """What the app's processes wrote, also those that are gone, and what
    Android says about the app. `log` is that of `logcat -v threadtime`."""
    started = rf"Start proc (\d+):{re.escape(app_id)}/"
    processes = set(re.findall(started, log))
    found = []
    for line in log.splitlines():
        # Date, time, process, thread, level, tag and text.
        columns = line.split(None, 3)
        if app_id in line or (len(columns) == 4 and columns[2] in processes):
            found.append(line)
    return found


def print_app_log(app_id):
    """After a failure: did the app crash, and what did it do last?"""
    try:
        print("--- crash log of the phone")
        print("\n".join(shell("logcat -b crash -d -v threadtime").splitlines()[-100:]))
        print(f"--- the last lines about {app_id}")
        lines = app_lines(shell("logcat -d -v threadtime"), app_id)
        print("\n".join(lines[-200:]))
    except (subprocess.SubprocessError, UnicodeDecodeError) as error:
        print(f"no log: {error}")


def main():
    long_rest = sys.argv[3:] == ["--long-rest"]
    if len(sys.argv) != 3 + long_rest:
        sys.exit(__doc__)
    apk, pictures = sys.argv[1], Path(sys.argv[2])
    pictures.mkdir(parents=True, exist_ok=True)
    api = int(shell("getprop ro.build.version.sdk"))

    before = set(shell("pm list packages").split())
    install(apk)
    installed = set(shell("pm list packages").split()) - before
    if len(installed) != 1:
        sys.exit(f"FAILED  expected one new app, found {installed or 'none'}")
    app_id = installed.pop().removeprefix("package:")
    print(f"installed {app_id} on API {api}")
    shell("logcat -c")
    try:
        check(app_id, api, pictures, long_rest)
    except BaseException:
        print_app_log(app_id)
        raise
    print("PASSED")


def installed_version(package):
    """The version name in what `dumpsys package` says."""
    return re.search(r"^\s*versionName=(\S+)", package, re.M).group(1)


def check_version(app_id, start, screen):
    """The settings name the version that Android has installed."""
    version = installed_version(shell(f"dumpsys package {app_id}"))
    shell(f"am force-stop {app_id}")
    start()
    screen.tap(r"^More\b")
    screen.tap(r"^Settings\b")
    screen.wait_for(rf"^Version\s+{re.escape(version)}$")
    screen.picture("version")
    print(f"the settings say version {version}")


def check(app_id, api, pictures, long_rest):
    def start():
        shell(f"monkey -p {app_id} -c android.intent.category.LAUNCHER 1")
        wait_for("the app starts", lambda: is_shown(app_id))
        # Flutter's first frame and the database.
        time.sleep(8)

    database = DatabaseCheck(adb, app_id, start)
    save = SaveCheck(adb, app_id, start, database, pictures / f"api{api}")
    rest = RestCheck(adb, app_id, start, database, save)
    if long_rest:
        become_root(adb)
        start()
        database.pull("good.db")
        rest.run(long_rest=True)
        return

    colours = {"light": background("values"), "dark": background("values-night")}
    for mode in ["light", "dark"] if api >= 29 else ["light"]:
        if api >= 29:
            shell(f"cmd uimode night {'yes' if mode == 'dark' else 'no'}")
            time.sleep(3)
        shell(f"am force-stop {app_id}")
        other = colours["dark" if mode == "light" else "light"]
        if mode == "dark":
            # Before the start, so that nothing the app shows from then on is missed.
            wait_until_gone(other)
        shell(f"monkey -p {app_id} -c android.intent.category.LAUNCHER 1")
        print(f"{mode}: while opening {watch_opening(mode, other)}")

        def ready():
            # Not all of it: Android's empty launch screen has the same colour,
            # and the first page of a new app shows a large body picture.
            colour, share = screen()
            return is_shown(app_id) and colour == colours[mode] and 0.6 < share < 0.9

        wait_for(f"the {mode} start page", ready)
        time.sleep(3)
        if not ready():
            colour, share = screen()
            print(f"now: #{bytes(colour).hex()} {share:.0%}, app shown: {is_shown(app_id)}")
            (pictures / f"api{api}-{mode}-gone.png").write_bytes(
                adb("exec-out", "screencap -p", text=False)
            )
            sys.exit(f"FAILED  the {mode} start page did not stay")
        (pictures / f"api{api}-{mode}.png").write_bytes(
            adb("exec-out", "screencap -p", text=False)
        )
        print(f"{mode}: start page shown")

        shell("input keyevent KEYCODE_BACK")
        wait_for("the app closes with the back button", lambda: not is_shown(app_id), 20)
        print(f"{mode}: closed with the back button")

    log = shell("logcat -d")
    (pictures / f"api{api}-log.txt").write_text(log)
    # Before the database check, which clears the log.
    crashes = [
        line
        for line in log.splitlines()
        if re.search(rf"FATAL EXCEPTION|ANR in {re.escape(app_id)}|E/flutter|E flutter", line)
        or ("Process: " in line and app_id in line)
    ]
    if crashes:
        print("\n".join(crashes[:20]))
        sys.exit("FAILED  the log shows a crash or an error")

    database.run()
    save.run()
    ShareCheck(app_id, database, save, install).run()
    check_version(app_id, start, save)
    rest.run(long_rest=False)


if __name__ == "__main__":
    main()
