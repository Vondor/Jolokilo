# Workout rules

What the app computes during and after a workout. The rules are in [`lib/domain/workout/`](../lib/domain/workout), without database or screen; [`workout_service.dart`](../lib/data/workouts/workout_service.dart) is the one way to change a workout, for the screens, the notification and the watch. A rule changes here and there together.

## Warm-ups

A set is a warm-up if it comes **before the first heavy set** of its exercise and is lighter than heavy. Heavy starts at **80 % of the day's heaviest set**; exactly 80 % is heavy. This number is our own choice, not a study result (`heavyFromPercent`).

- **What the user says about a set always wins.** A set the user calls a warm-up is not the day's heaviest.
- **What counted last time counts today.** If the first set that counted last time was lighter than that, heavy starts at its weight. So 65 kg stays a set when 80 kg becomes 82.5 kg, and a set the user once called no warm-up stays one the next time. This holds while the weights are similar: last time's heaviest set is at least 80 % of today's.
- It is computed again for the whole exercise after every logged, corrected, removed or restored set, and when the workout is finished. So 40 kg becomes a warm-up the moment 100 kg is logged.
- Exercises without kilos have no warm-ups by themselves.

Three cases need more than that:

| Case | Rule |
|---|---|
| **Warming up**, nothing heavy yet | If there is a last time, the app expects its heaviest set, or the changed weight of the plan. The first time in a plan it expects the weight of the plan, or without one the heaviest set of the other plan. Until a set is heavy compared with that, all sets are shown as warm-ups and the next one is still set 1. |
| **A light day** | The sets count without a heavy one as soon as the user shows that nothing heavy follows: says that one was no warm-up; does the same or a lighter weight again; or has done three sets. Below half of the expected weight only the same or a lighter weight three times in a row does, because the empty bar twice is still warming up. In a finished workout one set from half of the expected weight on is enough; if all were lighter, the user left while warming up, and none counts. |
| **Rising sets**, such as 60, 70, 80 | When a workout is finished and an exercise has exactly as many sets as planned, three or more, each heavier than the one before and none below half of the last, all of them count. From the next time on they count at once, as last time. |

Warm-ups are shown apart. They are not counted as sets and not in "last time".

**Known limits.** One tap on "warm-up" corrects each of them.

- The first time, rising sets show "2 of 3" until the workout is finished.
- A light day shows warm-ups, and "Same again" offers the heavy weight, until the second or third set shows that it is one. In a plan with two sets, two rising light ones count only when the workout is finished.
- Three warm-ups from half of the expected weight on (50, 60, 75 before 100) look like a light day until the heavy set is logged.
- Whoever leaves after warm-ups of more than half of the expected weight has trained light, as far as the app can tell. The same goes for two warm-ups and a single heavy set in a plan with three sets, if they look like rising sets.
- On a heavy day after a light one (60 × 15, then 40, 60, 100), 60 kg shows as "1 of 3" until 100 kg is logged.
- After rising sets (60, 70, 80), a day with 40, 60 and three times 90 shows "4 of 3", and 60 × 5 counts as worse than 60 × 12, which hides the progress.

## Last time

The newest finished workout **of the same plan** that started earlier and has at least one set of the same exercise that counts. "Better than last time" is compared with the same workout.

**The first time in a plan** there is no last time, even if the exercise was done with another plan: the page says "First time in this plan" and compares nothing, because a light plan and a heavy one are not the same. The numbers come from this plan. The newest workout with another plan only fills in what this plan leaves open, such as the weight, or everything for an exercise that isn't in the plan.

Workouts and sets in the bin don't count. If an exercise comes twice in a workout, the second time is compared with the newest second time; if it was never done, there is no last time and the plan applies.

## The numbers on "Same again"

The first of these that applies:

1. **Today's previous set, if the user changed the weight today:** any set that counts today had another weight than rules 2 to 5 said for it, or they said nothing. Other repetitions alone don't count.
2. **The plan, if its weight, repetitions or seconds were changed since last time,** which means after that workout began, during it or later, also if more sets followed that day. The running workout keeps the plan it started with. All its numbers are offered then; what the plan leaves open, such as the weight, comes from the same set last time.
3. **The same set last time:** the first that counts today gets the numbers of the first that counted then, and so on. If there were fewer sets then, the last one of them.
4. **The plan,** as it was when the workout started. What it leaves open comes from the same set of the newest workout with another plan.
5. **Nothing:** the user enters the numbers.

If a number is missing, for example a plan without a weight, there is no "Same again" and the user enters it.

The button says "Same again" only for numbers done last time in this plan, or today. Others, from the plan or from a workout with another plan, read "Save set".

## Better than last time

A **set** is better if it has more weight with at least as many repetitions, or more repetitions with at least the same weight. Seconds count like repetitions. More weight with fewer repetitions is neither better nor worse.

**Which sets are compared:** each set with the one of last time that is **most like it**; every set of last time is used once.

1. Sets with exactly the same numbers belong together, whatever counts as a warm-up and wherever they stand.
2. Every other set is compared with the one of closest weight that is left; if two are equally close, with the earlier one.
3. Warm-ups are not compared with each other. A set that counts on only one of the two days is compared with a warm-up of the other day only if both have the same place, for example both came first. The set can be better that way, but not worse. A warm-up of last time is only used if today's heaviest set is at least as heavy as the one of last time: a light day is not better than the warm-ups of a heavy one.

An **exercise** is better if at least one set is better and none is worse. Sets that only one of the two workouts has don't matter.

This guarantees two things, whatever is marked as a warm-up: the same workout again is never better, and one raised set with the rest unchanged always is, unless it was a warm-up on both days.

## A goal for each set

A plan can ask for something else in each set of an exercise, for example 40 × 12, 50 × 10 and 60 × 8 (D-059). Then the rules of this section take the place of those above ([`own_goals.dart`](../lib/domain/workout/own_goals.dart)). As long as all sets have the same goal, nothing here applies, and every rule is as it was before; `same_goals_test.dart` compares both with 60,000 made-up workouts. All of this is our own choice, not a study result.

**What the page shows.** Each planned set has its goal, what was done today and what was done last time. With the same goal in every set, one line above the sets says it for all. The goal is always what the plan asked for when the workout started, also if the button offers something else. Past workouts keep their goals but don't show them: there it matters what was done.

**The number of a set** is its place in the plan: the first set that counts today is set 1.

**The numbers on the big button,** the first that applies:

1. **The plan, if its goals were changed since last time,** or if there is no last time in this plan. What a goal leaves open, such as the weight, comes from the same set last time, then from the set before today.
2. **The same set last time.** If it wasn't done then, because the workout ended early or the set was left out, its goal. A set beyond the plan is like the last one of last time, or if that ended early, like the last goal.

**If the user changes the weight today,** the change goes along to the sets after it: 42.5 instead of 40 makes 52.5 out of 50 and 62.5 out of 60. The newest change counts; going back to what was offered ends it. More weight never leads to more than there is a reason for: that is the goal or last time, whichever is heavier, plus what today's set was above both of its own. So whoever does the goal of 40 after 30 last time isn't offered 70 where goal and last time say 60. The step from 40 to 50 is no change, because it was offered. Other repetitions alone change nothing.

If the numbers are rather those of **another set of the plan**, the user only changed the order, and nothing goes along: the weight is closer to that of the other set, its goal or what was done in it last time, and the repetitions are not just those of the set that was offered. So 50 × 10 or 60 × 5 as the first set leaves 50 × 10 as the second, but 42.5 × 12 in a plan with 40 × 12, 42.5 × 10 and 45 × 8 is a change of 2.5 kg. And whoever did 50, 70, 90, 110 last time, leaves out the first set and does the goals 60, 80, 100 is offered 70, 90 and then 110, but not 120.

"Same again" still stands only on numbers that were done last time in this plan, or today. Goals and changed numbers read "Save set", and on the notification "Done".

**Warm-ups.** A planned set counts from the first workout on, however light it is. The app puts the sets beside their goals in their order. Lighter sets before them are warm-ups if the others then fit their goals better:

- What a set is compared with is its goal or, unless the goals were changed since, what was done in it last time, whichever is closer.
- Only sets lighter than the first planned one can be warm-ups. From 80 % of it on, a set counts at first; it becomes a warm-up when the next one shows it: 35 × 8, then 40 × 12.
- **Few repetitions:** a set lighter than the first planned one, with at most half of its repetitions (`fewRepsPercent`), is a warm-up at once, however close its weight is: 35 × 3 before 40 × 12. So the first goal is still offered. If the first set was done with fewer repetitions last time, half of those count. A set that does as much as any planned one, or as one of last time, in weight and repetitions, is never taken for one this way. Several of them are no light day until the workout is finished.
- As long as all sets are below 80 % of the first planned one, the user is warming up, unless it is a light day (as above; but exactly half the weight, often the empty bar, says nothing yet).
- If a finished workout has exactly as many sets as planned, all of them count, as long as the first is above half of the first goal. Except if the others are plainly the first sets of the plan by their numbers: 25, 40 × 12, 50 × 10 was a warm-up and two sets.
- If nobody knows a weight for the first set, neither plan nor last time, nothing is a warm-up by itself.
- The user's word always wins.

**Better than last time.** After sets with the same numbers at the same place, those belong together that were the same set of the plan with the same goal. So 50, 60, 70 after 40, 50, 60 is better in every set. This holds if a workout has the whole plan, or exactly the planned weights of some of it. Everything else is paired by the closest weight, as above, also after the goals were changed. The two guarantees above hold here, too.

**Sets left out.** If fewer sets than planned were done, and their weights are exactly those of other places of the plan, they are taken for those: 50 × 10 and 60 × 8 were the second and third set. Next time the first one is offered from the plan. During a workout the app can't know that: whoever starts with 50 is offered 50 again, as set 2.

**Known limits.** One tap on "Change the numbers" or "warm-up" corrects each of them.

- Somebody who does other weights than planned and leaves a set out in front gets the numbers of the wrong set next time. The goal stands beside them.
- If a set in the middle is removed, the sets after it move up by one.
- With the same repetitions in every set and small steps (40, 42.5, 45, all × 10), 42.5 in the first set looks like the second set, so the change doesn't go along.
- A first set far below its goal, lighter and with half of the repetitions, shows as a warm-up until a heavier set fits the goals better without it, or the workout is finished with all planned sets.
- A pyramid on another day than planned, all sets lighter by one whole step (30, 40, 50), shows 30 as a warm-up until the workout is finished.

## Next set, next exercise

- "Set 3" counts sets without warm-ups. The place in the database counts every set ever logged there, also removed ones, and is never used twice. The screen gives the place back when it logs: whoever comes second with the same place, button or notification, stores nothing and gets the set that is there. The screen then has to read again and show it.
- After an exercise comes the next one with sets left, then those that were skipped, in the order of the plan. Every other order is possible; the app remembers which exercise is open.
- An exercise that isn't in the plan has no number of sets: it goes on, also after a rest, until the user taps "Next". Its first set is enough for the workout to be complete.

## Words for sets

1 to 6 repetitions Max strength, 7 to 20 Muscle building, 21 or more Endurance (D-010).

## Rest

- It starts with the logged set and is stored as its end, a point in time. The next logged set replaces it. An exercise that isn't in the plan has 2 minutes (our own choice).
- With "Start the rest timer by itself" switched off, no rest starts with a set, and the workout has a button for it. The next set ends an old rest all the same.
- After the very last set there is no rest. An exercise that isn't in the plan can always go on, so it keeps its rest.
- What comes after the rest is the next set of the open exercise, or the first one of the next exercise. Page and notification say the same.
- "Done, same again" on the notification logs exactly what the notification says, and only while that is still what comes next: same exercise, same set, same numbers, and the workout is not one left behind on another day. Otherwise nothing is stored, and the notification says so and asks to open the app; a tap on it does that. (Android does not let the button itself open the app.) "+ 30 s" only changes the rest it belongs to.
- "+ 30 s" is added to what is left; after the end it starts again with 30 seconds. "− 30 s" goes down to zero.
- If somebody turns the clock back to before its start, the rest is over instead of standing still. A clock turned forward ends it early.
- A mistaken tap costs no rest: if the newest set is removed, the rest that ran before it runs on, also with its added seconds. If the set comes back, so does its own rest.

## Correct, remove, finish

- A set can be corrected or removed during and after a workout. It keeps its time and place. Removing moves it to the bin, and "Undo" brings it back to its place.
- Leaving early keeps every set. A workout without a set is not saved; if all its sets were removed, it goes to the bin with them, and comes back with the first set that comes back.
- A workout brought back from the bin has the sets it had when it was deleted. Sets removed before that stay in the bin, each with its own time.
- Erasing a plan or an own exercise for good changes no past workout and no "last time" ([`DATA_FORMAT.md`](DATA_FORMAT.md), "The bin").
- The day of a workout is the day at the place where it started, whatever happens to midnight, the time zone or summer time. The end is when the user finishes; if the last set is more than an hour ago, the workout was left behind and ended with that set (our own choice).

## The next workout

Which plan the first page offers ([`next_plan.dart`](../lib/domain/plans/next_plan.dart)):

- With a folder marked "Training now": the plan after the one of that folder that was trained last, in the order of the folder; after the last plan comes the first. Nothing trained yet: the first plan.
- Only the newest workout counts. A skipped plan is not made up for: after Push and Legs comes Push again, not Pull. A plan done twice goes on from there.
- A workout with a plan of another folder, or of none, changes nothing: the current folder goes on where it was. What counts is the folder a plan is in now. When the user marks another folder, that one goes on where it stopped.
- A last plan that has since gone to the archive or the bin keeps its place, so the one after it comes next. A workout in the bin, or without a set, does not count.
- A plan without exercises is left out as long as there is another one.
- Without a current folder: the newest plan, with the others of its folder below it (or those in no folder).

A workout that was not finished comes before all that. One without any set does not: nothing would be lost.

## Starting while another workout is open

- **An open workout without a set is dropped,** also one of the same plan. The new one has today's date and the plan as it is now.
- **One with sets, of another plan or from another day,** is never continued without a word: the app names it, and the day, and asks "Go on with it" or "Finish it and start new". Leaving the question changes nothing.
- One of the same plan from today simply goes on.
- **Left behind:** if the app comes back to a workout that started on another day and in which nothing has happened for more than an hour, no set and no running rest, it shows the first page, where the same choice is. Training past midnight goes on undisturbed.
- **Once the user has chosen to go on,** the page stays for the rest of that day, with the numbers typed so far, however often the phone is locked. On a later day, after an hour without anything, the first page comes again. Numbers typed for the next set but not saved are there again when the user goes on, as long as Android has not ended the app.
- The cross and "back" ask "Finish now?" as long as the page offers another set, also of an exercise that isn't in the plan.
- "Go on later" in "Finish now?" leaves a workout open and leads to the first page, for example to change a setting.

## How long a workout was

From its start to its end, in whole minutes. Above 6 hours no page says a time: somebody forgot to finish it and did so later.

## About how long

The minutes on the first page ([`duration.dart`](../lib/domain/workout/duration.dart)), in steps of five. The numbers are our own choice.

- Trained before: the newest five workouts of this plan. For each, its minutes divided by its sets without warm-ups; the middle of these values times the sets planned now. Left out are workouts with less than half of the planned sets, below 1 minute or above 6 hours.
- Never trained: for every set 4 seconds per repetition or the planned seconds, the planned rest after every set but the very last, and 2 minutes at every exercise for getting it ready and warming up.
