# The file with shared plans

What "Share" writes: a single plan, or a folder with its plans. A friend opens the file with Jolokilo and gets the plans beside his own. How it was decided is in D-060 of [`DECISIONS.md`](DECISIONS.md); the code is in [`lib/data/share/`](../lib/data/share/share_file.dart), and a test reads the example on this page.

**In the file:** the names of the folder and the plans, the exercises in their order, for each set its repetitions or seconds, the rest after a set, and the sender's own exercises that a plan uses (name, kind, muscles). The weights only if the sender turns them on.

**Never in the file:** workouts, notes, body data, pain, settings, dates, the ids of the database, how often a week a plan is done, the bin, the archive (a plan in the archive can be shared by itself, but doesn't go along with its folder), and anything of the plans that were not chosen.

## The file

One [JSON](https://www.rfc-editor.org/rfc/rfc8259) object in UTF-8. Its name ends in **`.jolokiloplan`**. The app looks only at what is in it, never at the name, because messengers change names. The text is easy to read and has no password.

```json
{
  "format": "jolokilo-plans",
  "format_version": 1,
  "folder": "My split",
  "plans": [
    {
      "name": "Push",
      "exercises": [
        {
          "exercise": "bench_press",
          "sets": [
            {"weight_g": 40000, "reps": 12},
            {"weight_g": 50000, "reps": 10},
            {"weight_g": 60000, "reps": 8}
          ],
          "rest_s": 120
        },
        {
          "own_exercise": 0,
          "sets": [{"duration_s": 30}, {"duration_s": 30}],
          "rest_s": 60
        }
      ]
    }
  ],
  "own_exercises": [
    {
      "name": "Wall sit with a ball",
      "kind": "seconds",
      "muscles": {"front_thighs": "main", "glutes": "helping"}
    }
  ]
}
```

| Field | Meaning |
|---|---|
| `format` | always `jolokilo-plans`, and always first |
| `format_version` | now **1** |
| `folder` | the name of the folder. Missing if a single plan was shared; then there is exactly one in `plans` |
| `plans` | each with its `name` and its `exercises` |
| `exercise` | the permanent key of an exercise of the app, as in [`EXERCISES.md`](EXERCISES.md) |
| `own_exercise` | instead of `exercise`: which one in `own_exercises`, counted from 0. There are no ids in the file, so none can come twice or hit something on the phone |
| `sets` | the goal of each set in its order, also if they are all the same |
| `weight_g` | grams. Missing if the sender left the weights out, if there was none, or for an exercise without one |
| `reps`, `duration_s` | exactly one of them, whichever the exercise has |
| `rest_s` | seconds of rest after a set |
| `own_exercises` | missing if there are none. `kind` is `weight_reps`, `reps` or `seconds`; `muscles` as in [`DATA_FORMAT.md`](DATA_FORMAT.md#exercise_muscle) |

All numbers are whole numbers.

## What the app takes

The file is somebody else's text. It is right from the first to the last sign, or it is refused with a sentence that says why, and nothing is stored:

- **Something else:** any other file, however big it is. A backup and the file of "Save as a file" are named as what they are.
- **Damaged:** cut off, no valid JSON, a field is missing, is there twice or has something else in it than it should, or a number has a point.
- **Too big:** a file that begins like one of ours (`format` is within its first 200 bytes) and has more than 1 MB, or more than 100 plans, 1000 exercises or 5000 sets in all.
- **For a newer app:** a higher `format_version`, or an exercise that this app doesn't have.
- **Empty:** no exercise in it.

The most a page lets a user enter is also the most in a file: 99 sets of one exercise, 999000 grams, 9999 repetitions or seconds and 3600 seconds of rest. A name has at most 200 letters, is a single line and hides nothing: no control characters, no signs that turn the writing direction, no letters nobody sees, also none that only make a gap, no more than four accents on one letter, and a joiner only once and only after a letter or an emoji. "Share" makes names and numbers fit before it writes them, so its own files are never refused for that.

## What storing it does

- Everything is stored in one step or not at all, always as something new. Nothing that is there changes. Adding the same file twice makes two; the second one gets a number.
- A folder comes after the others and is marked "Training now" only if no other folder is, as on a new phone. A single plan goes to the plans without a folder.
- An own exercise that the receiver already has, with the same name, kind and muscles, is used and not made again.
- If the receiver has "Use this weight in all my plans" on for an exercise: a file without weights leaves the place for that weight, as every new exercise in a plan does. The weights of a file stay in its own plans: they are not offered for a new place of the exercise, whether the switch was on before or not. The app knows them by a fixed mark in `weight_changed_utc_ms` ([`DATA_FORMAT.md`](DATA_FORMAT.md#plan_exercise)). They become the user's own when he changes a number of that exercise in that plan, also only the repetitions, or turns the switch on there. A no-change test that changes the numbers leaves the mark alone, and so does going back from it, unless he has trained the exercise with that plan: then the new numbers count as his.
- "Undo" erases exactly what came. If the user has changed or trained a plan by then, the plans go to the bin instead, and an exercise that something uses stays. The folder goes to the bin, too, if a workout was done in it, so that the workout still leads back to it.

## Changing the format

A new field may come without a new number only if nothing is wrong for somebody whose app skips it: an app skips fields it doesn't know. Everything else needs the next `format_version`. Older apps then say that the file needs a newer one, and newer apps go on reading every older version, because files stay in chats for years.
