// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/muscles/muscle_balance.dart';
import 'package:jolokilo/domain/muscles/set_count.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';

import 'samples.dart';

/// "Really trained" in `docs/MUSCLE_RULES.md`.
void main() {
  final today = noon('2026-12-29');
  const chest = TrainedMuscle.chest;

  MuscleBalance balance(
    List<TrainedWorkout> workouts, {
    TrainedPeriod period = TrainedPeriod.sevenDays,
    Moment? now,
  }) => trainedBalance(workouts, period: period, now: now ?? today);
  SetCount count(MuscleBalance balance, [TrainedMuscle muscle = chest]) =>
      balance.muscles[muscle]!.perWeek;

  test('warm-ups, removed sets and workouts in the bin do not count', () {
    final result = balance([
      workout(today, [
        done(bench, [
          logged(isWarmup: true),
          logged(isWarmup: true, warmupByUser: false),
          logged(warmupByUser: true),
          logged(isDeleted: true),
          ...sets(3),
        ]),
        done(incline, [logged(isWarmup: true)]),
      ]),
      workout(today, [done(bench, sets(5))], isDeleted: true),
    ]);
    expect(count(result), const SetCount.halves(8));
    expect(count(result, TrainedMuscle.triceps), const SetCount.halves(4));
    expect(result.notChecked, isEmpty, reason: 'incline has only a warm-up');
  });

  test('a workout that is still running counts', () {
    final result = balance([
      workout(today, [done(bench, sets(2))], isRunning: true),
    ]);
    expect(count(result), const SetCount.halves(4));
  });

  test('today and the 6 or 13 days before it', () {
    final each = [
      for (final (day, n) in [
        ('2026-12-29', 1),
        ('2026-12-23', 2),
        ('2026-12-22', 4),
        ('2026-12-16', 8),
        ('2026-12-15', 16),
      ])
        workout(noon(day), [done(bench, sets(n))]),
    ];
    expect(count(balance(each)), const SetCount.halves(2 * 3));
    // 15 sets in two weeks are 7.5 a week.
    final two = balance(each, period: TrainedPeriod.fourteenDays);
    expect(count(two), const SetCount.halves(15));
    final share = two.muscles[chest]!.from.single;
    expect((share.sets, share.workouts), (15, 4));
    expect(share.perWeek, const SetCount.halves(15));
    // One helping set in two weeks: a quarter of a set a week.
    expect(
      count(
        balance([
          workout(noon('2026-12-16'), [done(bench, sets(1))]),
        ], period: TrainedPeriod.fourteenDays),
        TrainedMuscle.triceps,
      ).hundredths,
      25,
    );
  });

  test('the day is the one where the user trained', () {
    // 23 December, 00:30 in Berlin, is still the 22nd in UTC.
    final atNight = Moment(
      DateTime.utc(2026, 12, 22, 23, 30),
      offsetMinutes: 60,
    );
    // 22 December, 23:30 in New York, is already the 23rd in UTC.
    final inNewYork = Moment(
      DateTime.utc(2026, 12, 23, 4, 30),
      offsetMinutes: -300,
    );
    List<TrainedWorkout> one(Moment at) => [
      workout(at, [done(bench, sets(1))]),
    ];
    expect(balance(one(atNight)).isEmpty, isFalse);
    expect(balance(one(inNewYork)).isEmpty, isTrue);
  });

  test('a flight to the west hides nothing, a wrong clock is left out', () {
    // Trained on the 30th in Auckland, then landed in Honolulu on the 29th.
    final auckland = Moment(DateTime.utc(2026, 12, 29, 20), offsetMinutes: 780);
    final honolulu = Moment(DateTime.utc(2026, 12, 30, 7), offsetMinutes: -600);
    expect((auckland.day, honolulu.day), ('2026-12-30', '2026-12-29'));
    final flown = [
      workout(auckland, [done(bench, sets(3))]),
    ];
    expect(count(balance(flown, now: honolulu)), const SetCount.halves(6));
    expect(
      weeksOfMuscle(chest, flown, now: honolulu).last.sets,
      const SetCount.halves(6),
    );
    final nextYear = [
      workout(noon('2027-12-29'), [done(bench, sets(3))]),
    ];
    expect(balance(nextYear).isEmpty, isTrue);
  });

  test('the copied muscles count, not those of today', () {
    final now = known('bench', {chest: asHelping, TrainedMuscle.abs: asMain});
    final result = balance([
      workout(today, [done(bench, sets(2), now: now)]),
    ]);
    expect(count(result), const SetCount.halves(4));
    expect(count(result, TrainedMuscle.abs), const SetCount.halves(0));
    // The copy is not what was checked.
    expect(result.notChecked.single.nameIn('en'), 'The bench');
  });

  test('not checked: by the exercise of today and the copy together', () {
    TrainedExercise one(CheckState check, {Map<TrainedMuscle, MuscleRole>? c}) {
      final it = known('x', {
        chest: asMain,
        TrainedMuscle.neck: asLight,
      }, check: check);
      return done(it, sets(1), muscles: c);
    }

    expect(one(CheckState.notChecked).isNotChecked, isTrue);
    expect(one(CheckState.guess).isNotChecked, isFalse);
    expect(one(CheckState.checked).isNotChecked, isFalse);
    for (final copy in [
      {chest: asMain},
      {chest: asMain, TrainedMuscle.neck: asHelping},
      {chest: asMain, TrainedMuscle.abs: asLight},
      <TrainedMuscle, MuscleRole>{},
    ]) {
      expect(one(CheckState.checked, c: copy).isNotChecked, isTrue);
    }
    expect(done(ownCurl, sets(1), muscles: {}).isNotChecked, isFalse);
    expect(done(incline, sets(1), isErased: true).isNotChecked, isFalse);
  });

  test('an exercise stays one line, and an erased one keeps its name', () {
    final result = balance([
      workout(noon('2026-12-24'), [
        done(bench, sets(2), isErased: true, name: 'Old name'),
        done(bench, sets(1), isErased: true, name: 'Old name'),
      ]),
      workout(today, [
        done(bench, sets(1), isErased: true, name: 'New name'),
        // No link, but the same name as an id: never the same exercise.
        done(incline, sets(1), isErased: true, hasLink: false, name: 'bench'),
        done(squat, sets(1), muscles: {chest: asMain}, hasLink: false),
      ]),
    ]);
    final from = result.muscles[chest]!.from;
    expect(
      [for (final it in from) (it.exercise.nameIn('de'), it.sets, it.workouts)],
      [('New name', 4, 2), ('bench', 1, 1), ('Das squat', 1, 1)],
    );
  });

  test('eight weeks of one muscle, the last one like the last 7 days', () {
    final workouts = [
      workout(today, [done(bench, sets(3))]),
      workout(noon('2026-12-23'), [done(incline, sets(4))]),
      workout(noon('2026-12-22'), [done(bench, sets(5))]),
      workout(noon('2026-11-04'), [done(bench, sets(6))]),
      workout(noon('2026-11-03'), [done(bench, sets(7))]),
    ];
    expect(firstDayOf(today), '2026-11-04');
    final weeks = weeksOfMuscle(chest, workouts, now: today);
    expect(
      [for (final it in weeks) it.sets.hundredths ~/ 100],
      [6, 0, 0, 0, 0, 0, 5, 7],
    );
    expect(
      (weeks.first.firstDay, weeks.first.lastDay),
      ('2026-11-04', '2026-11-10'),
    );
    expect(
      (weeks.last.firstDay, weeks.last.lastDay),
      ('2026-12-23', '2026-12-29'),
    );
    expect(weeks.last.sets, count(balance(workouts)));
    expect(
      () => weeksOfMuscle(TrainedMuscle.neck, workouts, now: today),
      throwsArgumentError,
    );
  });

  test('how often each plan of the folder was done', () {
    final plans = [
      plan('push', [(bench, 3)], times: 2),
      plan('pull', [(ownCurl, 3)], times: 2),
      plan('legs', [(squat, 3)]),
      plan('empty', []),
      plan('other', [(bench, 3)], folderId: 'g'),
    ];
    final workouts = [
      for (final (day, planId) in [
        ('2026-12-29', 'push'),
        ('2026-12-27', 'push'),
        ('2026-12-26', 'pull'),
        ('2026-12-25', null),
        ('2026-12-20', 'pull'),
      ])
        workout(noon(day), [done(bench, sets(1))], planId: planId),
      workout(today, [
        done(squat, [logged(isWarmup: true)]),
      ], planId: 'legs'),
    ];
    List<(String, int, int, bool)> times(TrainedPeriod period) => [
      for (final it in timesOfPlans(
        folder,
        plans,
        workouts,
        period: period,
        now: today,
      ))
        (it.plan.id, it.done, it.wanted, it.isLessThanWanted),
    ];
    expect(times(TrainedPeriod.sevenDays), [
      ('push', 2, 2, false),
      ('pull', 1, 2, true),
      ('legs', 0, 1, true),
    ]);
    expect(times(TrainedPeriod.fourteenDays), [
      ('push', 2, 4, true),
      ('pull', 2, 4, true),
      ('legs', 0, 2, true),
    ]);
  });
}
