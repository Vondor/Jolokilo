#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Installs one build over the one before it and looks whether all data stays.

    python3 tools/check_update.py before.apk new.apk

Needs a running emulator without the app that allows `adb root`. The build
before gets a made-up plan, a finished and a running workout, cardio and a
setting; after the update every row has to be there unchanged, and the app has
to open without a complaint. A table that the build before does not have yet is
left out. A step that changes the layout of the database on purpose changes the
expectation here, too: a new table gets rows in ROWS.
"""

import re
import sqlite3
import sys
import time

from check_on_emulator import adb, install, is_shown, shell, wait_for
from emulator_database import DatabaseCheck, become_root

NOW = 1_798_500_000_000
DAY = "2026-12-29"
# Three sets that differ; the exercise itself has the numbers of the heaviest.
GOALS = [
    {"position": 1, "weight_g": 60_000, "reps": 12},
    {"position": 2, "weight_g": 72_500, "reps": 10},
    {"position": 3, "weight_g": 82_500, "reps": 8},
]
# Table -> its key, if that is not only the first column of its rows.
KEYS = {
    "plan_set_goal": ("plan_exercise_id", "position"),
    "workout_set_goal": ("workout_exercise_id", "position"),
}
# Table -> rows.
ROWS = {
    "folder": [{"id": "f", "name": "Winter", "position": 0, "is_current": 1}],
    "plan": [{"id": "p", "folder_id": "f", "name": "Push „A“ 💪", "position": 0,
              "times_per_week": 2, "created_utc_ms": NOW}],
    "plan_exercise": [{"id": "pe", "plan_id": "p", "exercise_id": "bench_press", "position": 0,
                       "sets": 3, "weight_g": 82_500, "reps": 8, "rest_s": 120,
                       "weight_in_all_plans": 0}],
    # Since layout version 2.
    "plan_set_goal": [{"plan_exercise_id": "pe", **goal} for goal in GOALS],
    "workout": [
        {"id": "w1", "plan_id": "p", "folder_id": "f", "plan_name": "Push „A“ 💪",
         "folder_name": "Winter", "state": "finished", "note": "Gut geschlafen",
         "started_utc_ms": NOW, "started_offset_min": 60, "started_day": DAY,
         "ended_utc_ms": NOW + 3_600_000, "ended_offset_min": 60, "ended_day": DAY},
        {"id": "w2", "plan_id": "p", "folder_id": "f", "plan_name": "Push „A“ 💪",
         "folder_name": "Winter", "state": "running", "started_utc_ms": NOW + 7_200_000,
         "started_offset_min": 60, "started_day": DAY},
    ],
    "workout_exercise": [
        {"id": f"we{n}", "workout_id": f"w{n}", "exercise_id": "bench_press",
         "exercise_name": "Bench press", "kind": "weight_reps", "position": 0, "note": "Bank 3",
         "planned_sets": 3, "planned_weight_g": 82_500, "planned_reps": 8, "planned_rest_s": 120}
        for n in (1, 2)
    ],
    # Since layout version 2.
    "workout_set_goal": [
        {"workout_exercise_id": f"we{n}", **goal} for n in (1, 2) for goal in GOALS
    ],
    "logged_set": [
        {"id": f"s{n}{i}", "workout_exercise_id": f"we{n}", "position": i, "weight_g": 82_500,
         "reps": 9 - i, "is_warmup": 0, "logged_from": "app", "logged_utc_ms": NOW + i * 1000,
         "logged_offset_min": 60, "logged_day": DAY}
        for n in (1, 2) for i in (1, 2, 3)
    ],
    "cardio_entry": [{"id": "c", "activity": "running", "duration_s": 1800, "distance_m": 5000,
                      "done_utc_ms": NOW, "done_offset_min": 60, "done_day": DAY}],
    "setting": [{"key": "kept", "value_json": '"ä"'}],
}


def rows_for(database):
    """ROWS without the tables that this database does not have."""
    tables = {name for (name,) in database.execute(
        "SELECT name FROM sqlite_master WHERE type = 'table'"
    )}
    return {table: rows for table, rows in ROWS.items() if table in tables}


def layout_version(file):
    database = sqlite3.connect(file)
    version = database.execute("PRAGMA user_version").fetchone()[0]
    database.close()
    return version


def fill(file):
    """Puts the rows in and returns them as the database gives them back."""
    database = sqlite3.connect(file)
    with database:
        database.execute("PRAGMA foreign_keys = ON")
        for table, rows in rows_for(database).items():
            for row in rows:
                marks = ", ".join("?" * len(row))
                database.execute(
                    f"INSERT INTO {table} ({', '.join(row)}) VALUES ({marks})", list(row.values())
                )
    database.close()
    return read(file)


def read(file):
    """(table, *key) -> all columns of the rows that `fill` has put in."""
    database = sqlite3.connect(file)
    database.row_factory = sqlite3.Row
    if database.execute("PRAGMA quick_check").fetchone()[0] != "ok":
        sys.exit("FAILED  the database is damaged")
    found = {}
    for table, rows in rows_for(database).items():
        key = KEYS.get(table, (next(iter(rows[0])),))
        for row in rows:
            values = [row[column] for column in key]
            where = " AND ".join(f"{column} = ?" for column in key)
            for it in database.execute(f"SELECT * FROM {table} WHERE {where}", values):
                found[table, *values] = dict(it)
    database.close()
    return found


def losses(before, after):
    """What is different; columns that are new do not count."""
    for place, row in before.items():
        if place not in after:
            yield f"{place} is gone"
            continue
        for column, value in row.items():
            if column not in after[place]:
                yield f"{place}: {column} is gone"
            elif after[place][column] != value:
                yield f"{place}: {column} was {value!r}, now {after[place][column]!r}"


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    before_apk, new_apk = sys.argv[1:]

    others = set(shell("pm list packages").split())
    install(before_apk)
    installed = set(shell("pm list packages").split()) - others
    if len(installed) != 1:
        sys.exit(f"FAILED  expected one new app, found {installed or 'none'}")
    app_id = installed.pop().removeprefix("package:")

    def version():
        return int(re.search(r"versionCode=(\d+)", shell(f"dumpsys package {app_id}"))[1])

    def start():
        shell(f"monkey -p {app_id} -c android.intent.category.LAUNCHER 1")
        wait_for("the app starts", lambda: is_shown(app_id))
        # Flutter's first frame and the database.
        time.sleep(10)

    become_root(adb)
    database = DatabaseCheck(adb, app_id, start)
    old_code = version()
    start()
    file = database.pull("filled.db")
    filled = fill(file)
    left_out = sorted(ROWS.keys() - {table for table, *_ in filled})
    if left_out:
        print(f"not in the build before, so left out: {', '.join(left_out)}")
    database.push(file)
    # The old build has to accept the data; what it changes is its own business.
    start()
    file = database.pull("before.db")
    kept = read(file)
    old_layout = layout_version(file)
    if kept.keys() != filled.keys():
        sys.exit("FAILED  the build before does not keep its own data")

    # -r is what a tap on the new file does: it goes over the old one.
    install("-r", new_apk)
    new_code = version()
    if new_code <= old_code:
        sys.exit(f"FAILED  version code {new_code} after {old_code}")
    database.clear_log()
    start()
    if not is_shown(app_id):
        sys.exit("FAILED  the app closed again")
    log = shell("logcat -d")
    file = database.pull("after.db")
    after = read(file)

    problems = list(losses(kept, after)) + database.problems()
    problems += [
        line
        for line in log.splitlines()
        if re.search(rf"E/flutter|E flutter|ANR in {re.escape(app_id)}", line)
        or f"Process: {app_id}" in line
    ]
    if problems:
        sys.exit("FAILED  after the update:\n" + "\n".join(problems[:20]))
    print(f"PASSED  {old_code} -> {new_code}: all {len(kept)} rows are still there")
    print(f"layout version {old_layout} -> {layout_version(file)}")


if __name__ == "__main__":
    main()
