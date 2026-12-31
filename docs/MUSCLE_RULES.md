# Muscle rules

How the app counts sets for each muscle. The rules are in [`lib/domain/muscles/`](../lib/domain/muscles), without database or screen. A rule changes here and there together.

Every rule says where it comes from: **study** means that [`RESEARCH.md`](RESEARCH.md) supports it, **ours** means that we chose it and no study was found that decides it.

## What a set gives

| The exercise uses the muscle as | One set counts | From |
|---|---|---|
| main muscle | 1 | study: this way of counting fits the data best, "likely" [2] |
| helping muscle | one half | study, the same |
| lightly used | 0 | ours: the level exists only since we check exercises ourselves |

**Example.** The bench press has the chest as main muscle and the triceps as helping one. Four sets are 4 for the chest and 2 for the triceps.

- **Warm-ups count 0** (study, indirectly [16]). Which set is one: [`WORKOUT_RULES.md`](WORKOUT_RULES.md), "Warm-ups"; what the user says wins. The sets of a plan are all without warm-ups.
- **Every other set counts the same,** with few or many repetitions (study, but only for hard sets: muscle grows about equally with light and heavy weights if light sets come close to the point where no more repetition is possible [8] [9]), in kilos or seconds (ours). The app does not ask how hard a set was, so easy sets are counted too generously (a known limit of [`RESEARCH.md`](RESEARCH.md)).
- **Neck and outer hips** are stored with the exercises but not counted, because the body picture does not have them (ours). A set on the abductor machine is therefore not seen here; whoever did nothing else is told so, not that it was a break.
- **Nothing is rounded.** Halves are added as whole numbers. An average of two weeks can have quarters, and the screen writes 20.25, not 20: otherwise it would say "20" and "a lot" at once.

## Planned

What the folder marked "Training now" asks for in one week: every plan in it, as often a week as the user set, once unless changed (ours).

**Example.** Push has 4 sets of bench press and is done twice a week, Chest has 3 and is done once. The chest gets 2 × 4 + 3 = 11 sets, the triceps 5.5.

- The number per week is part of the plan (`times_per_week`, 0 to 14 on the page) and goes with it into a copy, another folder, the archive and back.
- Plans in other folders, in the archive or in the bin don't count, nor does a plan set to 0 times a week.
- The muscles are those the exercises have **now**: a corrected exercise changes the plan at once.
- An own exercise that is in the bin still counts as long as a plan has it, because it would also be trained.

## Really trained

Every set that was done, whichever plan or folder it came from, also without a plan.

- **7 days** are today and the 6 days before, **14 days** today and the 13 before (ours).
- **14 days are shown as an average per week:** the sum divided by 2. *Example:* 9 sets in one week and 12 in the other are 10.5 a week. It is always divided by 2, so whoever started a week ago sees half there; the 7 days are right for them.
- **The day** of a workout is the one on the calendar at the place where it started, as everywhere in the app. Training from 23:30 to 00:30 belongs to the first day.
- After a flight to the west the day of a workout can lie after today. It counts as today. A workout that starts in the future, because the clock was wrong, counts only when that day has come.
- **The running workout counts, too** (ours): "every set you did" includes the one from just now. Its warm-ups can still change until it is finished.
- Removed sets and workouts in the bin don't count; brought back, they do.
- The muscles are **those copied into the workout** when it started, or when the exercise was added to it. A later correction of the exercise does not change the past.

**The last 8 weeks of one muscle** are eight times 7 days, the last of them ending today, not weeks from Monday to Sunday (ours). So the last bar is always the number for the last 7 days. A week without training is 0, not left out.

## How much is that?

| Sets a week | Level | From |
|---|---|---|
| 0 | nothing ("Not trained") | |
| more than 0, under 10 | a little | study: about 10 are recommended [1]; under 10 is less, not useless: about 4 already have an effect [2] |
| 10 to 20, both included | enough | study: 12 to 20 is a good range for young, trained men [3]; starting at 10 follows [1] |
| more than 20 | a lot | study: beyond 20, no clear difference for two of three muscles; the third, the triceps, did grow more [3]. **Not a warning:** no study found gives a number that is too much [2] |

That one pair of numbers holds for all muscles, although studies looked at few of them, is ours.

- 9.75 is still "a little" and 20.25 already "a lot".
- "Not trained" also stands for a muscle that is only lightly used.
- **The user's own limits** (ours): two whole numbers, "enough" from and "enough" up to, for all muscles. The rules also know a pair for a single muscle, which wins and stays when the pair for all changes; the app has no page for it yet. "Enough" starts at 1 or more and does not end before it starts; both may be the same number. So the page says "Enough starts at 10" and "A lot starts **above** 20". Numbers that contradict each other can't be saved.
- **"Maybe too much"** also needs falling performance: see [below](#maybe-too-much).

## Where it comes from

For each muscle the app names the exercises that gave it something, the most first: their part of the number, how many sets were really done, and in how many workouts.

**Example.** In 7 days, two workouts with 4 sets of bench press each: for the triceps that is 4 of its sets, from 8 sets done, in 2 workouts.

- All parts together are exactly the number of the muscle.
- For 14 days the part is an average per week like the number itself; sets done and workouts are those of the whole 14 days.
- An exercise is one line, even if it came twice in a workout or was renamed. An own exercise that was erased for good keeps the name of its newest workout.

## Muscles that nobody has checked yet

Most exercises have the muscles of their source, not compared with studies ([`EXERCISES.md`](EXERCISES.md)). They count like all others, and the app names those with sets, each once, so that the page can say how sure its picture is.

- "Not checked yet" is named. A **guess**, a variation with the muscles of a checked movement, is not, and neither is an own exercise: its muscles are the user's choice.
- A past workout can have a copy from before the check. If the copied muscles are not the ones the exercise has now, it is named as well, even if the exercise is checked today (ours).

## Less often than wanted

For "Pull and Legs only once this week" the app compares how often each plan of the current folder was done with how often the user wants to do it, for 14 days twice as often. The page says "in 7 days" instead of "this week", because these are not the days from Monday on. A workout counts if it has at least one set that counts. A plan without exercises is left out.

## Maybe too much

A hint under "Really trained", never a finding (D-062). Code: [`too_much.dart`](../lib/domain/progress/too_much.dart). All of this is ours, unless a study is named.

**It appears only if all of this is true for a muscle:**

- "A lot" by the **user's own limits** in the last 7 days, and on average in the last 4 weeks. So one full week does not decide, and whoever has slowed down already is not told to. Whoever raises the limit gets no hint below it.
- An exercise with it as main muscle **gets weaker** by the rules of [`PROGRESS_RULES.md`](PROGRESS_RULES.md), compared only with the user's own past. That a lasting fall is the sign, and the number of sets alone is none, follows a study [5].
- No other exercise with it as main muscle gets stronger.
- The user is not careful with any of these exercises because something hurts. Then the page about pain is the right one.
- No 8-week test runs on an exercise whose sets count for this muscle, as main or helping one. During a test nothing else is suggested, least of all fewer sets after one more was tried. From the last day of the test on, or once it is ended, the hint can come back.

**How often, at most:**

- One muscle at a time, the one whose exercise fell most. It stands on that page until it is answered or no longer true; it never opens by itself, sends no notification and asks nothing after a workout.
- "I'm fine with this": 91 days silent about this muscle. A lighter week: 42 days, also if it was ended early.
- After any answer no other muscle is named for 7 days.

**A lighter week:** 7 days with today, about half the sets with the same weight, for the exercises of the current folder with this muscle as main one. Halves are rounded up, so nothing is left out. Fewer sets for a week follow what coaches usually do [78]; the half is ours, and no study we found shows that it helps here. **No plan and no workout changes:** the user stops earlier. Looking at the page is not a yes; "Start today" is, and it can be undone and ended.

The answers are in `progress_answer`, so in the backup and in the file with all data, never in a shared plan.

## The muscles of a plan over time

For one plan, from its menu or by a tap in the archive. Up to 60 workouts, each finished one is one dot: the sets it gave the chosen muscle, counted as above, at its real day.

- It shows what was **done**, not what the plan asked for. The muscles are the copies in the workouts, so changing the plan or an exercise changes nothing in the past.
- A workout in which the muscle got nothing is a dot at 0. Where there was no workout there is no dot; after more than 14 days the line between two dots is dashed.
- **More than 60 workouts over more than 120 days** would be a solid block. Then there is one ring for each calendar month with a workout: the average of what its workouts gave the muscle, in the middle between its first and its last one. The heading and the text say so, and a ring never looks like a dot, because nobody did exactly that number. A month without a workout has no ring, and the line across it is dashed. Both numbers are ours. The list below still names the first and the last workout.
- The numbers begin at 0, so that a few sets don't look like none.
- No "a little" or "too much" here: that says something about a week, not about one plan.
- The running workout, workouts in the bin and those from the future are left out. A plan in the bin still has its history, one that was erased has none any more. A copy of a plan is a new plan and starts empty.
