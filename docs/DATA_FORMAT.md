# Data format

How the app stores its data. One SQLite file, `jolokilo.db`, in the app's own folder. `PRAGMA user_version` is the version of the layout, now **1**; `PRAGMA application_id` is `0x4A4F4C4F` ("JOLO").

The code: [`lib/data/layout_v1.dart`](../lib/data/layout_v1.dart) creates the tables, [`lib/data/tables.dart`](../lib/data/tables.dart) names every column, [`lib/domain/model/records.dart`](../lib/domain/model/records.dart) holds the records the app works with. A test compares this page with the file.

## Rules for all tables

- **Ids** are 32 random signs (0-9, a-f), made on the phone, and never change. Exceptions: exercises and body parts of the app have a permanent readable key as id, such as `bench_press`; muscles, settings and the running rest are named by what they belong to.
- **Numbers are whole numbers** in the unit at the end of the column name. The file refuses anything else.

| Ending | Unit |
|---|---|
| `_g` | grams: 82.5 kg is 82500 |
| `_s` | seconds |
| `_m` | metres |
| `_utc_ms` | milliseconds since 1 January 1970, UTC |
| `_offset_min` | minutes the local clock was ahead of UTC |
| `_day` | calendar day as text, `2026-12-29` |

- **Moment:** three columns with the same beginning, for example `started_utc_ms`, `started_offset_min` and `started_day`. The day is the one at the place where it happened and does not change when the phone travels. What only the app itself compares, such as when a plan was made, has the `_utc_ms` column alone.
- **Yes or no** is 1 or 0. **Fixed choices** are stored by name; a stored name never changes.
- **Bin:** the columns `deleted_utc_ms` (since when; empty: not in the bin) and `deleted_with` (id of the thing it was deleted together with, for example the folder of a plan; empty: deleted by itself). Rows in the bin count nowhere. Parts that have no such columns, such as the sets of a workout in the bin, are hidden with their owner.
- **Nothing is counted in advance.** Sums, trends and "last time" are always computed from the sets.
- **No passwords and no tokens** in this file.
- `position` is the order in a list, starting at 0 (sets: at 1).

## Tables

### `exercise`

Exercises of the app, filled from its exercise list, and the user's own. **Bin**: yes.

| Column | Meaning |
|---|---|
| `id` | permanent key of an exercise of the app, or a random id |
| `own_name` | name of the user's own exercise; empty for one of the app, whose names are in the exercise list |
| `kind` | what is logged: `weight_reps`, `reps` or `seconds` |
| `equipment` | what it needs, as in the exercise list |
| `check_state` | how well its muscles were checked: `checked`, `guess`, `not_checked`; empty for the user's own |

### `exercise_muscle`

| Column | Meaning |
|---|---|
| `exercise_id` | the exercise |
| `muscle` | one of the 17 areas of the body picture, for example `front_shoulders`, or `neck` and `outer_hips`, which are not on the picture and not counted |
| `role` | `main`, `helping` or `light` |

### `folder`

**Bin**: yes, together with its plans.

| Column | Meaning |
|---|---|
| `id` | |
| `name` | |
| `position` | |
| `is_current` | "Training now"; at most one folder, and none in the bin |

### `plan`

**Bin**: yes.

| Column | Meaning |
|---|---|
| `id` | |
| `folder_id` | may be empty |
| `name` | |
| `position` | in its folder |
| `times_per_week` | for the planned muscles; 1 unless changed |
| `created_utc_ms` | |
| `archived_utc_ms` | in the archive since; empty: not in the archive |

### `plan_exercise`

| Column | Meaning |
|---|---|
| `id` | |
| `plan_id` | |
| `exercise_id` | an exercise can't be erased while a plan uses it |
| `position` | |
| `sets` | at least 1 |
| `weight_g` | empty if the kind of exercise has none |
| `reps`, `duration_s` | at most one of the two |
| `rest_s` | rest after each set |
| `weight_in_all_plans` | "Use this weight in all my plans"; it belongs to the exercise, so the app keeps it the same in every row of an exercise, also twice in a plan, in the archive and in the bin |
| `weight_changed_utc_ms` | when the user last changed the weight, the repetitions or the seconds here (the name is older than the rule) |

### `workout`

Everything in a workout is a copy. It stays as it was when plan, folder or exercise change; the ids only lead back and may become empty. **Bin**: yes, once it is finished.

| Column | Meaning |
|---|---|
| `id` | |
| `plan_id`, `folder_id` | where it came from |
| `plan_name`, `folder_name` | copies |
| `started_*` | moment |
| `ended_*` | moment; empty while it runs |
| `state` | `running` or `finished`; at most one is running |
| `note` | |

### `workout_exercise`

| Column | Meaning |
|---|---|
| `id` | |
| `workout_id` | |
| `exercise_id` | used only to find "last time"; may become empty |
| `exercise_name`, `kind` | copies; the name in the language the app had then |
| `position` | |
| `note` | |
| `planned_sets`, `planned_weight_g`, `planned_reps`, `planned_duration_s`, `planned_rest_s`, `planned_weight_changed_utc_ms` | copies from the plan; all empty for an exercise added during the workout |

### `workout_exercise_muscle`

Copy of the muscles at the start of the workout.

| Column | Meaning |
|---|---|
| `workout_exercise_id` | |
| `muscle`, `role` | as in `exercise_muscle` |

### `logged_set`

**Bin**: yes.

| Column | Meaning |
|---|---|
| `id` | |
| `workout_exercise_id` | |
| `position` | place in the exercise, from 1. Each place is taken only once, so a set logged by the button and by the notification is stored once. The app doesn't use the place of a removed set again, so there can be gaps; the number on the screen is counted |
| `weight_g` | empty if there was none |
| `reps`, `duration_s` | exactly one of the two |
| `logged_*` | moment |
| `is_warmup` | as the app computed it |
| `warmup_by_user` | what the user said about it; wins when not empty |
| `note` | |
| `logged_from` | `app`, `notification` or `watch` |

### `running_rest`

At most one per workout, and only while it runs.

| Column | Meaning |
|---|---|
| `workout_id` | |
| `logged_set_id` | the set it follows |
| `started_utc_ms`, `ends_utc_ms` | |

### `cardio_entry`

**Bin**: yes.

| Column | Meaning |
|---|---|
| `id` | |
| `activity` | `running`, `cycling`, `rowing`, `walking`, `swimming` or `other`; a name the app does not know is shown as "other" and kept |
| `done_*` | moment |
| `duration_s` | |
| `distance_m` | empty if not known |
| `note` | |

### `body_part`

What can be measured. **Bin**: yes.

| Column | Meaning |
|---|---|
| `id` | permanent key of one of the app, for example `weight`, or a random id |
| `own_name` | name if the user added it |
| `unit` | `g`, `mm` or `hundredth_percent` (17.5 % is 1750) |
| `position` | |

### `measurement`

**Bin**: yes.

| Column | Meaning |
|---|---|
| `id` | |
| `body_part_id` | |
| `value` | in the unit of the body part |
| `measured_*` | moment |

### `progress_test`

One change tried for some weeks. Belongs to its exercise: if an own exercise is erased for good, its progress tests and the answers about it (`progress_answer`) are erased with it.

| Column | Meaning |
|---|---|
| `id` | |
| `exercise_id` | |
| `plan_exercise_id` | the place in a plan that was changed; may become empty |
| `change` | what was tried |
| `sets_before`, `weight_before_g`, `reps_before`, `duration_before_s` | the plan before, to go back to |
| `sets_after`, `weight_after_g`, `reps_after`, `duration_after_s` | the plan during the test |
| `started_*` | moment |
| `ends_day` | planned last day |
| `ended_*` | moment; empty while it runs |
| `result` | what came out |
| `decision` | what the user did with it |

### `progress_answer`

A question the app asked, about an exercise or a muscle.

| Column | Meaning |
|---|---|
| `id` | |
| `exercise_id`, `muscle` | exactly one of the two |
| `question` | |
| `answer` | empty if the user did not want to answer |
| `asked_*` | moment |
| `ask_again_day` | from then on the app may ask again; empty: never |

### `careful_with`

| Column | Meaning |
|---|---|
| `id` | |
| `region` | what hurts, for example `lower_back` or `knee` |
| `since_day`, `until_day` | until: empty as long as it lasts |

### `setting`

| Column | Meaning |
|---|---|
| `key` | |
| `value_json` | the value as JSON. A setting that was never changed has no row |

`open_workout_exercise` holds the id of the exercise the user is at, only while a workout runs. `replaced_rest` holds, also only then, the rest that ran when the newest set was logged, so that it runs on if the set is taken back: `replaced_by` (id of that set) and, if there was a rest, `set`, `started_utc_ms` and `ends_utc_ms` as in `running_rest`.

`rest_starts_by_itself` and `rest_vibrates` are `"true"` or `"false"`, and on as long as they have no row. `asked_for_rest_signal` and `asked_for_exact_rest` say that the app has asked for these permissions and never does again.

`exercise_list_version` is not a setting of the user either; it says which exercise list was stored last.

### `backup_run`

| Column | Meaning |
|---|---|
| `id` | |
| `place` | where to |
| `finished_*` | moment |
| `failure` | short name of the reason; empty if it worked |

## Changing the layout

1. Write a new migration at the end of the list in [`lib/data/layout.dart`](../lib/data/layout.dart), in a file of its own. A migration that was in a build a person used is never changed again.
2. Android 7 brings SQLite 3.9: no upsert, no `RETURNING`, no renaming of columns, and `ALTER TABLE` can only add a column or rename a table. To change more, make the new table, copy the rows, drop the old table, rename the new one. Foreign keys are off during a migration and checked at its end.
3. Add a test that upgrades a filled database of every earlier version ([`test/data/update_test.dart`](../test/data/update_test.dart) shows how), and bring this page up to date.

What happens around it, in [`lib/data/database_opener.dart`](../lib/data/database_opener.dart): the file is checked, closed and copied to `copies-before-update/`, the copy is checked, then all missing migrations run in one transaction. If the copy fails, nothing runs. If a migration fails, the copy goes back into its place. The last three copies are kept. A file with a higher version than the app knows is not touched. If the file is missing or empty although there are copies, the app makes no new one: it says so, names the day of the newest copy that can be read and offers to use it. The copy itself stays.
