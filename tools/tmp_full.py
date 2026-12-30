# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Temporary: how often does the app die when the place is full?"""
import re, sqlite3, subprocess, sys, time
from pathlib import Path
from check_on_emulator import adb, install, is_shown, shell, wait_for
from emulator_database import DatabaseCheck, become_root
from emulator_save import DOWNLOADS, SAVE, TEN_YEARS, SaveCheck

apk, way, seconds = sys.argv[1], sys.argv[2], int(sys.argv[3])
app = "de.serpentsoftware.jolokilo"
install(apk)

def start():
    shell(f"monkey -p {app} -c android.intent.category.LAUNCHER 1")
    wait_for("starts", lambda: is_shown(app))
    time.sleep(8)

become_root(adb)
start()
database = DatabaseCheck(adb, app, start)
file = database.pull("years.db")
db = sqlite3.connect(file)
with db:
    for s in TEN_YEARS:
        db.execute(s)
db.close()
database.push(file)
Path("pictures").mkdir(exist_ok=True)
save = SaveCheck(adb, app, start, database, Path("pictures/x"))
shell("mkdir -p /sdcard/Download")
if way == "mount":
    shell(f"mount -t tmpfs -o size=2m tmpfs {DOWNLOADS} && chown 1023:1023 {DOWNLOADS} && "
          f"chmod 777 {DOWNLOADS} && chcon u:object_r:media_rw_data_file:s0 {DOWNLOADS}")
FILL = "/data/local/tmp/fill"

def free():
    return int(shell("df -k /data | tail -n 1").split()[3])

end = time.monotonic() + seconds
tried = died = full = left = 0
fresh = True
while time.monotonic() < end:
    database.clear_log()
    shell("logcat -b crash -c")
    if fresh:
        save.open_window()
    else:
        save.tap(r"^Save as a file$")
        save.wait_for(r"^Jolokilo-.*\.json$")
        time.sleep(2)
    fresh = False
    pid = shell(f"pidof {app}").strip()
    if way == "file":
        shell(f"fallocate -l {free() - 6000}K {FILL}; sync")
        print("free KB", free())
    save.tap(SAVE)
    tried += 1
    result = "?"
    stop = time.monotonic() + 40
    while time.monotonic() < stop:
        if shell(f"pidof {app}; true").strip() != pid:
            result = "app died"
            break
        words = "\n".join(w for w, _, _ in save.nodes())
        if re.search("not enough room", words):
            result = "full"
            break
        if re.search("Not saved|Saved", words):
            result = words[-200:]
            break
        time.sleep(0.3)
    time.sleep(3)
    if shell(f"pidof {app}; true").strip() != pid:
        result = "app died"
    if way == "file":
        shell(f"rm -f {FILL}")
    rest = save.saved()
    crash = shell("logcat -b crash -d")
    media = "android.process.media" in crash
    print(f"{tried}: {result}; media crashed: {media}; left: {rest}")
    died += result == "app died"
    full += result == "full"
    left += bool(rest)
    if result != "full" or media:
        print(crash[-1800:])
        print("\n".join(l for l in shell("logcat -d -v threadtime").splitlines()
              if re.search(r"DownloadManager|MediaProvider|Killing|No item|ENOSPC", l))[-2500:])
        fresh = True
        for f in rest:
            shell(f"rm -f '{f}'")
    sys.stdout.flush()
print(f"RESULT {sys.argv[4]}: tried {tried}, full {full}, app died {died}, file left {left}")
