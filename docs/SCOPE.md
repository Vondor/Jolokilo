# What Jolokilo does

A free, open source Android app for planning and logging strength training. It shows which muscles you train and lets you ask your own AI about your progress. It needs no login and works without internet.

This is the draft product description. It waits for the maintainer's approval; points with a Q number are still open (`DECISIONS.md`).

## Plans

- Any number of plans, sorted into folders. Old plans go into an archive and can come back years later.
- A higher weight in one plan can go into all plans. The user switches this on or off.
- Every plan shows which muscles it trains and how often, on a body picture (counting: Q-007).
- Deleting is kept apart from harmless actions and can be undone.

## Muscle balance

- One folder is one split, for example push, pull and legs. The user marks the folder they are training now.
- **Planned:** a body picture for that folder shows whether the split is balanced. It assumes each plan once a week; the user can change that per plan.
- **Really trained:** the same picture for the last 7 or 14 days counts every logged set, whichever plan or folder it came from.
- A single plan only shows which muscles it trains, without "missing" or "too much".
- Limits for "a little", "enough", "a lot" and "maybe too much": Q-008. The studies in [`RESEARCH.md`](RESEARCH.md) give starting values; the user's own progress replaces them over time.

## Progress check

People differ, so the app compares users with themselves, not with an average. It uses plain statistics, no AI.

- For each exercise it looks at the trend, over weeks for beginners and over months for experienced users, and how much the user's results normally vary: rising, flat, falling, or not enough data yet. One bad day is not a trend.
- **Flat:** it suggests one change, for example one more set, fewer sets or a little more weight. The user can try it for 8 weeks, ask for something else, or decline. After the test it shows before and after, or says that it can't tell yet, and the user decides what stays.
- **Falling:** it asks for the reason before it suggests anything: pain, illness or a break, sleep, stress or food, or on purpose.
- **Pain:** the user names the body part. The app then stops suggesting more weight or sets for exercises that load it, and says that it is no doctor.
- Questions come after a workout, never between sets, and one at a time. The app never asks how hard a set was; it uses only what the user logs.
- Nothing in a plan changes until the user confirms it.
- The app names each set by its repetitions, in everyday words (D-010): 1 to 6 **Max strength**, 7 to 20 **Muscle building**, 21 or more **Endurance**. None is called wrong, and suggestions stay within the user's range. What each word does follows the studies in [`RESEARCH.md`](RESEARCH.md) (Q-009).
- Lighter sets before the first heavy one are a warm-up and don't count. Lighter sets after it do count. The user can correct this with a tap.
- An estimated maximum is used only for sets of up to 10 repetitions; longer sets are compared directly with last time.

## Training

- A workout shows one exercise at a time (D-015). Last time's values are filled in, one tap logs the same again, and the rest timer then starts by itself.
- It shows the exercise, its picture, the sets and, next to each, last time's weight and repetitions, all clearly labelled.
- A rest timer runs between sets. A smartwatch shows the timer and the current set. Watches with an open source library are supported (D-011).
- Weights and machines are logged as kilos and repetitions, bodyweight exercises as repetitions or seconds. Cardio is one simple entry with time and distance. More for cardio may come later in this same app ([#2](https://github.com/Vondor/Jolokilo/issues/2)).

## Exercises and pictures

- Exercise names and muscles are planned to come from the public domain free-exercise-db (`THIRD_PARTY.md`). The maintainer chooses which exercises get pictures.
- Each of those has two pictures: the muscles, with different colours for primary, secondary and lightly used, and the movement as a two-step pictogram.
- The project draws all pictures itself and offers them to free-exercise-db as a thank-you.
- Users add their own exercises, including the muscles they train.

## Body data and statistics

- Weight, body fat, muscle mass and body measurements, each with its own chart.
- A progress chart for each exercise, and the muscles of each plan over time.
- Every chart uses a true timeline: ten days take up ten times the width of one day. Long gaps look different from measured stretches.
- An optional trend line evens out daily ups and downs.

## The user's own AI

- Any AI that speaks MCP can connect, including one running on the user's own computer.
- It can say where the user trains too much or too little, what works, where they are stuck, and what might strain them. These are hints, not medical advice.
- It can suggest changes to plans. Nothing changes until the user confirms.
- Three yes/no switches, all off at first: see and change my plans, see my workouts, see my body data.
- AI services that connect from the internet can't reach a phone directly. They need a small optional helper program on the user's own server or computer. The app works fully without it.

## Backup and the calorie app

- Backup to Google Drive or Nextcloud, off until the user turns it on.
- Data exchange with a planned separate calorie app. What is shared is decided together with that app.

## What it does not do

- No account, no ads, no tracking.
- No supported import from other training apps.
