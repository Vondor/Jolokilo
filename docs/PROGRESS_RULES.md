# Progress rules

How the app sees whether somebody gets stronger, stands still or gets weaker, always compared with themselves. The rules are in [`lib/domain/progress/`](../lib/domain/progress), without database or screen; no AI is involved. A rule changes here and there together.

Every rule says where it comes from: **study** means that a source supports it, numbers from [`RESEARCH.md`](RESEARCH.md), letters from the end of this page; **ours** means that we chose it. **How often the rules are wrong is measured** and stands [below](#how-often-this-is-wrong). It is not always good.

## Which exercises are judged

Only those where more certainly means stronger. On a machine that takes weight off (assisted pull-ups) less is progress, and nobody logs how thick a band is. A wrong "you're getting weaker" is worse than none, so **where the direction isn't known the app says nothing** (ours): no trend, no question, no suggestion, and a test ends with "can't tell yet". The workouts can still be shown as dots, without a statement. Code: [`direction_known.dart`](../lib/domain/progress/direction_known.dart); trend and test can't be computed without its answer.

| Exercise | Judged |
|---|---|
| The app's own, with equipment whose number is all there is to lift: barbell, dumbbell, cable, machine, kettlebell, curl bar, balls, own body, "other" | yes, 700 of 741 |
| The app's own with a band (equipment `bands`, or `band` in the key), such as the band-assisted pull-up and the bench press with a band that helps | no, 34 |
| The app's own that log only seconds although a weight is held or carried: Farmer's Walk, Yoke Walk, Rickshaw Carry, Conan's Wheel, Plate Pinch, Crucifix, Standing Olympic Plate Hand Squeeze. Heavier but shorter is progress, too, and the app can't see the weight | no, 7 |
| The app's own with `assist` or `assisted` in the key | no; none at the moment |
| Equipment the app does not know, or none given | no |
| **The user's own exercises** | **no.** The app knows only their name, what is logged and the muscles. A name is no proof |

**No kilos, no "weaker"** (ours). Dips, pull-ups or the plank log only repetitions or seconds. Whoever adds a plate does fewer of them, and the app can't see why. So for exercises without logged kilos a fall is never said, and a test never ends with "worse"; the page says that the numbers go down and that added weight would explain it. "Stronger" is still said.

**Proposed, not built:** a field for each exercise that says what the logged number does: *makes it harder*, *helps*, or *not known*. In the app's list it would replace the look at the key. For an own exercise the app would ask once, when it is made: "Do the kilos make it harder, or do they help you?" Then own exercises can be judged, too. It changes the exercise list and the database, so it is a step of its own.

## One number for each workout

| The exercise | What is compared | From |
|---|---|---|
| Kilos, sets of up to 10 repetitions | **estimated maximum**, the highest of the workout | study: above about 10 repetitions such estimates get worse [13], [A] |
| Kilos, longer sets, or 0 kg | weight and repetitions of the heaviest set, side by side | ours |
| Repetitions only | the most repetitions | ours |
| Seconds | the longest time | ours |

**The formula:** estimated maximum = weight × (1 + repetitions ÷ 30). For a single repetition it is the weight itself. *Example:* 85 kg × 8 gives 107.7 kg.

This is Epley's formula. It comes from a coach's chart, not from a study, and we found no study that proves it to be the best one [B]. That matters little here, because the app compares a person with themselves. It matters when the repetitions change, see "Changed training".

- Warm-ups, removed sets, workouts in the bin and the running workout don't count. What a warm-up is: [`WORKOUT_RULES.md`](WORKOUT_RULES.md).
- Whether a workout has short or long sets is decided by its heaviest set, of equally heavy ones by the longest. So 40 kg × 12, 12, 10 is long.
- An exercise is looked at by estimated maximum if at least half of its workouts, and half of the newest six, have one, and none was done with 0 kg.
- The app does not ask how hard a set was. Whoever stops at 8 although 12 were possible looks weaker than they are.

## The trend

A straight line through the dots, on the **real days**: two workouts a week apart lie further from each other than two in three days. The line is set against how much the user's own results differ.

| Rule | From |
|---|---|
| Two times are looked at: the last 42 and the last 91 days. If the 42 days say something, they win | ours |
| At least 6 workouts over at least 21 days | ours |
| **Getting stronger:** the line rises more than chance explains, 1 in 40 | ours |
| **Getting weaker:** the same downwards, 1 in 200. Stricter, because a question follows | ours |
| **No change:** neither, and a change of 5 % would have been seen. Needs training over nearly the whole 91 days; for a beginner 42 are enough | about 3 months and 6 weeks: ours, after study [14] |
| **Not enough data yet:** everything else, with the reason | |

- **Training over the whole time** means that the first and the last workout in the 91 days are at least 84 days apart, or that the training began before them. Until 30 December 2026 only the first counted. Then whoever trained every ten days read "no change" on the day of the workout and "not enough data" on most days after it, although nothing was missing. If the workouts cover fewer than 84 days, the results have to be steadier in return: a change of 5 % in 84 days must have been seen (ours).
- **Beginner or not** is something the app does not know, because a new user may have trained for years. Without an answer it takes the longer time.
- **One workout never decides.** "Stronger" or "weaker" is said only if it stays true whichever single workout is left out. A dot far off is also moved closer, so that it does not hide a trend.
- **A line that falls is not enough for "weaker"** (ours, D-061). The older half of its workouts is compared with the newer half, and only within plans that are in both. "Weaker" is said only if the second-best workout has fallen by at least a quarter of what the line fell; in an even fall it is about half. So a few bad days, or a light plan beside a heavy one, don't make anybody weaker who still lifts as much on good days. "Second best", so that no single workout decides here either.
- **Never too exact.** The app assumes a scatter of at least 1 %, also if somebody logs the same numbers every time. In studies even a tested maximum differs by about 4 % from one test to the next [15].
- **Good and bad days come in rows.** If neighbouring workouts are alike, they count as fewer. The usual correction for this is used, up to a limit, so that a step up that is kept is still seen.
- **Percent of strength:** for kilos one percent is one percent. For repetitions one repetition is a thirtieth of the weight, as in the formula, so at 12 repetitions 5 % are about 2 repetitions. Seconds count a third, because they vary more. Both are ours.

**Reasons for "not enough data":** the direction isn't known (see above; more workouts won't help, so the page must not promise that); too few workouts; none for three weeks; not long enough; the change too small or the results too different to be sure; more weight with fewer repetitions, or the other way round; fewer repetitions or seconds in an exercise without kilos; lower numbers, but with another plan or later in the workout.

### Changed training

- **Other repetitions.** From 10 repetitions to 5 the formula alone makes a difference: people differ in how many repetitions they manage at the same share of their maximum, and exercises do, too [C]. If the usual repetitions change by 3 or more, 5 % of the change is not believed (ours).
- **From short to long sets** the app changes from estimated maximum to weight and repetitions, once half of the newest six workouts are long.
- **Long sets:** "stronger" needs more weight or more repetitions, and the other one must not fall clearly. Both as one number must rise as well. This number is never shown.
- **0 kg now and then,** such as dips with a plate on some days: the load is the own body, which these rules don't know. To say how much a plate is in percent they assume 60 kg (ours), so 5 kg are about 8 %, not thousands. The line is never drawn below 0 kg.
- **A long break:** after 21 days without the exercise the trend starts afresh. Strength itself mostly holds for about 4 weeks [D]; 21 days are ours, on the safe side.
- **Another plan** (ours, D-061): if no plan is in both halves of a falling line, before and after can't be compared, and the app says that instead of "weaker". If a plan is in one half only, its workouts can still pull the line down, because the line goes through all of them. So the line of the other workouts must fall, too: clearly by itself, or by at least four fifths of what the whole line fell. With made-up people who go to their limit and take a new plan with 5 % less, that brings the question down from 0.6 to 0.1 times a year for each exercise, as often as without a new plan (0.2). A real fall is seen as often and as early as before if it is in one plan, in several that go on, or with another plan now and then. If it begins right with a new plan or soon after, it is seen some weeks later, because nobody can tell the two apart before.
- **Later in the workout:** more repetitions are managed in an exercise that comes first [77]. If the usual place has moved back by one or more, lower numbers are not called "weaker". If it moved back some weeks ago, so that the usual place is the same again, only the workouts at the same or an earlier place are compared, and their line must fall, too, as above. With made-up people who move an exercise two places back and lift 5 % less there, that brings the question down to how often it comes without any move (0.1 instead of 0.3 times a year for each exercise for people who go to their limit, 0.6 instead of 1.0 for those who stop at the plan). A real fall that starts later is still seen, 3 to 4 days later in the middle. Counted is the order in which the exercises were really done; the limit is ours.
- **After an answer:** "I was ill or had a break", "I lowered it on purpose" and "it no longer hurts" start the trend afresh that day.
- **A wrong clock:** a workout from the future is left out until that day has come. One dated far back lies outside the 91 days. An answer given while the phone's clock was ahead doesn't count either, except "never ask again"; so the question may come once more. If the phone itself is ahead, the app says that there was nothing lately, not that somebody got weaker. A workout with a wrong day inside the 91 days can't be recognised.

## After eight weeks: did it help?

Compared are the last 8 weeks before the test, at least 6 workouts, and the last 4 weeks of the test, at least 4. The first four weeks of the test are left out. Eight weeks are our choice; the reasons are in [`RESEARCH.md`](RESEARCH.md).

- **Better** or **worse** if the difference is larger than chance explains, 1 in 20, and also without any single workout.
- **Can't tell yet** otherwise: also after a break of 21 days, with too few workouts, or if weight and repetitions say opposite things.
- "Better" means better than before. **It does not prove that the change was the reason.** Whoever was getting stronger anyway sees "better", too.
- The app never says that something did not help, only that it can't tell.

## Questions

After a workout, at most one:

1. A test that is over: its result.
2. The exercise that fell most: "Do you know why?"
3. The first exercise without change: one suggestion.

- A test that was started while the phone's clock was ahead does not count as running until that day has come. So it does not block suggestions (ours), and it is ended when a new one starts.
- During a test no other change of that exercise is suggested, and for 42 days after it none is asked about, so that the next one stands on mostly new workouts (ours). Falling performance is still asked about. The hint "maybe too much" is silent, too, for every muscle that counts sets of an exercise under test ([`MUSCLE_RULES.md`](MUSCLE_RULES.md#maybe-too-much)); it can come back on the last day of the test, when its result is there.
- After an answer the same question about the same exercise rests: 42 days for "why weaker", 91 for a suggestion (ours); "I'm fine with this" is such an answer. An answer can also end it for good. "Not now" puts any question off for 7 days (ours). What rests is only the question: the page of the exercise still offers the suggestion.
- **What is suggested:** one more set, then a little more weight, then fewer sets. More sets bring more growth, but less and less per set (study [2]); the order is ours. For sets of 21 or more repetitions, and exercises without kilos, longer sets take the place of more weight. If the main muscle already gets "a lot" of sets, fewer sets come first and more sets not at all. What was tried before comes last.
- **Where something hurts** nothing is suggested and nothing is asked, see [below](#getting-weaker-and-pain). A result never leans to "keep" then if the test was about more.
- **A lighter week** only for falling performance, and only if the reason is bad sleep, stress or little food, or unknown. As a routine it brought nothing in a study [17]; for falling performance recovery is the usual advice [6]. It is offered with ["Maybe too much"](MUSCLE_RULES.md#maybe-too-much), so only if the muscle also gets a lot of sets.
- The rules only say what may be asked. Nothing changes until the user says yes.

## Getting weaker, and pain

All of this is ours, unless a study is named (D-061). Code: [`careful.dart`](../lib/domain/progress/careful.dart), [`careful_store.dart`](../lib/data/progress/careful_store.dart).

- The app asks, it never says why. The page says that it is only about the logged numbers. No answer changes a plan, a weight or a workout.

| Answer | What follows |
|---|---|
| Something hurts | the page "Where does it hurt?" |
| I was ill or had a break; I lowered it on purpose | the trend starts afresh that day |
| Bad sleep, stress or little food; I don't know | the question rests for 42 days |
| Not now | the question rests for 7 days |

- **Careful with a part of the body:** one or more of lower back, knee, shoulder, elbow, hip, other. It holds until the user takes it back, on the same page or in the settings, without any time limit.
- **Which exercises:** those that train a muscle that moves or holds that part, in whatever role, and those with a certain word in their name, such as "deadlift", "clean" or "squat". The words are needed because most muscles in the list aren't checked yet, and what holds a weight is often missing there. Both tables are in [`body_region.dart`](../lib/domain/progress/body_region.dart). They are a rough choice of ours and no finding; they only decide where the app stays silent. "Other", and exercises without known muscles, count for everything.
- **In doubt an exercise counts.** All 741 were gone through for each part: lower back 476, knee 303, shoulder 478, elbow 483, hip 425 are covered. Not covered, on purpose: for the lower back curls, raises and pushdowns, also while standing, and what is done lying or on a pad; for the shoulder squats with the bar on the back; for the knee pushing and pulling with the arms while standing.
- **Own exercises** go by the muscles the user chose, and by their name if it is an English one.
- **What it does:** no suggestion, no "why weaker" and no lean to "keep" for these exercises. The trend and the chart stay.
- **What the page advises:** stop if it hurts, less weight or another exercise for now, a doctor or physio if it keeps hurting. General caution, no finding, no diagnosis and no treatment.
- **Other exercises** are those for the same main muscle; the ones that use the painful part come last. That does not mean that the first ones are safe, and the app doesn't say so. The swap names the plans and asks first; sets and rest stay, the weight is not carried over, "Undo" follows.
- **"It no longer hurts"** starts the trend afresh for the exercises where pain was the answer. The database holds the part and the answer, but not that they belong together. So the pain in an exercise is over when a part it uses is fine again, and in all of them with the last part.
- Parts and answers are in the file with all data and in the backup. A shared plan never holds them.

## Trying a change

All of this is ours, unless a study is named. Code: [`plan_change.dart`](../lib/domain/progress/plan_change.dart), [`open_test.dart`](../lib/domain/progress/open_test.dart).

| Change | How much |
|---|---|
| more or fewer sets | one, and never fewer than one |
| a little more weight | 2.5 kg from 25 kg on, 1 kg below. Not for 0 kg |
| longer sets, repetitions | one more, from 10 on two; never past 6 or 20, where the sets would become another kind of training (D-010) |
| longer sets, seconds | a tenth, in steps of 5 seconds |

- **Only what the change is about becomes different in the plan,** and the page names the old and the new number of all of it. *Example:* the plan says 80 kg × 8, last time it was 80 kg × 7. A little more weight makes it 82.5 kg × 8.
- **From where it is counted:** from what was really done last with that plan. The plan's own weight and repetitions count if they were changed since. More sets than planned count if they were done three workouts in a row. If that is not what the plan says, the page says so: "5 sets instead of 3 (your last 3 workouts had at least 4 sets)". If the user does another weight than the plan says, weight and repetitions both come from there: "82.5 kg × 8 instead of 60 kg × 10 (you last did 80 kg × 8)".
- **What the plan already asks for is not suggested.** Whoever does 7 of 8 planned repetitions is not told to do 8. If that leaves nothing in any plan, the next change is suggested.
- **Every plan that has the exercise changes**, except those in the archive or the bin, because the trend is about all workouts together. If one plan has it twice, only the heavier place changes. The page lists every plan with its new and old numbers, so the button is the yes to exactly that. If a plan was changed meanwhile, nothing happens and the page says so.
- **Sets that differ** in a plan (D-059): a test keeps one number for all sets and could not put them back exactly. So nothing is suggested, in no plan, and the page says why. Only the place that would change counts: a lighter one beside it may differ. If the user makes the sets different during a test, that place counts as changed by the user, also if its heaviest set is still the one of the test.
- **In no plan:** the test starts, too, but the user has to think of the change. The page says that.
- **"Undo"** right after it puts the plans back and removes the test.
- **Going back,** at the end or earlier, gives a plan its own numbers from before the test, not what was done then. The next workout starts from them. It changes only places that still have what the test put there. If the user changed one since, it stays, and the page names the plan.
- **A plan in the archive or the bin** goes back, too, so that it is right if it comes back. The page says which plan that is and where it lies.
- **The user can stop a test at any time.** Then there is no result.
- **Two exercises can be tested at once.** The page says that it is then harder to tell what helped. One exercise has one test at a time.
- **Paused for weeks:** the test runs on by the calendar. After a break of 21 days the result is "can't tell yet", with this reason.
- **If the workouts don't show the change** (as many sets as before, or no more weight), the result says so and does not say that the change may have helped.
- The result waits until the user decides. "You got stronger" stands there instead of "it worked", because the app can't know the reason.
- The numbers of a result are whole ones, kilos below 50 in tenths. **"Stronger" and "weaker" always show two different numbers:** where they would look the same, as many decimals are shown as it takes, such as "11.5 reps" and "12 reps".

## How often this is wrong

Measured with 150 made-up people for each line (for tests up to 600), whose true strength is known, two workouts a week unless said otherwise. For a whole year the app looks after **every** workout, which is about a hundred chances to be wrong. "Scatter" is how much one person's days differ. Repeat it: `flutter test --dart-define=people=150 test/domain/progress/rates_test.dart`.

### Nothing changes in truth

| Made-up person | "weaker", share of looks | asked "why weaker", times a year | "stronger", share of looks | "no change", share of looks | "not enough data", share of looks |
|---|---|---|---|---|---|
| to the limit, scatter 2 % | 0.2 % | 0.13 | 1.3 % | 83.0 % | 15.5 % |
| to the limit, scatter 4.2 % | 0.2 % | 0.12 | 1.7 % | 11.2 % | 87.0 % |
| long sets, scatter 3 % | 0.2 % | 0.15 | 1.2 % | 36.3 % | 62.3 % |
| stops at the plan, scatter 2 % | 2.6 % | 0.71 | 9.6 % | 81.7 % | 6.1 % |
| stops at the plan, scatter 4.2 % | 1.9 % | 0.75 | 7.7 % | 56.0 % | 34.4 % |
| bad days in rows, a little | 0.9 % | 0.39 | 3.0 % | 27.4 % | 68.7 % |
| bad days in rows, a lot | 2.7 % | 1.07 | 6.7 % | 17.7 % | 72.9 % |
| once a week | 0.1 % | 0.07 | 0.8 % | 15.4 % | 83.7 % |
| every fourth week 15 % lighter | 0.0 % | 0.00 | 0.0 % | 0.5 % | 99.5 % |
| two weeks away every 90 days | 0.4 % | 0.18 | 2.5 % | 22.1 % | 75.1 % |

### Something changes in truth

| Made-up person | "weaker", share of looks | asked "why weaker", times a year | "stronger", share of looks | "no change", share of looks | "not enough data", share of looks |
|---|---|---|---|---|---|
| 1 % a month stronger | 0.0 % | 0.04 | 11.9 % | 26.5 % | 61.5 % |
| 2 % a month stronger | 0.0 % | 0.01 | 42.6 % | 6.7 % | 50.7 % |
| 4 % a month stronger | 0.0 % | 0.00 | 90.3 % | 0.3 % | 9.4 % |
| 1 % a month weaker | 3.9 % | 1.31 | 0.2 % | 18.1 % | 77.9 % |

| A fall that starts one day | seen within 3 months | after, in the middle |
|---|---|---|
| 5 % weaker in 42 days, scatter 2.0 % | 95 % | 44 days |
| 5 % weaker in 42 days, scatter 4.2 % | 46 % | 58 days |
| 10 % weaker in 42 days, scatter 2.0 % | 100 % | 34 days |
| 10 % weaker in 42 days, scatter 4.2 % | 97 % | 48 days |
| 10 % weaker in 21 days, scatter 3.0 % | 99 % | 30 days |

### Seldom trained

Looked at on **every day** of a year, not only after a workout, because the page can be opened at any time. "Before" is the rule until 30 December 2026, see "Training over the whole time" above.

| Made-up person | "weaker" | "stronger" | "no change", before | "no change", now | "not enough data", now |
|---|---|---|---|---|---|
| every 10 days, nothing changes, scatter 2.0 % | 0.0 % | 0.3 % | 3.3 % | 31.6 % | 68.1 % |
| every 10 days, nothing changes, scatter 4.2 % | 0.1 % | 0.5 % | 0.3 % | 4.0 % | 95.5 % |
| every 10 days, 1 % a month stronger, scatter 2.0 % | 0.0 % | 3.7 % | 2.2 % | 22.3 % | 74.0 % |
| every 10 days, 1 % a month stronger, scatter 4.2 % | 0.1 % | 1.8 % | 0.4 % | 4.1 % | 94.0 % |
| every 10 days, 2 % a month stronger, scatter 2.0 % | 0.0 % | 11.7 % | 0.5 % | 8.2 % | 80.1 % |
| every 10 days, 2 % a month stronger, scatter 4.2 % | 0.0 % | 4.6 % | 0.3 % | 3.2 % | 92.2 % |
| every 10 days, 1 % a month weaker, scatter 2.0 % | 0.6 % | 0.0 % | 1.8 % | 19.2 % | 80.2 % |
| every 10 days, 1 % a month weaker, scatter 4.2 % | 0.4 % | 0.1 % | 0.2 % | 3.6 % | 95.9 % |
| every 5 to 16 days, nothing changes, scatter 2.0 % | 0.0 % | 0.4 % | 7.7 % | 30.0 % | 69.6 % |
| every 5 to 16 days, nothing changes, scatter 4.2 % | 0.1 % | 0.5 % | 0.9 % | 3.7 % | 95.7 % |
| every 5 to 16 days, 1 % a month stronger, scatter 2.0 % | 0.0 % | 3.7 % | 4.9 % | 22.1 % | 74.2 % |
| every 5 to 16 days, 1 % a month stronger, scatter 4.2 % | 0.0 % | 1.9 % | 0.9 % | 4.0 % | 94.1 % |
| every 5 to 16 days, 2 % a month stronger, scatter 2.0 % | 0.0 % | 11.5 % | 1.3 % | 7.5 % | 81.0 % |
| every 5 to 16 days, 2 % a month stronger, scatter 4.2 % | 0.0 % | 4.4 % | 0.7 % | 3.0 % | 92.6 % |
| every 5 to 16 days, 1 % a month weaker, scatter 2.0 % | 0.7 % | 0.0 % | 4.2 % | 17.9 % | 81.3 % |
| every 5 to 16 days, 1 % a month weaker, scatter 4.2 % | 0.5 % | 0.1 % | 0.7 % | 3.2 % | 96.2 % |

The change touches only "no change": "weaker" and "stronger" stay exactly as they were. The price: people who get 2 % a month stronger now read "no change" in up to 8 % of the looks instead of about 1 %, about as often as those who train twice a week (6.7 %).

### Tests, started when the app said "no change"

| Test | better | worse | can't tell yet |
|---|---|---|---|
| no effect, scatter 2 % | 2.8 % | 3.2 % | 94.0 % |
| no effect, scatter 4.2 % | 3.5 % | 3.5 % | 93.0 % |
| no effect, long sets | 1.7 % | 1.9 % | 96.5 % |
| no effect, stops at the plan | 13.3 % | 14.3 % | 72.3 % |
| no effect, one more set | 2.2 % | 2.8 % | 95.0 % |
| no effect, bad days in rows, a lot | 9.0 % | 13.0 % | 78.0 % |
| no effect, to the limit, but 1 % a month anyway | 31.3 % | 0.0 % | 68.7 % |
| no effect, to the limit, but 2 % a month anyway | 86.0 % | 0.0 % | 14.0 % |
| no effect, stops at the plan, but 1 % a month anyway | 56.7 % | 0.7 % | 42.7 % |
| no effect, stops at the plan, but 2 % a month anyway | 97.3 % | 0.0 % | 2.7 % |
| 2.5 % more, scatter 2.0 % | 36.8 % | 0.0 % | 63.2 % |
| 5.0 % more, scatter 2.0 % | 88.8 % | 0.0 % | 11.2 % |
| 10.0 % more, scatter 2.0 % | 93.7 % | 0.0 % | 6.3 % |
| 2.5 % more, scatter 4.2 % | 13.5 % | 1.0 % | 85.5 % |
| 5.0 % more, scatter 4.2 % | 36.4 % | 0.0 % | 63.6 % |
| 10.0 % more, scatter 4.2 % | 82.8 % | 0.0 % | 17.2 % |

### What this means

**Good enough:**

- A false "it worked" comes in about 2 to 4 of 100 tests that had no effect, for people who go to their limit and whose bad days come by chance. That is less than the 10 of 100 assumed in [`RESEARCH.md`](RESEARCH.md).
- False alarms are rare for people who go to their limit: one exercise in seven a year. Light weeks and holidays cause hardly any.
- A fall of 10 % is nearly always seen, after four to seven weeks.

**Not good:**

- **Whoever stops at the planned repetitions** gets a false "it worked" in 13 of 100 tests, and is asked "why weaker" about three times in four years **for each exercise**. With ten exercises that is seven times a year (nearly ten before D-061). Their log only moves in steps of 2.5 kg, so a few bad days look like weeks with less weight. The app can't tell that from getting weaker.
- **Whoever has bad days in long rows** is asked about once a year, with 9 of 100 false "it worked".
- **Whoever gets stronger anyway often gets a wrong "it worked".** At 1 % a month in 31 of 100 tests for people who go to their limit, and in **57 of 100** for those who stop at the plan; a second simulation with other made-up people gave 60. At 2 % a month in 86 and 97 of 100. They are better than before, but not because of the change.
- **"No change" is said to people who do get stronger:** in 27 % of the looks at 1 % a month, in 7 % at 2 % a month. Over a year of looking after every workout nearly all of them see it at least once.
- Seen over a whole year, about half of the people for whom nothing changes, or more, also see "getting stronger" at least once.
- **Whoever trains an exercise only every ten days or so mostly gets no answer,** also while getting stronger: at 2 % a month "stronger" comes in 4 to 12 % of the looks. Six to nine workouts in 3 months say little.
- Whoever has very different results often gets no answer: a gain of 5 % is seen in 36 of 100 tests, and "not enough data" is the usual answer. Whoever plans every fourth week lighter gets nearly only that.

**So the pages have to** say "no clear change" rather than "no progress", talk about the logged weights when they ask about a fall, and show the dots next to every statement.

### Limits of this measurement

- The made-up people follow the same formula the app uses. Real ones don't, so for them it will be somewhat worse.
- How real logs scatter is not known. Studies measure tested maximums, not training sets.
- We tried three versions of the rules: the first asked those who stop at the plan about twice a year, and those with long, very different sets about three times, although nothing had changed. Counting similar neighbours as fewer, and the second look at long sets, came from that; the first of the two was then weakened, because it hid a step up that was kept for six weeks. The limits of chance were not moved afterwards.

## What the pages show

- **The chart** has the real days from left to right, up to today. Every workout is one dot, two on one day are two dots above each other. Thin lines lead from dot to dot, dashed after more than 14 days without the exercise (ours). The trend is one thick line over the days it was computed from; it can be switched off.
- **The numbers** at the side never cover less than about 15 % of strength (ours), so a tiny change looks tiny.
- **The dots are the number the trend was seen in.** Without a known direction the logged weight is shown, not an estimated maximum. Workouts without such a number (longer sets) are counted below the chart.
- **How far back:** 3 months as the trend does, 1 year, or all; offered only if it shows more.
- **Every reason is true below a chart of years, too.** A trend is only about the last 3 months, so the text says so. Time is promised only to those whose counting began less than 3 months ago, with the day it began; after a break the text says that it began again. [`reasons_test.dart`](../test/domain/progress/reasons_test.dart) checks this with made-up people who train often, seldom, irregularly and with breaks.
- **"First in the chart"** is the first dot, not a workout that has none.
- **The list** says the same as the page of the exercise. It reads only the last 113 days (91, and 21 to see whether the training began before) and one line per exercise: with 23,400 sets in five years it took less than 0.1 seconds on a computer.

## Known limits

- Lighter and heavier plans for the same exercise are one trend. That makes the scatter larger, so the app says "not enough data" more often. Whoever changes the plan every few weeks may never read "weaker", also when it is true (D-061).
- Own exercises and those with bands are not judged at all, see the top.
- Whoever logs help under an exercise without help, such as assisted pull-ups as "Pull-up" or an assisted machine as "Dip Machine", is misread. The app can't notice that.
- For plates on a belt without any day at 0 kg, percent means the plates alone, so 5 to 10 kg reads as double.
- Whoever takes a plate off for dips does more repetitions and reads as "stronger".
- A changed body weight is not taken into account for exercises with the own body.
- "Weaker" is about what was logged. Whoever trains less hard on purpose is asked why.

## Sources of this page

- **[A]** Mayhew JL, Johnson BD, LaMonte MJ, Lauber D, Kemmler W: Accuracy of prediction equations for determining one repetition maximum bench press in women before and after resistance training. Journal of Strength and Conditioning Research, 2008, 22(5):1570-1577. [doi:10.1519/JSC.0b013e31817b02ad](https://doi.org/10.1519/JSC.0b013e31817b02ad). 103 women, bench press only; more exact with fewer than 10 repetitions. Epley's formula is not named in it.
- **[B]** The formula and where it comes from: [preprint by a fitness app company](https://arxiv.org/pdf/2603.17495), the same as in [13]. Not peer reviewed. It compares formulas by how well sets of one person agree, not with tested maximums.
- **[C]** Nuzzo JL, Pinto MD, Nosaka K, Steele J: Maximal Number of Repetitions at Percentages of the One Repetition Maximum: A Meta-Regression and Moderator Analysis of Sex, Age, Training Status, and Exercise. Sports Medicine, 2024, 54:303-321. [doi:10.1007/s40279-023-01937-7](https://doi.org/10.1007/s40279-023-01937-7). 269 studies. At 80 % of the maximum about 9 repetitions in the bench press and 13 in the leg press.
- **[D]** [Muscular characteristics of detraining in humans](https://pubmed.ncbi.nlm.nih.gov/11474330/). Medicine & Science in Sports & Exercise, 2001, 33(8):1297-1303. A review; abstract read. Strength holds for up to 4 weeks without training; special abilities of athletes may fall earlier.
