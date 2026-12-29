# What Jolokilo does

A free, open source Android app for planning and logging strength training. It shows which muscles you train and lets you ask your own AI about your progress. It needs no login and works without internet.

This is the draft product description. It waits for the maintainer's approval; points with a Q number are still open (`DECISIONS.md`).

## Plans

- Any number of plans, sorted into folders. Old plans go into an archive and can come back years later.
- A higher weight in one plan can go into all plans. The user switches this on or off.
- Every plan shows which muscles it trains and how often, on a body picture (counting: Q-007).
- Deleting is kept apart from harmless actions. Deleted things go to a bin, which empties itself after 4 weeks (D-017).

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
- A rest timer runs between sets. A phone notification shows the current set and says when the rest is over; a watch that repeats phone notifications shows it too (D-020). Real watch apps with a countdown come later, first where an open source library exists (D-011).
- Every set is saved at once. Past workouts stay as they were when a plan changes.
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

- **One button:** "Ask an AI about my training" offers ready questions and hands question and data to the AI app the user already has.
- **Paste the answer:** if the AI suggests plan changes, the user copies the answer and taps "Paste AI answer". The app shows each change with yes or no.
- **For experts:** an AI program on the user's own computer that speaks MCP can connect over the home network while the user has it switched on.
- It can say where the user trains too much or too little, what works, where they are stuck, and what might strain them. These are hints, not medical advice.
- It can suggest changes to plans. Nothing changes until the user confirms.
- Three yes/no switches, all off at first: see and change my plans, see my workouts, see my body data.
- The project runs no server for this. AI features stay hidden until the user turns AI on.

## Backup and the calorie app

- Backup to Google Drive, Nextcloud or a folder on the phone, off until the user turns it on (D-018). It runs after each workout and keeps the last 10.
- The files lie in a visible folder of their own; the app has no access to other files. A password is optional; if it is lost, nobody can open the backup.
- The app says so when no backup has worked for a week. Restoring asks before it replaces anything. It is a backup, not a sync between phones.
- Everything can be exported to a file other programs can read.
- Data exchange with a planned separate calorie app. What is shared is decided together with that app.

## What it does not do

- No account, no ads, no tracking.
- No supported import from other training apps.
