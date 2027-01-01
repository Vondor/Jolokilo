# The file of "Save as a file"

What the app writes under *More, My data, Save as a file*: everything the user stored, in one file that other programs can read. The code is in [`lib/data/export/`](../lib/data/export/export_file.dart); a test compares this page with a file.

It is not a backup in the sense of the app: Jolokilo itself can't read it back in. That comes with the backup (M3). It has no password.

## The file

One [JSON](https://www.rfc-editor.org/rfc/rfc8259) object in UTF-8, named `Jolokilo-2026-12-29.json`. Every entry of a list stands on a line of its own. A file that was cut off is no valid JSON, so a program that can read it has all of it; `counts` says it once more.

| Field | Meaning |
|---|---|
| `format` | always `jolokilo-export` |
| `format_version` | now **1**. The same number means that the names and meanings on this page hold. New lists and fields can come without a new number, so skip what you don't know |
| `exported_at` | when the file was made |
| `language` | `de`, `en` or `pl`: the language of the names of the app's own exercises in this file |
| `counts` | how many entries each list has, without the bin |
| `folders` to `backup_runs` | the lists below |
| `bin` | the same lists with what the user deleted and the app has not erased yet. **Leave it out when you count or draw something.** An entry that belongs to a deleted one, such as a set of a deleted workout, is here too |
| `settings` | what the user set in the app, by name. A setting that was never changed is missing. `exercise_list_version` and `backup_series` (numbers and file names of the backups) are the app's own, `backup_password` only says whether the backups have a password, and `backup_reminder_put_off` is the day on which the user last put off the reminder of the backup |

## Rules for all lists

- **Ids** are texts and never change, so two files of the same app can be compared. They link the lists: `sets.workout_exercise_id` leads to `workout_exercises.id`, and that one's `workout_id` to `workouts.id`. An id may lead to something in `bin`. `plan_id` and `exercise_id` of a workout can also lead to nothing in the file, if the plan or exercise was erased; the same id still means the same plan or exercise.
- **The unit stands at the end of the name.** All numbers are whole numbers.

| Ending | Meaning |
|---|---|
| `_g` | grams: 82.5 kg is `82500` |
| `_s` | seconds |
| `_m`, `_mm` | metres, millimetres |
| `_hundredth_percent` | 17.5 % is `1750` |
| `_at` | a time as in ISO 8601 with the clock of the place where it happened, `2026-12-24T23:50:00.000+01:00`. The first ten signs are the day there. Times that only the app needs are in UTC and end in `Z` |
| `_day` | a day, `2026-12-29` |

- An empty value is `null`. Yes or no is `true` or `false`.
- The order of the entries has no meaning. Sort by `position` or by the time.
- In `bin`, entries also have `deleted_at` and `deleted_with` (the id of the thing they were deleted together with). `deleted_at` is `null` if only the thing they belong to was deleted. `plan_exercises`, `workout_exercises` and their set goals have neither field: such an entry is in `bin` only because its plan or workout is, and that one has the time.
- Nothing is computed. Totals, maxima and trends have to be worked out from the sets.

## Opening it in a spreadsheet program

Texts are exactly what the user typed, with commas, quotes, line breaks and emojis. Importing the file as JSON (in Excel: *Data, Get Data, From JSON*) keeps them texts. **If you make a CSV file from it, take care:** a spreadsheet program takes a text that begins with `=`, `+`, `-` or `@` for a formula. Import such columns as text, or put a `'` before it. The app does not change these texts itself, because then the file would no longer hold what was typed.

A small example, sets with weight as a table, in Python:

```python
import csv, json, sys

data = json.load(open("Jolokilo-2026-12-29.json", encoding="utf-8"))
exercises = {it["id"]: it for it in data["workout_exercises"]}
rows = csv.writer(sys.stdout)
for it in data["sets"]:
    name = exercises[it["workout_exercise_id"]]["exercise_name"]
    if name[0] in "=+-@":
        name = "'" + name
    if it["weight_g"] is not None:
        rows.writerow([it["logged_at"][:10], name, it["weight_g"] / 1000, it["reps"]])
```

## The lists

What the values mean in detail is in [`DATA_FORMAT.md`](DATA_FORMAT.md); the names there are the same except for times.

### `folders`

`id`, `name`, `position`, `is_current` ("Training now").

### `plans`

`id`, `folder_id`, `name`, `position` in its folder, `times_per_week`, `created_at`, `archived_at` (in the archive since; `null`: not there).

### `plan_exercises`

What a plan asks for: `id`, `plan_id`, `exercise_id`, `position`, `sets`, `weight_g`, `reps` or `duration_s`, `rest_s`, `weight_in_all_plans`, `weight_changed_at` (when the user last changed weight, repetitions or seconds; `null`: never, also if they came with a shared plan).

The numbers are the goal of every set. If the exercise has entries in `plan_set_goals`, its sets differ, and here stand the numbers of the heaviest one.

### `plan_set_goals`

The goal of each set, only for exercises whose sets differ: `plan_exercise_id`, `position` (from 1), `weight_g`, `reps` or `duration_s`.

### `workouts`

`id`, `plan_id` and `folder_id` (may be `null`), `plan_name` and `folder_name` (as they were then), `state` (`running` or `finished`), `note`, `started_at`, `ended_at` (`null` while it runs).

### `workout_exercises`

The exercises of a workout, as they were then: `id`, `workout_id`, `exercise_id` (may be `null`), `exercise_name`, `kind` (`weight_reps`, `reps` or `seconds`), `position`, `note`, `planned_sets`, `planned_weight_g`, `planned_reps`, `planned_duration_s`, `planned_rest_s`, `planned_weight_changed_at`, `muscles`.

`muscles` is an object with the areas of the body and `main`, `helping` or `light`: `{"chest": "main", "triceps": "helping"}`.

### `workout_set_goals`

What the plan asked for in each set, only where the sets differed: `workout_exercise_id`, `position` (from 1), `weight_g`, `reps` or `duration_s`. Then the `planned_` numbers above are those of the heaviest set.

### `sets`

What was done: `id`, `workout_exercise_id`, `position` (from 1), `weight_g`, `reps` or `duration_s`, `is_warmup` as the app saw it, `warmup_by_user` (counts more if it is not `null`), `note`, `logged_from`, `logged_at`.

### `running_rests`

The rest that was running when the file was made: `workout_id`, `logged_set_id`, `started_at`, `ends_at`.

### `cardio`

`id`, `activity`, `duration_s`, `distance_m`, `note`, `done_at`.

### `body_parts`

What is measured: `id`, `own_name` (`null` for one of the app, whose `id` says what it is, such as `weight`), `unit` (`g`, `mm` or `hundredth_percent`), `position`.

### `measurements`

`id`, `body_part_id`, `measured_at` and the value, whose name has the unit: `value_g`, `value_mm` or `value_hundredth_percent`.

### `progress_tests`

One change tried for some weeks: `id`, `exercise_id`, `plan_exercise_id`, `change`, `sets_before`, `weight_before_g`, `reps_before`, `duration_before_s`, `sets_after`, `weight_after_g`, `reps_after`, `duration_after_s`, `started_at`, `ends_day`, `ended_at`, `result`, `decision`.

### `progress_answers`

Questions the app asked: `id`, `exercise_id` or `muscle`, `question`, `answer`, `asked_at`, `ask_again_day`.

### `careful_with`

What hurts: `id`, `region`, `since_day`, `until_day`.

### `exercises`

All exercises, the app's and the user's own: `id`, `name`, `own_name` (`null` for one of the app), `kind`, `equipment`, `check_state` (how well its muscles were checked), `muscles` as above.

### `backup_runs`

`id`, `place`, `finished_at`, `failure` (`null` if it worked).
