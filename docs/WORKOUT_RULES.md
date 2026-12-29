# Workout rules

What the app computes during and after a workout. The rules are in [`lib/domain/workout/`](../lib/domain/workout), without database or screen; [`workout_service.dart`](../lib/data/workouts/workout_service.dart) is the one way to change a workout, for the screens, the notification and the watch. A rule changes here and there together.

## Warm-ups

A set is a warm-up if it comes **before the first heavy set** of its exercise and is lighter than heavy. Heavy starts at **80 % of the day's heaviest set**; exactly 80 % is heavy. This number is our own choice, not a study result (`heavyFromPercent`).

- What the user says about a set always wins. A set the user calls a warm-up is not the day's heaviest.
- It is computed again for the whole exercise after every logged, corrected, removed or restored set. So 40 kg becomes a warm-up the moment 100 kg is logged, and 80 kg stays a real set after 82.5 kg.
- Exercises without kilos have no warm-ups by themselves.
- **Still warming up:** in a running workout, a light set would count until the heavy one follows. If there is a last time, the app compares with the weight it expects instead: as long as every set so far is lighter than 80 % of it and the last one is heavier than the one before (or the only one), they are shown as warm-ups and the next set is still set 1. Whoever repeats a light weight, or says that it was no warm-up, trains light today, and those sets count. In a finished workout only the rule above counts.

Warm-ups are not counted as sets, not compared, and not in "last time". They are shown apart.

## Last time

The newest finished workout that started earlier and has at least one real set of the same exercise, whichever plan it was in. Workouts and sets in the bin don't count. Today's first real set is compared with the first real one then, the second with the second, and so on. If an exercise comes twice in a workout, the second time is compared with the second time then, if there was one.

## The numbers on "Same again"

The first of these that applies:

1. **Today's previous set, if the user changed the weight today:** any real set today had another weight than rules 2 to 5 said for it, or they said nothing. Other repetitions alone don't count.
2. **The plan, if its weight was changed after last time,** which means after the last real set of that day.
3. **The same set last time.** If there were fewer sets then, the last one of them.
4. **The plan,** as it was when the workout started.
5. **Nothing:** the user enters the numbers.

If a number is missing, for example a plan without a weight, there is no "Same again" and the user enters it.

## Better than last time

A **set** is better if it has more weight with at least as many repetitions, or more repetitions with at least the same weight. Seconds count like repetitions. More weight with fewer repetitions is neither better nor worse.

An **exercise** is better if at least one real set is better than the same set last time and none is worse. Sets that only one of the two workouts has don't matter.

## Next set, next exercise

- "Set 3" counts real sets. The place in the database counts every set ever logged there, also removed ones, and is never used twice. The screen gives the place back when it logs: whoever comes second with the same place, button or notification, stores nothing and gets the set that is there. The screen then has to read again and show it.
- After an exercise comes the next one with sets left, then those that were skipped, in the order of the plan. Every other order is possible; the app remembers which exercise is open.
- An exercise that isn't in the plan is done after one set. "One more set" is always possible.

## Words for sets

1 to 6 repetitions Max strength, 7 to 20 Muscle building, 21 or more Endurance (D-010).

## Rest

- It starts with the logged set and is stored as its end, a point in time. The next logged set replaces it. An exercise that isn't in the plan has 2 minutes (our own choice).
- "+ 30 s" is added to what is left; after the end it starts again with 30 seconds. "− 30 s" goes down to zero.
- If somebody turns the clock back to before its start, the rest is over instead of standing still. A clock turned forward ends it early.
- The rest after a removed set isn't shown; it comes back with the set.

## Correct, remove, finish

- A set can be corrected or removed during and after a workout. It keeps its time and place. Removing moves it to the bin, and "Undo" brings it back to its place.
- Leaving early keeps every set. A workout without a set is not saved; if all its sets were removed, it goes to the bin with them.
- The day of a workout is the day at the place where it started, whatever happens to midnight, the time zone or summer time. The end is when the user finishes; if the last set is more than an hour ago, the workout was left behind and ended with that set (our own choice).
