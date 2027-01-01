# Data format

How the app stores its data. One SQLite file, `jolokilo.db`, in the app's own folder. `PRAGMA user_version` is the version of the layout, now **2**; `PRAGMA application_id` is `0x4A4F4C4F` ("JOLO").

The code: [`lib/data/layout_v1.dart`](../lib/data/layout_v1.dart) creates the tables, [`lib/data/layout_v2.dart`](../lib/data/layout_v2.dart) adds the goals of single sets, [`lib/data/tables.dart`](../lib/data/tables.dart) names every column, [`lib/domain/model/records.dart`](../lib/domain/model/records.dart) holds the records the app works with. A test compares this page with the file.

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
- **Bin:** the columns `deleted_utc_ms` (since when; empty: not in the bin) and `deleted_with` (id of the thing it was deleted together with, for example the folder of a plan; empty: deleted by itself). Rows in the bin count nowhere. Parts that have no such columns, such as the sets of a workout in the bin, are hidden with their owner. How long they stay: "[The bin](#the-bin)" below.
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
| `weight_g` | empty if the kind of exercise has none. The goal of every set; if the sets differ, that of the heaviest one, see `plan_set_goal` |
| `reps`, `duration_s` | at most one of the two; they belong to `weight_g` |
| `rest_s` | rest after each set |
| `weight_in_all_plans` | "Use this weight in all my plans"; a row whose sets differ neither gives its weight nor gets one. The switch belongs to the exercise, so the app keeps it the same in every row of an exercise, also twice in a plan, in the archive and in the bin |
| `weight_changed_utc_ms` | when the user last changed the weight, the repetitions or the seconds here, of the exercise or of one of its sets. Only another number of sets is no such change (the name is older than the rule). Empty: never, also for a weight that came by itself from "Use this weight in all my plans". The one fixed value `-2208988800000` (1 January 1900) is no time but a mark: a weight here came with a shared plan and the user hasn't changed these numbers, so it is not given on to new places. No page and no "Save as a file" shows it, a workout doesn't copy it, a backup keeps it |

### `plan_set_goal`

A goal for each set, **only if the sets of an exercise differ** (D-059), as in a pyramid. Without rows here the numbers in `plan_exercise` hold for all its sets, as they always did.

| Column | Meaning |
|---|---|
| `plan_exercise_id` | erased with it |
| `position` | which set, from 1; each place once |
| `weight_g` | as in `plan_exercise` |
| `reps`, `duration_s` | as in `plan_exercise` |

If the sets differ, the app writes a row for each of them and puts the numbers of the **heaviest set** into `plan_exercise`: most weight, then most repetitions or seconds, then the earlier one. So whatever needs a single number has one that one of the sets really has. Only `Writer.setGoals` and, for a new place, `Writer.addWithGoals` ([`plan_goals.dart`](../lib/data/plans/plan_goals.dart)) write these numbers, so that both always fit.

Reading never fails because of these rows: a set without one has the numbers of `plan_exercise`, and one for a set beyond `sets` counts for nothing.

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
| `planned_sets`, `planned_weight_g`, `planned_reps`, `planned_duration_s`, `planned_rest_s`, `planned_weight_changed_utc_ms` | copies from the plan; all empty for an exercise added during the workout. If the sets differ, the numbers are those of the heaviest one |

### `workout_set_goal`

Copy of `plan_set_goal` at the start of the workout, with the same rules.

| Column | Meaning |
|---|---|
| `workout_exercise_id` | erased with it |
| `position`, `weight_g`, `reps`, `duration_s` | as in `plan_set_goal` |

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
| `id` | permanent key of one of the app, for example `weight` (all of them: `BodyMeasure`), or a random id. The row is made with its first measurement and is never in the bin. One the user added is erased with the last of its measurements |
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
| `measured_*` | moment. If the user chose another day than today, nobody knows the time: then it is 12:00 on that day |

### `progress_test`

One change tried for some weeks, at one place in a plan. A test that changes several plans has one row for each, with the same `started_*`; they are ended together. Belongs to its exercise: if an own exercise is erased for good, its progress tests and the answers about it (`progress_answer`) are erased with it.

| Column | Meaning |
|---|---|
| `id` | |
| `exercise_id` | |
| `plan_exercise_id` | the place in a plan that was changed; may become empty. Empty from the start if no plan had the exercise |
| `change` | what was tried: `more_sets`, `more_weight`, `fewer_sets` or `longer_sets` |
| `sets_before`, `weight_before_g`, `reps_before`, `duration_before_s` | the plan before, to go back to. Without a plan what was last done |
| `sets_after`, `weight_after_g`, `reps_after`, `duration_after_s` | the plan during the test |
| `started_*` | moment |
| `ends_day` | planned last day |
| `ended_*` | moment; empty while it runs |
| `result` | what came out: `better`, `worse` or `cannot_tell`; empty if it was stopped early |
| `decision` | what the user did with it: `keep`, `back`, or `wrong_clock` if the app ended it because it was started with a clock that was ahead |

### `progress_answer`

A question the app asked, about an exercise or a muscle.

| Column | Meaning |
|---|---|
| `id` | |
| `exercise_id`, `muscle` | exactly one of the two |
| `question` | |
| `answer` | empty if the user did not want to answer or put it off; `fine` for "I'm fine with this". For the question `why_weaker`: `pain`, `ill_or_break`, `sleep_stress_food`, `on_purpose`, `unknown`, and `pain_over` once the user says that it no longer hurts. For the question `maybe_too_much`, about a muscle: `fine`, `lighter_week` (7 days from `asked_day` on), `lighter_week_ended` if it was ended early |
| `asked_*` | moment |
| `ask_again_day` | from then on the app may ask again; empty: never |

### `careful_with`

| Column | Meaning |
|---|---|
| `id` | |
| `region` | what hurts: `lower_back`, `knee`, `shoulder`, `elbow`, `hip` or `other`. An app that doesn't know a value treats it like `other` |
| `since_day`, `until_day` | until: empty as long as it lasts |

### `setting`

| Column | Meaning |
|---|---|
| `key` | |
| `value_json` | the value as JSON. A setting that was never changed has no row |

`open_workout_exercise` holds the id of the exercise the user is at, only while a workout runs. `replaced_rest` holds, also only then, the rest that ran when the newest set was logged, so that it runs on if the set is taken back: `replaced_by` (id of that set) and, if there was a rest, `set`, `started_utc_ms` and `ends_utc_ms` as in `running_rest`.

`rest_starts_by_itself` and `rest_vibrates` are `"true"` or `"false"`, and on as long as they have no row. `asked_for_rest_signal` and `asked_for_exact_rest` say that the app has asked for these permissions and never does again.

`ai` says whether the user's own AI is on and what it may see: `"off"`, or `"on"` followed by any of `plans`, `workouts`, `body`, such as `"on,plans,workouts"`. Without a row it is off. Whatever stored state takes the place of the database comes without this row, so AI is off until the user turns it on again: "Use this copy" (a copy from an update, or from a backup that was cut off), a restored backup, also one restored while the database can't be opened, and the state from before a restore. `DatabaseFiles.putBack`, the only way back, sees to it before the exchange. Only an update that fails is taken back without it, since that is what the user had a moment ago (D-055).

`muscle_limits` holds the user's own limits for the sets a week, for all muscles: `enough_from` and `enough_up_to`, whole numbers, both still "enough" ([`MUSCLE_RULES.md`](MUSCLE_RULES.md)). Without a row 10 and 20 hold.

`exercise_list_version` is not a setting of the user either; it says which exercise list was stored last.

`backup_series` is about the backups, see "[The backup file](#the-backup-file)": `series`, `last_number`, and `unchecked`, the names of backups that were not read back yet; it is missing if there are none. Only while the backups go to a Nextcloud, `seen` says what was found in each of them when it was read whole, by its name: `bytes`, `lock` (salt and cost of the key it needs; missing without a password), `ours` if the app has put it there itself (only such are ever deleted there), and `bad` if it is not one of the good ones; `seen_at` is the `mark` of the sign-in and the folder it was read with, a random text that names nobody. With another sign-in or another folder there `seen` counts for nothing.

`backup_password` is `true` if the backups have a password; no row means none. Neither the password nor its key is in the database, see "[A backup with a password](#a-backup-with-a-password)".

`bin_time` is the time things have been in the bin, see "[The bin](#the-bin)". It is there only while something is in the bin.

`backup` says whether this phone backs up by itself, see [`backup_job.dart`](../lib/app/backup_job.dart): `on`; `place`, `nextcloud` if the backups go to the user's own Nextcloud, missing for the folder on the phone (which Nextcloud and the sign-in are not in the database, see "[The sign-in to a Nextcloud](#the-sign-in-to-a-nextcloud)"); `covers`, what was in the last good backup: the ids of the newest finished workout and cardio entry, and a checksum (FNV-1a, 64 bits) over every row and column of the training, plans and body data in their order ([`content.dart`](../lib/data/backup/content.dart)). An update that adds a table changes it, so one more backup is made after it; `covers_salt`, the salt of the key it is locked with, missing without a password; `waiting_since_utc_ms`, since when something newer waits; `choosing`, only while Android's window for the folder is open; `ask`, after an older state took the place of a lost database, until the user has said whether the backup goes on; `leaves`, after it was turned off, until the app has noted that the sign-in has to be given back. No row means off.

`backup_reminder_put_off` is the day on which the user last put off "No backup for a week", such as `"2026-12-29"`. The reminder stays away for seven days from then (D-056). `backup_password_put_off` is the same for "No backups without your password": a week of its own, and it goes whenever a password is set or removed.

### `backup_run`

| Column | Meaning |
|---|---|
| `id` | |
| `place` | where to: `folder` on the phone, or `nextcloud` |
| `finished_*` | moment |
| `failure` | short name of the reason; empty if it worked. `place_full`, `place_gone` (choose it again), `place_failed`, `place_offline` (could not be reached; several in a row are stored as one), `place_refused` (the app may not use the files there), `place_missing` (the folder in the Nextcloud was there and is gone), `place_no_folder` (a file is in its way, or the server refuses the name), `place_read_only` (it is shared without the right to change it), `not_as_written` (reading it back gave something else), `phone_full`, `database_damaged`, `failed` |

## The bin

[`lib/data/bin/bin_store.dart`](../lib/data/bin/bin_store.dart) is the only place that erases what the user deleted, always in one transaction. It looks at every start of the app and whenever the app comes back to the front.

**How the four weeks are counted.** Nothing on the phone can tell a long holiday from a clock that jumped, so the bin does not compare two dates that are four weeks apart. It adds up the time from one look to the next, for each thing by itself, in `bin_time`: `last_look_utc_ms`, and in `things` for each one `deleted_utc_ms` and the milliseconds counted so far.

1. A look adds the time since the last one, but at most **7 days**. For something that is new in the bin, "the last one" is when it was deleted.
2. If the clock went back, all it went back is taken away, down to zero.
3. A thing is erased at the first look at which it has **28 days**. "gone in 5 days" is what is missing to that, rounded up.

With a clock that is right, nothing is erased before 28 real days, and whoever opens the app at least every 7 days gets exactly that: things go at the first start on or after day 28.

Whoever opens it more rarely keeps things longer. Of each gap, what is over 7 days does not count: a gap of 7 days and 5 hours makes it 28 days and 5 hours, and the thing goes at the first start after that. Only a look every two weeks makes it eight weeks.

**What a wrong clock can do.** Setting the clock back never brings anything closer to being erased. Setting it forward does, by at most 7 days each time, whether that makes it wrong or right again. So something can go after 28 real days less 7 for each time the clock was set forward while it was in the bin:

| The clock is | What it costs |
|---|---|
| behind when something is deleted or while it is in the bin, then right | up to 7 days, and they stay lost: gone after 21 days at the earliest. If this happens again and again, it is still 7 days in all |
| ahead | up to 7 days while it is ahead: what has 21 days or more can go at once |
| ahead, then right again | nothing for what is still there: the days are taken away again. If it was more than 7 days ahead, things stay longer; at worst their four weeks start anew. What was erased meanwhile is gone |
| behind, then right, and later ahead | up to 14 days: gone after 14 days at the earliest. It is never more as long as the clock is set right between two wrong settings |
| ahead, and then further ahead without being right in between | up to 7 days each time. After four times, with the app opened after each, everything can be gone |

So one wrong setting never empties the bin: whatever has been in it for less than 21 days stays. A gap in which nobody opened the app looks the same as a clock that was set forward, and adds 7 days, too.

If `bin_time` can't be read, everything counts as new in the bin: from when it was deleted, at most 7 days.

**What waits.** An own exercise does not go, and its time does not run, while a plan outside the bin has it. It runs from the last look at which such a plan had it. If only plans in the bin have it, it goes with the last of them. A workout does not go before the sets that were removed from it on their own. A body part the user added has no line of its own in the bin; it goes with the last of its measurements.

**What stays of an erased plan or exercise.** Workouts have their own copies of names, numbers and muscles, but "last time" and the next plan need to know that two workouts had the same plan or exercise. So as long as a workout leads to it, an empty row stays: the id, `-` as name, `erased` in `deleted_with`, and for a plan its folder and place. Its exercises, muscles, tests and answers are gone. The row is on no page and not in "Save as a file", and goes when the last such workout is erased.

A copy made before an update, in `copies-before-update/`, or `jolokilo.db.before-backup` after a backup that was cut off, can still hold what was erased since.

## The backup file

[`lib/data/backup/`](../lib/data/backup/backups.dart) makes, checks and restores backups. The place they lie at knows nothing about their content ([`backup_place.dart`](../lib/platform/backup/backup_place.dart)).

**The form.** One file, `jolokilo-2026-12-29-18.05-1a2b3c4d-12.jolokilo`: local day and time, the first 8 signs of the series, the number. In it, without gaps:

| Part | Content |
|---|---|
| 1st line | `JOLOKILO-BACKUP 1`; the number is the version of this form |
| 2nd line | JSON of at most 4 KB with the first line: `app` (`jolokilo`, the same in the test build), `layout` (`user_version` of the database), `made_utc_ms` and `made_offset_min`, `series`, `number`, `plans` and `workouts` (without the bin; cardio counts as a workout), `protection` (`none`, or see [below](#a-backup-with-a-password)), `database_bytes` |
| Database | the SQLite file as it is, `database_bytes` long |
| Last line | CRC-32 of everything before it, 8 signs `0-9a-f` |

Lines end with one byte, 10. An app that does not know the value of `protection` says "newer" and changes nothing. The checksum finds damage. It can't show that somebody changed the file on purpose, so nothing is trusted because of it. Files over 500 MB are neither made nor read.

**Making.** First all pages of the database are read and a checked copy is put beside it, `jolokilo.db.before-backup`. This happens without a statement on the connection in use, because Android deletes the whole database when such a statement meets a damaged page. If the database is damaged, nothing more is done and nothing is written, not even to `backup_run`. The copy goes when the backup is done and all pages could be read again. If it is still there and the database is gone, the next start offers it like a copy from before an update.

That copy is also what goes into the backup. Nobody is locked out while it is made: the database and what SQLite keeps beside it are copied and then compared with the original, byte for byte, and if something was stored meanwhile, it is copied again. Only after five times without success nobody can write during the next one (no other connection may even read then: on Android every transaction locks readers out). So a backup holds what was there when it began. The file goes to the place, is read back and compared byte by byte. If anything is wrong, no older good backup is touched. A backup that could not be read back stays, because it may be good, but only the last 3 of those do. A place that does not answer within 2 minutes, and 10 seconds more for each MB, has failed. A Nextcloud gets more: it gives up by itself (90 seconds for each question, 40 seconds more for each MB), and the time around that is longer than all it can try in one step.

**Which ones go.** Not by the clock. The setting `backup_series` holds a random `series` and the last number. After a good backup, the ten newest good ones of the same series stay, by number, and older good ones are deleted. Each is read whole before that, in a Nextcloud only if that was not done before with this name and size since the sign-in (`seen`, D-065); what that means with a password stands [below](#a-backup-with-a-password). In a Nextcloud only those go that the app has put there itself since the sign-in, which `ours` or, if the app never heard that the upload had arrived, `unchecked` says: people collect backups there by hand, and nothing tells them from ours; so after signing in again up to ten older ones stay. Damaged files, other series and everything else stay, whatever they are called. A new database starts a new series, and so does every older state that takes over: a restored backup, a copy from before a restore, and a copy that replaces a damaged or missing database. So an app that lost its data can't push out the backups of it, and two phones can use one place. The price: after a restore, up to ten older backups stay until the user deletes them.

**Restoring.** First everything is prepared beside the database in use, in the folder `backup/`:

1. Form, length and checksum of the whole file. A newer form or layout is refused.
2. The app creates an empty database with the layout of the backup and takes over only the rows. Triggers, views, other tables or columns, broken links, or a row that our own checks refuse: the backup is refused.
3. The normal migrations run, then every record is read once.

Then, after the user's yes, the database is closed and copied to `copies-before-restore/`, and the new one takes its place with a rename. If the app is killed before that rename, the old one is there, after it the new one. The last 12 copies stay, so all ten backups can be tried and the way back still exists. Restoring is refused while a workout runs.

These stay as they are on the phone: `backup_run`, and the settings `asked_for_rest_signal`, `asked_for_exact_rest`, `backup`, `backup_password` and `backup_password_put_off`, since a new phone has to be asked again and has no right to the folder.

**Without a database.** If the database can't be opened, a backup or the newest good copy can still take its place. The old file is not deleted: the empty file `jolokilo.db.keep-old` says so during the exchange, and the old one goes to `damaged/` with what SQLite kept beside it. The last three stay there, and nothing in the app reads them. What takes the place loses `backup_series`, and its `backup` becomes `ask`. If the app is killed on the way, the next start finishes the exchange.

A file in the folder whose name ends in `.part` is not finished yet and is never offered.

### The sign-in to a Nextcloud

Not in the database, not in a backup, not in "Save as a file". It lies as JSON in the app's preferences `nextcloud_sign_in`, locked like [the key for the backups](#a-backup-with-a-password) but with a key of its own ([`nextcloud_access.dart`](../lib/platform/backup/nextcloud_access.dart)): `account`, that of the backup (`server`, `login_name`, `user_id`, `app_password`; `folder`, the path below the user's files, such as `Backups/Jolokilo`, missing for `Jolokilo`; its last part is always `Jolokilo`, but for `visit`, where backups can be found in any folder; `known`, true once that folder was seen there; `mark`, random, see `backup_series`; `turns_on`, only until the backup has begun to go there); `visit`, the same for somebody who signed in only to get a backup back, or whose backup is about to move there, or who looks into another folder with the sign-in of the backup; `pending`, a sign-in that waits for the user's yes in the browser, for 20 minutes (`server`, `login`, `poll`, `token`, `started_utc_ms`; `folder`, as above; `turns_on`, whether the backup is to go there after it; `answer`, once the user has agreed and only the name of the user is still missing: `server`, `login_name`, `app_password`, then without the 20 minutes); `leaving`, sign-ins whose password still has to be taken back on the server (`user_id` is `-` if the app never heard it); `remains`, the servers, without any password or user, that did not say that they took one back, as the page shows them (`cloud.example.org/nextcloud`, empty if nobody knows which), until the user has read it. If nothing of this is there, nothing is stored. If it can't be opened, the app is not signed in, and the backup says so.

### A backup with a password

Off until the user sets one. Then the database part is locked. Everything else is as above, also the checksum, which is over the file as it lies there. Nothing here is made up by us, so other programs can open such a file: [`tools/open_backup.py`](../tools/open_backup.py) does it with a few lines and another library, and CI runs it on files the app made.

The second line then has these fields, too, before `database_bytes`:

| Field | Content |
|---|---|
| `protection` | `argon2id-chacha20-poly1305` |
| `salt` | 16 random bytes as `0-9a-f`, new each time a password is set |
| `memory_kib`, `passes`, `lanes` | 65536, 3 and 1: the cost of Argon2id |
| `nonce` | 12 random bytes as `0-9a-f`, new for each file |

`database_bytes` counts the bytes in the file: 16 more than the database has.

To open it:

1. The password: every kind of space (Unicode category Zs) becomes a usual one, then the Unicode form NFC, then the spaces at both ends go. So the same signs are the same password on every keyboard. In UTF-8.
2. The key, 32 bytes: Argon2id version 1.3 ([RFC 9106](https://www.rfc-editor.org/rfc/rfc9106)) from the password, `salt` and the cost, without secret and associated data.
3. The database: ChaCha20-Poly1305 ([RFC 8439](https://www.rfc-editor.org/rfc/rfc8439)) with the key and `nonce`. The database part is the locked database and then the tag of 16 bytes. The associated data is everything before it: the first two lines with their ends, byte for byte. So neither those lines nor the database can be changed without it being noticed.

The two lines stay readable without the password: when the backup was made and how many plans and workouts it has. The list needs them.

**What a file may ask for.** Before the password is known, nothing of the file is certain. The app takes one lane, at most 128 MiB and at most four times the usual work (`memory_kib` × `passes`); for more it says "newer". The key is made only if the checksum is right.

**Right, wrong or damaged.** A wrong checksum means damaged, and no password is asked for. If the checksum is right and the file does not open, the password is wrong, or somebody changed the file and made a new checksum: nobody can tell one from the other, and the app says both. What was opened is used only after the tag was right; until then it lies in the app's own storage, and it is deleted if not. Then the rules for restoring above count for it as for any other file.

**The key on the phone.** The password is never stored. The key, its salt and cost are, because backups are made without asking: locked with AES-256-GCM by a key that Android's Keystore makes and never gives away, in the app's preferences `backup_key` ([`BackupKeyStore.kt`](../android/app/src/main/kotlin/io/github/vondor/jolokilo/BackupKeyStore.kt)). Android neither backs these up nor copies them to another phone. All backups with one key have the same `salt`.

**Setting and removing.** The key and `backup_password` can't change in one step, so the row comes first and goes first. If the second step fails, the first one is taken back, and the app reports a failure; whether the key is stored is judged by reading it back. If the app is killed in between, setting ends in the state below, in which the app asks, and removing leaves the password on. If only the key is there at a start, the row is written again.

**If the phone loses it.** A password is on if there is a key or if `backup_password` says so. If it is on and the key can't be read, no backup is made, `backup_run` gets `password_gone`, and the app asks for the password: never does it go on without one by itself. A password entered then makes a new key. The files from before open with what was typed at their time.

**Making.** A locked file is read back like any other and then opened once and compared with the database, so that a file that does not open is found at once and not on the next phone. Locking and opening go piece by piece in a thread of their own: a big file needs no more memory than a small one, about 64 MB for making the key and less than 1 MB after that. Measured on a computer: 0.7 seconds for the key, once for each password; 0.6 seconds to lock 10 MB and as much to open them; 26 and 28 seconds for 450 MB. A phone is slower, perhaps several times; the app can be used meanwhile.

**Changing and removing** count for the backups from then on, and one is made at once. The files that are there keep what they were made with. **Which ones go:** a locked file is whole if its checksum is right; to open all ten after each workout would keep the phone busy. It counts as one of the ten good ones if its salt and cost are those of the key on this phone, since it was opened when it was made. One with another password does not count, because the user may have forgotten it; it is deleted only when there are ten newer ones that count. Files without a password count as before.

**Restoring.** The key on the phone opens its own files, so nobody is asked on the phone that made them. For others the app asks; a wrong password changes nothing. A phone that has no password yet and does not back up takes over the password of the backup it restored: its key is stored after the exchange. A phone that has a password, or backs up without one, keeps it so. In the second case the app says after the exchange that new backups have none, and offers the password of the backup.

## Versions of the layout

| Version | What it brought |
|---|---|
| 1 | everything else |
| 2 | `plan_set_goal` and `workout_set_goal`, both empty at first. Nothing that was there is changed |

## Changing the layout

1. Write a new migration at the end of the list in [`lib/data/layout.dart`](../lib/data/layout.dart), in a file of its own. A migration that was in a build a person used is never changed again.
2. Android 7 brings SQLite 3.9: no upsert, no `RETURNING`, no renaming of columns, and `ALTER TABLE` can only add a column or rename a table. To change more, make the new table, copy the rows, drop the old table, rename the new one. Foreign keys are off during a migration and checked at its end.
3. Add a test that upgrades a filled database of every earlier version ([`test/data/update_test.dart`](../test/data/update_test.dart) shows how), and bring this page up to date.
4. Put a row or two into every new table in `ROWS` of [`tools/check_update.py`](../tools/check_update.py). CI installs the new app over the one from `main` on Android 7 and 16 before the merge and compares these rows. This step can't be forgotten: the check, and before it `tools/test_check_update.py` for every `test/data/version_*.sql`, fails for a table that has no rows there. A table that really needs none gets its reason in `NOT_COMPARED`.

What happens around it, in [`lib/data/database_opener.dart`](../lib/data/database_opener.dart): the file is checked, closed and copied to `copies-before-update/`, the copy is checked, then all missing migrations run in one transaction. If the copy fails, nothing runs. If a migration fails, the copy goes back into its place. The last three copies are kept. A file with a higher version than the app knows is not touched. If the file is missing or empty although there are copies, the app makes no new one: it says so, names the day of the newest copy that can be read and offers to use it. The copy itself stays.
