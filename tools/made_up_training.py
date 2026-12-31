# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Eight weeks of made-up training, called by check_move_to_store.py.

Goes into a database of the app that has just made its first plans, so that the
workouts are those of real plans. Afterwards every table has rows, except the
one for a rest that runs: the app only gets a backup back between workouts.
"""

import json
import sqlite3
from datetime import datetime, timedelta, timezone

WEEKS = 8
# An hour ahead of UTC.
OFFSET = 60
HOUR = 3_600_000
OWN = "own-exercise"


def add(database, table, **row):
    marks = ", ".join("?" * len(row))
    database.execute(
        f"INSERT INTO {table} ({', '.join(row)}) VALUES ({marks})", list(row.values())
    )


def day_of(utc_ms, days=0):
    there = datetime.fromtimestamp(utc_ms / 1000, timezone.utc) + timedelta(minutes=OFFSET)
    return (there + timedelta(days=days)).strftime("%Y-%m-%d")


def moment(name, utc_ms):
    return {
        f"{name}_utc_ms": utc_ms,
        f"{name}_offset_min": OFFSET,
        f"{name}_day": day_of(utc_ms),
    }


def fill(file, now_ms):
    """Everything lies before `now_ms`, the time of the phone."""
    database = sqlite3.connect(file)
    database.row_factory = sqlite3.Row
    with database:
        database.execute("PRAGMA foreign_keys = ON")
        plans_and_folders(database, now_ms)
        workouts(database, now_ms)
        cardio_and_body(database, now_ms)
        questions(database, now_ms)
        settings(database)
    database.close()


def ago(now_ms, days):
    return now_ms - days * 24 * HOUR


def plans_and_folders(database, now_ms):
    add(database, "exercise", id=OWN, own_name="Sled „Übung ł“ 💪", kind="weight_reps",
        equipment="other")
    for muscle, role in [("front_thighs", "main"), ("glutes", "helping")]:
        add(database, "exercise_muscle", exercise_id=OWN, muscle=muscle, role=role)
    database.execute(
        "UPDATE plan_exercise SET weight_g = 40000 + position * 2500, "
        "weight_changed_utc_ms = ? WHERE exercise_id IN "
        "(SELECT id FROM exercise WHERE kind = 'weight_reps')",
        (ago(now_ms, 7),),
    )
    (legs,) = database.execute("SELECT id FROM plan ORDER BY position DESC LIMIT 1").fetchone()
    add(database, "plan_exercise", id="pe-own", plan_id=legs, exercise_id=OWN, position=99,
        sets=3, weight_g=62_500, reps=12, rest_s=90, weight_in_all_plans=1)
    # Its sets differ, and the plan has the numbers of the heaviest one.
    for place, (weight, reps) in enumerate([(45_000, 15), (55_000, 12), (62_500, 12)], start=1):
        add(database, "plan_set_goal", plan_exercise_id="pe-own", position=place,
            weight_g=weight, reps=reps)

    made, gone = ago(now_ms, 100), ago(now_ms, 3)
    add(database, "folder", id="f-old", name="Last summer", position=8, is_current=0)
    add(database, "folder", id="f-bin", name="Tried once", position=9, is_current=0,
        deleted_utc_ms=gone)
    for plan in [
        {"id": "p-old", "folder_id": "f-old", "name": "Hotel room"},
        {"id": "p-archive", "folder_id": "f-old", "name": "Beginner", "archived_utc_ms": made},
        {"id": "p-bin", "folder_id": "f-bin", "name": "Too long",
         "deleted_utc_ms": gone, "deleted_with": "f-bin"},
    ]:
        add(database, "plan", position=0, times_per_week=2, created_utc_ms=made, **plan)
        add(database, "plan_exercise", id=f"pe-{plan['id']}", plan_id=plan["id"],
            exercise_id="squat", position=0, sets=4, reps=10, rest_s=120, weight_in_all_plans=0)


def workouts(database, now_ms):
    """Three a week, each with the plan that comes next, the last one yesterday."""
    plans = database.execute(
        "SELECT plan.*, folder.name AS folder_name FROM plan JOIN folder "
        "ON folder.id = folder_id WHERE is_current = 1 ORDER BY plan.position"
    ).fetchall()
    count = WEEKS * 3
    for n in range(count):
        plan = plans[n % len(plans)]
        started = ago(now_ms, 1 + (count - 1 - n) * 7 // 3)
        workout = f"w{n:02}"
        in_bin = {"deleted_utc_ms": ago(now_ms, 2)} if n == 4 else {}
        add(database, "workout", id=workout, plan_id=plan["id"], folder_id=plan["folder_id"],
            plan_name=plan["name"], folder_name=plan["folder_name"], state="finished",
            note="Slept badly" if n % 5 == 0 else None, **moment("started", started),
            **moment("ended", started + HOUR), **in_bin)
        exercises = database.execute(
            "SELECT plan_exercise.*, own_name, kind FROM plan_exercise JOIN exercise "
            "ON exercise.id = exercise_id WHERE plan_id = ? ORDER BY position",
            (plan["id"],),
        ).fetchall()
        for place, it in enumerate(exercises):
            exercise = f"{workout}-{place}"
            add(database, "workout_exercise", id=exercise, workout_id=workout,
                exercise_id=it["exercise_id"],
                exercise_name=it["own_name"] or it["exercise_id"].replace("_", " ").capitalize(),
                kind=it["kind"], position=place, note="Seat 4" if place == 1 else None,
                planned_sets=it["sets"], planned_weight_g=it["weight_g"],
                planned_reps=it["reps"], planned_duration_s=it["duration_s"],
                planned_rest_s=it["rest_s"])
            database.execute(
                "INSERT INTO workout_exercise_muscle SELECT ?, muscle, role "
                "FROM exercise_muscle WHERE exercise_id = ?",
                (exercise, it["exercise_id"]),
            )
            database.execute(
                "INSERT INTO workout_set_goal SELECT ?, position, weight_g, reps, duration_s "
                "FROM plan_set_goal WHERE plan_exercise_id = ?",
                (exercise, it["id"]),
            )
            sets(database, exercise, it, started + place * 8 * 60_000, week=n // 3,
                 removed=place == n % 5)


def sets(database, exercise, planned, started, week, removed):
    """A bit more weight every week, and sometimes a set that was taken out."""
    has_weight = planned["kind"] == "weight_reps"
    for place in range(1, planned["sets"] + 1 + removed):
        is_warmup = has_weight and place == 1
        weight = (planned["weight_g"] or 40_000) - (WEEKS - 1 - week) * 1250
        in_bin = {"deleted_utc_ms": started + HOUR} if place > planned["sets"] else {}
        if planned["kind"] == "seconds":
            effort = {"duration_s": 40 + week}
        else:
            effort = {"reps": 10 - place % 3}
        add(database, "logged_set", id=f"{exercise}-{place}", workout_exercise_id=exercise,
            position=place, weight_g=(weight // 2 if is_warmup else weight) if has_weight else None,
            is_warmup=int(is_warmup), warmup_by_user=1 if is_warmup and week == 2 else None,
            note="Slow" if place == 2 and week == 3 else None,
            logged_from="notification" if place == 3 else "app",
            **effort, **moment("logged", started + place * 120_000), **in_bin)


def cardio_and_body(database, now_ms):
    add(database, "body_part", id="weight", unit="g", position=0)
    add(database, "body_part", id="b-own", own_name="Left upper arm", unit="mm", position=1)
    for week in range(WEEKS):
        when = ago(now_ms, 2 + week * 7)
        add(database, "cardio_entry", id=f"c{week}", activity=["running", "rowing"][week % 2],
            duration_s=1800 + week * 60, distance_m=5000 if week % 2 == 0 else None,
            note="Rain" if week == 1 else None, **moment("done", when),
            **({"deleted_utc_ms": ago(now_ms, 1)} if week == 3 else {}))
        for part, value in [("weight", 81_300 + week * 200), ("b-own", 352 - week)]:
            add(database, "measurement", id=f"m-{part}-{week}", body_part_id=part, value=value,
                **moment("measured", when),
                **({"deleted_utc_ms": ago(now_ms, 1)} if week == 5 else {}))


def questions(database, now_ms):
    started = ago(now_ms, 20)
    add(database, "progress_test", id="t", exercise_id="squat", plan_exercise_id="pe-p-old",
        change="more_sets", sets_before=3, reps_before=10, sets_after=4, reps_after=10,
        ends_day=day_of(started, days=28), **moment("started", started))
    add(database, "progress_answer", id="a", muscle="chest", question="sleep", answer="yes",
        ask_again_day=day_of(now_ms, days=30), **moment("asked", started))
    add(database, "careful_with", id="k", region="knee", since_day=day_of(started))


def settings(database):
    for key, value in {
        "look": "dark",
        "rest_vibrates": "false",
        "muscle_limits": {"enough_from": 8, "enough_up_to": 16},
    }.items():
        add(database, "setting", key=key, value_json=json.dumps(value))


def everything(file):
    """Every row of every table, in the order in which they were stored."""
    database = sqlite3.connect(file)
    database.row_factory = sqlite3.Row
    tables = [
        name
        for (name,) in database.execute(
            "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name"
        )
        if name not in ("android_metadata", "sqlite_sequence")
    ]
    found = {
        table: [dict(it) for it in database.execute(f"SELECT rowid, * FROM {table} ORDER BY rowid")]
        for table in tables
    }
    database.close()
    return found


# What says something about the app on this phone and not about the training,
# see `Backups.settingsOfPhone`, and the time things have been in the bin, which
# goes on while the check runs.
OF_THE_APP = {
    "backup",
    "backup_series",
    "asked_for_rest_signal",
    "asked_for_exact_rest",
    "bin_time",
}


def training(found):
    """All of `everything` that has to be the same in both apps."""
    rows = {table: list(it) for table, it in found.items() if table != "backup_run"}
    # Without the place in the table: a setting can be stored anew.
    rows["setting"] = sorted(
        (it["key"], it["value_json"]) for it in rows["setting"] if it["key"] not in OF_THE_APP
    )
    return rows


def in_the_bin(found):
    """Since when each thing is in there, and the milliseconds that count."""
    for it in found["setting"]:
        if it["key"] == "bin_time":
            return json.loads(it["value_json"])["things"]
    return {}


def bin_goes_on(before, after):
    """Whether the four weeks of everything in the bin run on, not anew."""
    return before.keys() == after.keys() and all(
        since == after[it][0] and 0 <= after[it][1] - counted < HOUR
        for it, (since, counted) in before.items()
    )


def differences(before, after):
    for table in sorted(before.keys() | after.keys()):
        old, new = before.get(table), after.get(table)
        if old is None or new is None:
            yield f"{table}: only in one of the two"
        elif len(old) != len(new):
            yield f"{table}: {len(old)} rows before, {len(new)} after"
        else:
            yield from (f"{table}: {a} is now {b}" for a, b in zip(old, new) if a != b)
