// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Made-up things for the tests of the bin. No Flutter here, the child process
/// runs without it.
library;

import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/data/cardio/cardio_store.dart';
import 'package:jolokilo/data/columns.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/bin/bin_content.dart';
import 'package:jolokilo/domain/cardio/cardio_activity.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../../workouts/support.dart';
import '../support.dart';

export '../../workouts/support.dart';

/// The plans of [addPlans], "Arms" with the own exercise in no folder, two
/// workouts of each plan by turns, a run and a body weight.
Future<void> addTraining(JolokiloDatabase database) async {
  await addPlans(database);
  await database.write((writer) async {
    await writer.add(
      Plans.table,
      Plan(
        id: 'arms',
        folderId: null,
        name: 'Arms',
        position: 0,
        created: utc('2026-10-02T12:00:00'),
      ),
    );
    for (final (position, exercise) in ['own', 'bench_press'].indexed) {
      await writer.add(
        PlanExercises.table,
        PlanExercise(
          id: 'arms $exercise',
          planId: 'arms',
          exerciseId: exercise,
          position: position,
          sets: 2,
          target: kilos(20, 12),
          restSeconds: 60,
        ),
      );
    }
  });
  final clock = Clock(berlin('2026-11-01T17:00:00'));
  final service = WorkoutService(database, now: clock.call);
  for (final (round, plan) in [
    'push', 'chest', 'arms', 'push', 'chest', 'arms', //
  ].indexed) {
    final view = await service.begin(plan);
    for (final (index, it) in view.exercises.indexed) {
      for (var set = 0; set < it.setsPlanned!; set++) {
        clock.forward(minutes: 2);
        final target = it.exercise.planned!.target;
        await service.next(
          index,
          Effort(
            weightGrams: target.weightGrams == null
                ? null
                : target.weightGrams! + round * 1000,
            reps: target.reps,
            seconds: target.seconds,
          ),
        );
      }
    }
    await service.finish(view.workout.id);
    clock.forward(days: 2);
  }
  await CardioStore(
    database,
    now: clock.call,
  ).add(activity: CardioActivity.running, seconds: 2100, metres: 5200);
  await BodyStore(database).addWeight(80900, when: clock.now);
}

/// Every row of every table without the settings, by table and id.
Future<Map<String, Columns>> rowsOf(JolokiloDatabase database) async => {
  for (final table in recordTables)
    for (final row in await database.read.sql(
      'SELECT rowid AS _row, * FROM ${table.name}',
    ))
      '${table.name} ${row.columns['id'] ?? row.columns['_row']}': {
        ...row.columns,
      }..remove('_row'),
};

/// All that the pages can say about the workouts outside the bin: names,
/// numbers, muscles, "last time", better or not.
Future<Map<String, String>> storyOf(JolokiloDatabase database) async {
  final service = WorkoutService(database);
  String sets(Iterable<LoggedSet> sets) =>
      [for (final it in sets) LoggedSets.table.columnsOf(it).toString()]
          .join(', ');
  return {
    for (final it in await service.past())
      it.workout.id: await () async {
        final view = (await service.workout(it.workout.id))!;
        return [
          view.workout.planName,
          view.workout.folderName,
          for (final each in view.exercises) ...[
            // Without the id of the exercise nothing of it could be the same.
            WorkoutExercises.table.columnsOf(each.exercise),
            for (final use in each.muscles) '${use.muscle} ${use.role}',
            for (final set in each.sets) '${set.number} ${set.set.isWarmup}',
            sets([for (final set in each.sets) set.set]),
            each.lastTime?.workout.id,
            each.lastTime?.isElsewhere,
            sets(each.lastTime?.sets ?? const []),
          ],
        ].join('\n');
      }(),
  };
}

extension InBin on BinStore {
  Future<List<String>> keys() async => [
    for (final it in (await read()).things) it.key,
  ];

  Future<BinThing> thing(String key) async =>
      (await read()).things.firstWhere((it) => it.key == key);
}

/// Somebody who opens the app once a day.
Future<void> openDaily(BinStore bin, Clock clock, int days) async {
  for (var day = 0; day < days; day++) {
    clock.forward(days: 1);
    await bin.look();
  }
}

/// The end of 2026, long after the workouts.
Moment get today => berlin('2026-12-01T10:00:00');
