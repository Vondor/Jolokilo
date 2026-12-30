// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/muscles/limits_store.dart';
import 'package:jolokilo/data/muscles/trained_workouts.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/muscle_balance.dart';
import 'package:jolokilo/domain/muscles/set_limits.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';

import '../../features/muscles/sample_split.dart';
import '../../features/muscles/sample_training.dart';
import '../../support/services.dart';
import '../../workouts/support.dart';
import '../backup/support.dart' show MemoryPlace, backupsOf;
import '../support.dart' show openerFor;

void main() {
  late Directory folder;
  late AppServices services;
  late Moment now;

  setUp(() async {
    now = tuesday;
    folder = Directory.systemTemp.createTempSync('jolokilo');
    services = await servicesIn(folder, now: () => now);
    await services.database.write(fillSplit);
  });
  tearDown(() async {
    await services.database.close();
    folder.deleteSync(recursive: true);
  });

  Future<List<TrainedWorkout>> read({int weeks = weeksShown}) async => services
      .database
      .trainedWorkouts(await services.exerciseList, now: now, weeks: weeks);

  Future<MuscleBalance> balance([
    TrainedPeriod period = TrainedPeriod.sevenDays,
  ]) async => trainedBalance(
    await read(weeks: period.weeks),
    period: period,
    now: now,
  );

  Future<num> chest([TrainedPeriod period = TrainedPeriod.sevenDays]) async =>
      (await balance(period)).muscles[TrainedMuscle.chest]!.perWeek.hundredths /
      100;

  Future<String> log(
    int days,
    Map<String, int> exercises, {
    String? plan,
    int warmups = 0,
    Deletion? deletion,
  }) => services.database.write(
    (writer) => logWorkout(
      writer,
      daysBefore(days),
      exercises,
      plan: plan,
      warmups: warmups,
      deletion: deletion,
    ),
  );

  test('counts any plan or none, but no warm-ups and no bin', () async {
    expect(await services.database.hasTrained(), isFalse);
    await log(9, {'press': 1}, warmups: 2, deletion: Deletion(now.utc));
    expect(await services.database.hasTrained(), isFalse);
    await log(0, {'press': 3}, plan: 'push', warmups: 2);
    await log(1, {'press': 2});
    await log(2, {'press': 40}, deletion: Deletion(now.utc));
    await log(6, {'press': 1}, plan: 'legs');
    expect(await chest(), 6);
    expect(await services.database.hasTrained(), isTrue);

    final set = (await services.database.read.all(LoggedSets.table)).last;
    await services.database.write(
      (it) => it.change(LoggedSets.table, set.id, [
        LoggedSets.deletion(Deletion(now.utc)),
      ]),
    );
    expect(await chest(), 5);
  });

  test('reads only the time that is asked for', () async {
    for (final days in [6, 7, 13, 14, 55, 56, 400]) {
      await log(days, {'press': 1});
    }
    expect((await read(weeks: 1)).length, 1);
    expect((await read(weeks: 2)).length, 3);
    expect((await read()).length, 5);
    expect(await chest(), 1);
    expect(await chest(TrainedPeriod.fourteenDays), 1.5);
    final plan = await services.database.read.sql(
      'EXPLAIN QUERY PLAN SELECT id FROM workout WHERE started_day >= ? '
      'AND deleted_utc_ms IS NULL',
      ['2026-12-23'],
    );
    expect('${plan.single.columns['detail']}', contains('workout_by_day'));
  });

  test('an evening counts for its day at that place', () async {
    // 23:30 in Berlin on 22 Dec, a day too early for the last 7 days; in UTC
    // and in Tokyo it is another hour, and there even the next day.
    await services.database.write(
      (it) => logWorkout(
        it,
        Moment(DateTime.utc(2026, 12, 22, 22, 30), offsetMinutes: 60),
        {'press': 4},
      ),
    );
    expect(await chest(), 0);
    await services.database.write(
      (it) => logWorkout(
        it,
        Moment(DateTime.utc(2026, 12, 22, 22, 31), offsetMinutes: 540),
        {'press': 3},
      ),
    );
    expect(await chest(), 3);
  });

  test('what WorkoutService really stores', () async {
    final list = await services.exerciseList;
    await services.workouts.start(
      'legs',
      nameOf: (it) => it.ownName ?? list.byKey[it.id]!.nameIn('en'),
    );
    final running = (await services.workouts.running())!;
    for (var i = 0; i < 2; i++) {
      await services.workouts.next(0, kilos(50, 10));
    }
    MuscleSets glutes(MuscleBalance it) => it.muscles[TrainedMuscle.glutes]!;
    expect(glutes(await balance()).perWeek.hundredths, 200);
    await services.workouts.finish(running.workout.id);
    final share = glutes(await balance()).from.single;
    expect((share.sets, share.workouts), (2, 1));
    expect(share.exercise.nameIn('en'), 'My legs_all');
  });

  test('an exercise that was erased for good keeps its copied name', () async {
    await log(1, {'press': 2});
    await services.database.write(
      (it) => it.change(Exercises.table, 'press', [
        Exercises.ownName('?'),
        Exercises.deletion(Deletion(now.utc, withId: Deletion.erased)),
      ]),
    );
    final share = (await balance()).muscles[TrainedMuscle.chest]!.from.single;
    expect(share.exercise.known, isNull);
    expect(share.exercise.nameIn('en'), 'My press');
  });

  group('limits', () {
    final own = SetLimits.of(enoughFrom: 8, enoughUpTo: 16)!;

    test('are kept, and go back to those from studies', () async {
      expect(
        (await services.database.muscleLimits()).forAll,
        SetLimits.standard,
      );
      await services.database.setMuscleLimits(own);
      expect((await services.database.muscleLimits()).forAll, own);
      await services.database.setMuscleLimits(SetLimits.standard);
      expect(await services.database.read.setting(muscleLimitsSetting), isNull);
    });

    test('are in the saved file and in the backup', () async {
      await services.database.setMuscleLimits(own);
      final file = File('${folder.path}/export.json');
      await writeExport(
        services.database,
        file: file,
        exercises: await services.exerciseList,
        language: 'en',
        now: DateTime(2026, 12, 29),
      );
      final export =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      expect(
        export['settings'],
        containsPair('muscle_limits', {'enough_from': 8, 'enough_up_to': 16}),
      );

      final place = MemoryPlace();
      final backups = backupsOf(folder, services.database, now: () => now);
      await backups.backUp(place, placeName: 'folder');
      await services.database.setMuscleLimits(SetLimits.standard);
      await backups.restore(
        await backups.prepare(place, place.files.keys.single),
      );
      final restored = await openerFor(folder).open();
      expect((await restored.muscleLimits()).forAll, own);
      await restored.close();
    });

    test('that nobody could have set are not used', () async {
      for (final strange in [
        'text',
        {'enough_from': 5},
        {'enough_from': 20, 'enough_up_to': 10},
        {'enough_from': 0, 'enough_up_to': 10},
        {'enough_from': 5.5, 'enough_up_to': 10},
      ]) {
        await services.database.write(
          (it) => it.setSetting(muscleLimitsSetting, strange),
        );
        expect(
          (await services.database.muscleLimits()).forAll,
          SetLimits.standard,
          reason: '$strange',
        );
      }
    });
  });
}
