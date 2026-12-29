// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/cardio/cardio_store.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/history/history_queries.dart';
import 'package:jolokilo/data/home/home_queries.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/cardio/cardio_activity.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../../workouts/support.dart';
import '../support.dart';

/// Home, past workouts and cardio on a real database.
void main() {
  late Directory folder;
  late JolokiloDatabase database;
  late Clock clock;
  late WorkoutService service;
  late CardioStore cardio;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
    clock = Clock(berlin('2026-12-24T17:00:00'));
    service = WorkoutService(database, now: clock.call);
    cardio = CardioStore(database, now: clock.call);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<String> run({int? metres}) => cardio.add(
    activity: CardioActivity.running,
    seconds: 1800,
    metres: metres,
  );

  Future<String> train(String plan, {int sets = 1, int minutes = 30}) async {
    final view = await service.begin(plan);
    for (var i = 0; i < sets; i++) {
      await service.next(0, kilos(80, 8));
    }
    clock.forward(minutes: minutes);
    await service.finish(view.workout.id);
    return view.workout.id;
  }

  /// "2026-12-24 Push", from the top of the list.
  Future<List<String>> history() async => [
    for (final it in await database.read.history())
      '${it.when.day} ${switch (it) {
        PastTraining(:final workout) => workout.planName,
        PastCardio(:final entry) => entry.activity,
      }}',
  ];

  group('the first page', () {
    test('goes with the first plan and never comes back', () async {
      expect(await isFirstStart(database), isTrue);
      await addPlans(database);
      expect(await isFirstStart(database), isFalse);
      await database.write((writer) async {
        for (final id in ['push', 'chest']) {
          await writer.change(Plans.table, id, [
            Plans.deletion(Deletion(clock.now.utc)),
          ]);
        }
      });
      expect(await isFirstStart(database), isFalse);
    });

    test('goes with the first cardio, too', () async {
      await cardio.remove(await run());
      expect(await isFirstStart(database), isFalse);
      final home = await readHome(database);
      expect(home.next, isNull);
      expect(home.newestPast, isNull);
    });
  });

  group('home', () {
    setUp(() async {
      await addPlans(database);
      await database.write(
        (writer) => writer.change(Plans.table, 'chest', [Plans.position(1)]),
      );
    });

    test('goes on after the last one, whose sets decide', () async {
      Future<String> next() async =>
          (await readHome(database)).next!.plan.plan.id;
      expect(await next(), 'push');
      final push = await train('push');
      expect(await next(), 'chest');
      clock.forward(days: 1);
      final chest = await train('chest');
      expect(await next(), 'push');

      // Without its only set the workout is no longer one.
      final set = (await service.workout(chest))!.exercises.first.sets.single;
      await service.removeSet(set.set.id);
      expect(await next(), 'chest');
      await service.restoreSet(set.set.id);
      expect(await next(), 'push');
      await service.remove(chest);
      await service.remove(push);
      expect(await next(), 'push');
      final home = await readHome(database);
      expect(home.lastDone, isEmpty);
      expect(home.newestPast, isNull);
      await service.restore(chest);
      expect((await readHome(database)).lastDone, {'chest': '2026-12-25'});
    });

    test('a running workout is offered from its first set on', () async {
      final view = await service.begin('push');
      expect((await readHome(database)).unfinished, isNull);
      await service.next(0, kilos(40, 10));
      final home = await readHome(database);
      expect(home.unfinished!.workout.id, view.workout.id);
      expect(home.newestPast, isNull);
    });

    test('the length follows the past ones', () async {
      expect((await readHome(database)).minutes, 20);
      for (final minutes in [70, 84]) {
        await train('push', sets: 3, minutes: minutes);
        await train('chest');
        clock.forward(days: 2);
      }
      // Closed long after their only sets, so nobody knows how long they took.
      expect((await readHome(database)).next!.plan.plan.id, 'push');
      expect((await readHome(database)).minutes, 20);
      for (var i = 0; i < 5; i++) {
        final view = await service.begin('push');
        for (var set = 0; set < 7; set++) {
          clock.forward(minutes: 6);
          await service.next(set < 3 ? 0 : (set < 5 ? 1 : 2), switch (set) {
            < 3 => kilos(80, 8),
            < 5 => const Effort(reps: 10),
            _ => const Effort(seconds: 40),
          });
        }
        await service.finish(view.workout.id);
        clock.forward(days: 2);
      }
      await train('chest');
      expect((await readHome(database)).minutes, 40);
    });
  });

  group('past workouts', () {
    setUp(() => addPlans(database));

    test('by day with cardio in between, without the bin', () async {
      await train('push');
      final early = await run();
      clock.forward(days: 1);
      await run();
      clock.forward(minutes: 5);
      await train('chest');
      expect(await history(), [
        '2026-12-25 Chest',
        '2026-12-25 running',
        '2026-12-24 running',
        '2026-12-24 Push',
      ]);
      await cardio.remove(early);
      expect(await history(), hasLength(3));
      await cardio.restore(early);
      expect(await history(), hasLength(4));
      final newest = await database.read.newestPast();
      expect((newest! as PastTraining).workout.planName, 'Chest');
    });

    test('over midnight it stays on the day it started', () async {
      clock.now = berlin('2026-12-24T22:50:00');
      await train('push');
      await run();
      expect(await history(), ['2026-12-25 running', '2026-12-24 Push']);
      final entry = (await database.read.history()).last as PastTraining;
      expect(entry.minutes, 30);
    });

    test('after a flight west the days still stand in order', () async {
      // Early on the 25th in Tokyo; ten hours later the 24th in Los Angeles.
      clock.now = Moment(utc('2026-12-24T22:00:00'), offsetMinutes: 540);
      await train('push');
      clock.now = Moment(utc('2026-12-25T06:00:00'), offsetMinutes: -480);
      await run();
      expect(await history(), ['2026-12-25 Push', '2026-12-24 running']);
      // What was done last is the run all the same.
      expect(await database.read.newestPast(), isA<PastCardio>());
    });

    test('the night the clock goes back keeps minutes and day', () async {
      // 02:40 summer time to 02:20 winter time.
      clock.now = Moment(utc('2026-10-25T00:40:00'), offsetMinutes: 120);
      final view = await service.begin('push');
      await service.next(0, kilos(80, 8));
      clock.now = Moment(utc('2026-10-25T01:20:00'), offsetMinutes: 60);
      await service.finish(view.workout.id);
      final entry = (await database.read.history()).single as PastTraining;
      expect(entry.minutes, 40);
      expect(entry.when.day, '2026-10-25');
    });
  });

  group('cardio', () {
    test('remembers the last values of every activity', () async {
      expect(await cardio.newest(), isEmpty);
      await run(metres: 4000);
      clock.forward(days: 1);
      await run(metres: 5200);
      clock.forward(days: 1);
      final ride = await cardio.add(
        activity: CardioActivity.cycling,
        seconds: 3600,
        metres: 0,
      );
      final newest = await cardio.newest();
      expect(newest.keys, [CardioActivity.cycling, CardioActivity.running]);
      expect(newest[CardioActivity.running]!.distanceMetres, 5200);
      expect(newest[CardioActivity.cycling]!.distanceMetres, isNull);
      await cardio.remove(ride);
      expect((await cardio.newest()).keys, [CardioActivity.running]);
    });

    test('correcting keeps the day and the note', () async {
      await database.write(
        (writer) => writer.add(
          CardioEntries.table,
          CardioEntry(
            id: 'c',
            activity: 'running',
            when: berlin('2026-12-20T09:00:00'),
            durationSeconds: 2100,
            note: 'Rain',
          ),
        ),
      );
      expect(
        await cardio.change(
          'c',
          activity: 'walking',
          seconds: 1200,
          metres: 900,
        ),
        isTrue,
      );
      final entry = (await cardio.read('c'))!;
      expect(entry.activity, 'walking');
      expect(entry.when, berlin('2026-12-20T09:00:00'));
      expect((entry.durationSeconds, entry.distanceMetres), (1200, 900));
      expect(entry.note, 'Rain');
      await cardio.remove('c');
      expect(await cardio.read('c'), isNull);
      expect(
        await cardio.change('c', activity: 'running', seconds: 1),
        isFalse,
      );
    });

    test('needs a time', () async {
      for (final seconds in [0, -60]) {
        await expectLater(
          cardio.add(activity: CardioActivity.other, seconds: seconds),
          throwsArgumentError,
        );
      }
    });

    test('an activity of a later version is "other"', () {
      expect(CardioActivity.of('skating'), CardioActivity.other);
      for (final it in CardioActivity.values) {
        expect(CardioActivity.of(it.stored), it);
      }
    });
  });
}
