// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/muscles/muscle_balance.dart';
import 'package:jolokilo/domain/muscles/planned_sets.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';

import 'samples.dart';

/// The rules against a second, simple way of counting: every single set is
/// written on a list with the points it gives, a set for a main muscle being
/// 4 points, so that also the average of two weeks is a whole number.
typedef _Tally = ({
  TrainedMuscle muscle,
  String exercise,
  String when,
  int points,
});

int _points(MuscleRole role) =>
    {MuscleRole.main: 4, MuscleRole.helping: 2, MuscleRole.light: 0}[role]!;

void _compare(MuscleBalance balance, List<_Tally> list, {required int weeks}) {
  for (final muscle in TrainedMuscle.values) {
    if (muscle == TrainedMuscle.neck || muscle == TrainedMuscle.outerHips) {
      expect(balance.muscles[muscle], isNull);
      continue;
    }
    final mine = list.where((it) => it.muscle == muscle && it.points > 0);
    final total = mine.fold(0, (sum, it) => sum + it.points) / weeks / 4;
    final it = balance.muscles[muscle]!;
    expect(it.perWeek.hundredths / 100, total);
    expect(
      it.level(const MuscleLimits()),
      total == 0
          ? MuscleLevel.nothing
          : total < 10
          ? MuscleLevel.little
          : total > 20
          ? MuscleLevel.lot
          : MuscleLevel.enough,
    );
    expect(it.from.map((it) => it.exercise.exerciseId).toSet(), {
      for (final it in mine) it.exercise,
    });
    var before = 1 << 30;
    for (final share in it.from) {
      final his = mine.where((it) => it.exercise == share.exercise.exerciseId);
      expect(share.sets, his.length);
      expect(share.workouts, {for (final it in his) it.when}.length);
      expect(
        share.perWeek.hundredths / 100,
        his.fold(0, (sum, it) => sum + it.points) / weeks / 4,
      );
      expect(share.perWeek.hundredths, lessThanOrEqualTo(before));
      before = share.perWeek.hundredths;
    }
  }
}

void main() {
  KnownExercise anExercise(Random random, int id) => known('e$id', {
    for (final muscle in TrainedMuscle.values)
      if (random.nextInt(4) == 0) muscle: MuscleRole.values[random.nextInt(3)],
  }, check: CheckState.values[random.nextInt(3)]);

  test('planned', () {
    for (var seed = 0; seed < 300; seed++) {
      final random = Random(seed);
      final exercises = [for (var i = 0; i < 6; i++) anExercise(random, i)];
      final list = <_Tally>[];
      final notChecked = <String>{};
      final plans = [
        for (var p = 0; p < random.nextInt(6); p++)
          plan(
            'p$p',
            [
              for (var i = 0; i < random.nextInt(6); i++)
                (exercises[random.nextInt(6)], 1 + random.nextInt(6)),
            ],
            times: random.nextInt(4),
            folderId: random.nextInt(5) == 0 ? 'g' : 'f',
            isArchived: random.nextInt(6) == 0,
            isDeleted: random.nextInt(6) == 0,
          ),
      ];
      for (final it in plans) {
        if (it.plan.folderId != 'f') continue;
        if (it.plan.archived != null || it.plan.deletion != null) continue;
        for (var time = 0; time < it.plan.timesPerWeek; time++) {
          for (final one in it.exercises) {
            if (one.exercise.checkState == CheckState.notChecked) {
              notChecked.add(one.exercise.id);
            }
            for (var set = 0; set < one.planned.sets; set++) {
              one.exercise.muscles.forEach(
                (muscle, role) => list.add((
                  muscle: muscle,
                  exercise: one.exercise.id,
                  when: '${it.plan.id} $time',
                  points: _points(role),
                )),
              );
            }
          }
        }
      }
      final balance = plannedBalance(folder, plans);
      _compare(balance, list, weeks: 1);
      expect({for (final it in balance.notChecked) it.exerciseId}, notChecked);
    }
  });

  test('really trained, and the weeks of a muscle', () {
    for (var seed = 0; seed < 300; seed++) {
      final random = Random(seed);
      final exercises = [for (var i = 0; i < 6; i++) anExercise(random, i)];
      // Around the end of summer time.
      final now = Moment(
        DateTime.utc(2026, 10, 24 + random.nextInt(5), random.nextInt(24)),
        offsetMinutes: 60,
      );
      final workouts = [
        for (var w = 0; w < random.nextInt(25); w++)
          workout(
            Moment(
              now.utc.subtract(Duration(minutes: random.nextInt(70 * 24 * 60))),
              offsetMinutes: random.nextInt(20) * 60 - 480,
            ),
            [
              for (var i = 0; i < random.nextInt(5); i++)
                done(exercises[random.nextInt(6)], [
                  for (var s = 0; s < random.nextInt(6); s++)
                    logged(
                      isWarmup: random.nextInt(4) == 0,
                      warmupByUser: [
                        null,
                        null,
                        true,
                        false,
                      ][random.nextInt(4)],
                      isDeleted: random.nextInt(6) == 0,
                    ),
                ]),
            ],
            isDeleted: random.nextInt(8) == 0,
          ),
      ];

      List<_Tally> tally(Set<String> days) => [
        for (final it in workouts)
          if (it.workout.deletion == null &&
              days.contains(it.workout.started.day))
            for (final one in it.exercises)
              for (final set in one.sets)
                if (set.deletion == null && !(set.warmupByUser ?? set.isWarmup))
                  for (final use in one.muscles)
                    (
                      muscle: use.muscle,
                      exercise: one.exercise.exerciseId!,
                      when: it.workout.id,
                      points: _points(use.role),
                    ),
      ];
      // The days one by one on the calendar, today first. A place further east
      // may already have had tomorrow.
      final [year, month, day] = [
        for (final part in now.day.split('-')) int.parse(part),
      ];
      Set<String> days(int from, int to) => {
        for (var ago = from == 0 ? -1 : from; ago < to; ago++)
          DateTime.utc(
            year,
            month,
            day - ago,
          ).toIso8601String().substring(0, 10),
      };

      final shuffled = [...workouts]..shuffle(random);
      for (final period in TrainedPeriod.values) {
        _compare(
          trainedBalance(shuffled, period: period, now: now),
          tally(days(0, period.weeks * 7)),
          weeks: period.weeks,
        );
      }
      final muscle = TrainedMuscle.values[random.nextInt(17)];
      expect(
        [
          for (final it in weeksOfMuscle(muscle, shuffled, now: now))
            it.sets.hundredths / 25,
        ],
        [
          for (var ago = 7; ago >= 0; ago--)
            tally(days(ago * 7, ago * 7 + 7))
                .where((it) => it.muscle == muscle)
                .fold(0, (sum, it) => sum + it.points),
        ],
      );
    }
  });
}
