// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/cardio/cardio_store.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/cardio/cardio_activity.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/platform/backup/backup_folder.dart';
import 'package:jolokilo/platform/backup/nextcloud_access.dart';
import 'package:jolokilo/platform/rest/rest_signal.dart';

import '../../support/services.dart';
import '../workout/samples.dart';

export '../workout/samples.dart';

/// The plans of the approved pictures, with made-up numbers.
const _plans = {
  'push': (
    'Push',
    [
      ('bench_press', 4, 80, 8),
      ('incline_press', 3, 60, 10),
      ('overhead_press', 3, 45, 8),
      ('side_raise', 3, 10, 12),
      ('triceps_pushdown', 3, 30, 12),
    ],
  ),
  'pull': (
    'Pull',
    [
      ('lat_pulldown', 4, 60, 10),
      ('row', 4, 60, 8),
      ('reverse_fly', 3, 8, 12),
      ('biceps_curl', 3, 14, 12),
    ],
  ),
  'legs': (
    'Legs',
    [
      ('squat', 4, 100, 8),
      ('leg_press', 4, 140, 10),
      ('leg_curl', 4, 40, 12),
      ('calf_raise', 4, 60, 12),
    ],
  ),
};

Future<void> addSplit(
  Writer writer, {
  String folder = 'Push Pull Legs',
  bool current = true,
}) async {
  await writer.add(
    Folders.table,
    Folder(id: 'ppl', name: folder, position: 0, isCurrent: current),
  );
  for (final (index, MapEntry(key: id, value: (name, exercises)))
      in _plans.entries.indexed) {
    await writer.add(
      Plans.table,
      Plan(
        id: id,
        folderId: 'ppl',
        name: name,
        position: index,
        created: DateTime.utc(2026, 10, 1 + index),
      ),
    );
    for (final (place, (exercise, sets, weight, reps)) in exercises.indexed) {
      await writer.add(
        PlanExercises.table,
        PlanExercise(
          id: '$id $exercise',
          planId: id,
          exerciseId: exercise,
          position: place,
          sets: sets,
          target: kilos(weight, reps),
          restSeconds: 120,
        ),
      );
    }
  }
}

/// 18:00 in Berlin on this day of December 2026.
Moment evening(int day) =>
    Moment(DateTime.utc(2026, 12, day, 17), offsetMinutes: 60);

/// Does all sets of a plan as planned, starting at [clock]'s time, evenly over
/// [minutes].
Future<String> train(
  AppServices services,
  Clock clock,
  String plan, {
  int minutes = 60,
}) async {
  final start = clock.now;
  final view = await startPlan(services, plan);
  final all = view.exercises.fold(0, (sum, it) => sum + it.setsPlanned!);
  var done = 0;
  for (final (index, it) in view.exercises.indexed) {
    for (var set = 0; set < it.setsPlanned!; set++) {
      done++;
      clock.now = Moment(
        start.utc.add(Duration(seconds: minutes * 60 * done ~/ all)),
        offsetMinutes: start.offsetMinutes,
      );
      await services.workouts.next(index, it.exercise.planned!.target);
    }
  }
  await services.workouts.finish(view.workout.id);
  return view.workout.id;
}

/// Tuesday, 29 December, 18:00. Before it: Push on Thursday, a run on Friday,
/// Legs on Saturday and Pull on Sunday, some in another order than the plan.
Future<(AppServices, Clock)> openSplit(
  WidgetTester tester, {
  bool past = true,
  String folder = 'Push Pull Legs',
  RestSignal? restSignal,
  BackupFolder? backupFolder,
  NextcloudAccess? nextcloud,
}) async {
  final clock = Clock(evening(29));
  Future<void> addPast(AppServices services) async {
    if (!past) return;
    for (final (month, day, plan, minutes) in [
      (11, 28, 'legs', 63),
      (12, 24, 'push', 58),
      (12, 25, 'run', 35),
      (12, 26, 'legs', 61),
      (12, 27, 'pull', 52),
    ]) {
      clock.now = Moment(DateTime.utc(2026, month, day, 17), offsetMinutes: 60);
      if (plan == 'run') {
        await CardioStore(services.database, now: clock.call).add(
          activity: CardioActivity.running,
          seconds: minutes * 60,
          metres: 5200,
        );
      } else {
        await train(services, clock, plan, minutes: minutes);
      }
    }
    clock.now = evening(29);
  }

  Future<void> addPlans(Writer writer) => addSplit(writer, folder: folder);
  if (restSignal != null) {
    // It hears of the past workouts too.
    final services = await openServices(
      tester,
      fill: addPlans,
      now: clock.call,
      restSignal: restSignal,
      backupFolder: backupFolder,
      nextcloud: nextcloud,
    );
    await addPast(services);
    return (services, clock);
  }
  final services = await openServices(
    tester,
    from: _splits[(past, folder)] ??= await storedBy(tester, (services) async {
      await services.database.write(addPlans);
      await addPast(services);
    }, now: clock.call),
    now: clock.call,
    backupFolder: backupFolder,
    nextcloud: nextcloud,
  );
  return (services, clock);
}

/// Filled once for all tests of a file.
final _splits = <(bool past, String folder), Uint8List>{};

/// Six sets of Push, the last one at 17:40.
Future<void> leaveUnfinished(AppServices services, Clock clock) async {
  clock.forward(minutes: -40);
  await startPlan(services, 'push');
  for (var i = 0; i < 4; i++) {
    await services.workouts.next(0, kilos(80, 8));
  }
  await services.workouts.next(1, kilos(60, 10));
  clock.forward(minutes: 20);
  await services.workouts.next(1, kilos(60, 10));
  clock.forward(minutes: 20);
}

/// The past Push with a warm-up, a note and a set that needs more room.
Future<String> pushWithNotes(AppServices services) async {
  final past = (await services.workouts.past()).firstWhere(
    (it) => it.workout.planId == 'push',
  );
  final view = (await services.workouts.workout(past.workout.id))!;
  final sets = view.exercises.first.sets;
  await services.workouts.change(
    sets[0].set.id,
    SetEntry(kilos(42.5, 12), warmupByUser: true),
  );
  await services.workouts.change(
    sets[1].set.id,
    SetEntry(kilos(82.5, 10), note: 'Elbows in'),
  );
  return past.workout.id;
}
