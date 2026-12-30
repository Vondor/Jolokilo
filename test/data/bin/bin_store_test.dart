// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/data/cardio/cardio_store.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/bin/bin_content.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../support.dart';
import 'support.dart';

void main() {
  late Directory folder;
  late JolokiloDatabase database;
  late Clock clock;
  late BinStore bin;
  late PlanStore plans;
  late WorkoutService workouts;
  late CardioStore cardio;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
    await addTraining(database);
    clock = Clock(today);
    bin = BinStore(database, now: clock.call);
    plans = PlanStore(database, now: clock.call);
    workouts = WorkoutService(database, now: clock.call);
    cardio = CardioStore(database, now: clock.call);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<Plan?> plan(String id) => database.read.one(Plans.table, id);
  Future<List<String>> past() async => [
    for (final it in await workouts.past()) it.workout.id,
  ];
  Future<List<LoggedSet>> setsOf(String workout, int exercise) async => [
    for (final it in (await workouts.workout(
      workout,
    ))!.exercises[exercise].sets)
      it.set,
  ];
  Future<void> binExercise() =>
      database.binOwnExercise('own', now: clock.now.utc);

  group('the list', () {
    test('has every kind, the newest first', () async {
      final run = (await database.read.all(CardioEntries.table)).single.id;
      final weight = (await database.read.all(Measurements.table)).single.id;
      final [workout, other, ...] = await past();
      final set = (await setsOf(other, 0)).first.id;
      for (final delete in <Future<void> Function()>[
        () => plans.binPlan('arms'),
        () => plans.binFolder('folder'),
        binExercise,
        () => workouts.remove(workout),
        () => workouts.removeSet(set),
        () => cardio.remove(run),
        () => BodyStore(database, now: clock.call).remove([weight]),
      ]) {
        await delete();
        clock.forward(minutes: 1);
      }
      expect(await bin.keys(), [
        'measurement $weight',
        'cardio_entry $run',
        'logged_set $set',
        'workout $workout',
        'exercise own',
        'folder folder',
        'plan arms',
      ]);
      final content = await bin.read();
      expect((content.things[5] as BinFolder).plans, hasLength(2));
      expect(content.size, 9);
      expect(content.canGo, 9);
      expect({for (final it in content.things) it.daysLeft}, {28});
      final removed = content.things[2] as BinSet;
      expect(removed.workout.id, other);
      expect(removed.exercise.exerciseName, isNotEmpty);
    });

    test('several sets of one workout are one line', () async {
      final [workout, other, ...] = await past();
      final sets = await setsOf(workout, 1);
      await workouts.removeSet(sets[0].id);
      clock.forward(minutes: 1);
      await plans.binPlan('arms');
      clock.forward(minutes: 1);
      await workouts.removeSet(sets[1].id);
      await workouts.removeSet((await setsOf(other, 0)).first.id);
      final lines = (await bin.read()).lines;
      expect([for (final it in lines) it.length], unorderedEquals([2, 1, 1]));
      expect(lines.last.single, isA<BinPlan>());
    });
  });

  group('bringing back', () {
    test('a folder with its plans, but not one that was deleted '
        'before', () async {
      final before = await rowsOf(database);
      await plans.binPlan('chest');
      clock.forward(minutes: 1);
      final chest = await rowsOf(database);
      await plans.binFolder('folder');
      expect(await bin.keys(), ['folder folder', 'plan chest']);

      final back = await bin.bringBack(await bin.thing('folder folder'));
      expect(await rowsOf(database), {
        ...chest,
        // Which folder is "Training now" is only known to "Undo" right after.
        'folder folder': {...chest['folder folder']!, 'is_current': 0},
      });
      await back!.undo();
      expect(await bin.keys(), ['folder folder', 'plan chest']);

      await bin.bringBack(await bin.thing('folder folder'));
      expect(
        (await bin.bringBack(await bin.thing('plan chest')))!.folder!.name,
        'Split',
      );
      expect(await rowsOf(database), {
        ...before,
        'folder folder': {...before['folder folder']!, 'is_current': 0},
      });
      expect(await bin.keys(), isEmpty);
    });

    test('a plan whose folder is gone stands without one', () async {
      await plans.binPlan('chest');
      clock.forward(minutes: 1);
      await plans.binFolder('folder');
      final before = await rowsOf(database);
      final back = await bin.bringBack(await bin.thing('plan chest'));
      expect(back!.folder, isNull);
      final library = await plans.read();
      expect(
        [for (final it in library.withoutFolder) it.plan.id],
        ['arms', 'chest'],
      );
      // The folder and the plan that went with it are still in the bin.
      expect(await bin.keys(), ['folder folder']);
      await back.undo();
      expect(await rowsOf(database), before);
    });

    test('a workout, without the sets that were removed before', () async {
      final workout = (await past()).first;
      final set = (await setsOf(workout, 0)).first.id;
      await workouts.removeSet(set);
      final before = await rowsOf(database);
      clock.forward(minutes: 1);
      await workouts.remove(workout);
      // A set alone could not be shown anywhere.
      expect(await bin.keys(), ['workout $workout']);
      await bin.bringBack(await bin.thing('workout $workout'));
      expect(await rowsOf(database), before);
      expect(await bin.keys(), ['logged_set $set']);
    });

    test('a workout that lost all its sets comes with the first one '
        'that comes back', () async {
      final view = await workouts.begin('chest');
      final sets = [
        await workouts.next(0, kilos(60, 15)),
        await workouts.next(0, kilos(60, 14)),
      ];
      for (final it in sets) {
        await workouts.removeSet(it.id);
      }
      await workouts.finish(view.workout.id);
      expect(
        await bin.keys(),
        unorderedEquals([for (final it in sets) 'logged_set ${it.id}']),
      );
      final back = await bin.bringBack(
        await bin.thing('logged_set ${sets[1].id}'),
      );
      expect(await past(), contains(view.workout.id));
      expect(await bin.keys(), ['logged_set ${sets[0].id}']);
      await back!.undo();
      expect(await past(), isNot(contains(view.workout.id)));
      expect(await bin.keys(), hasLength(2));

      // Once the sets are erased nothing of the workout is left.
      await bin.empty(await bin.read());
      expect(await workouts.workout(view.workout.id), isNull);
    });

    test('twice, or of something erased, does nothing', () async {
      await plans.binPlan('arms');
      final arms = await bin.thing('plan arms');
      expect(await bin.bringBack(arms), isNotNull);
      expect(await bin.bringBack(arms), isNull);
      final undo = await plans.binPlan('arms');
      await bin.empty(await bin.read());
      expect(await bin.bringBack(arms), isNull);
      await expectLater(undo(), throwsStateError);
      expect((await plan('arms'))!.deletion!.isErased, isTrue);
    });
  });

  group('after four weeks', () {
    test('things go, and past workouts stay as they were', () async {
      final story = await storyOf(database);
      final rows = await rowsOf(database);
      await plans.binPlan('arms');
      await plans.binFolder('folder');
      await binExercise();
      await bin.look();
      await openDaily(bin, clock, 27);
      expect(await bin.keys(), hasLength(3));
      expect({for (final it in (await bin.read()).things) it.daysLeft}, {1});
      await openDaily(bin, clock, 1);

      expect(await bin.keys(), isEmpty);
      expect((await plans.read()).isEmpty, isTrue);
      expect(await database.read.all(PlanExercises.table), isEmpty);
      expect(await database.read.setting(binSetting), isNull);
      expect(await storyOf(database), story);
      final after = await rowsOf(database);
      for (final MapEntry(:key, :value) in rows.entries) {
        if (key.startsWith('workout ')) {
          expect(after[key], {...value, 'folder_id': null});
        } else if (key.startsWith(RegExp('workout_|logged_|cardio_'))) {
          expect(after[key], value);
        }
      }
      // Nothing the user typed is left of them.
      expect(
        [
          for (final it in after.entries)
            if (it.key.startsWith(RegExp('plan |exercise own'))) it.value,
        ].toString(),
        isNot(matches('Push|Chest|Arms|red machine')),
      );

      // "Last time" goes on: a correction of an old workout computes with it.
      final set = (await setsOf((await past()).first, 0)).last;
      await workouts.change(set.id, SetEntry(kilos(1, 1)));
      await workouts.change(set.id, SetEntry.of(set));
      expect(await storyOf(database), story);
    });

    test('an erased plan or exercise can be seen nowhere', () async {
      await plans.binPlan('arms');
      await binExercise();
      await bin.empty(await bin.read());
      expect((await plans.read()).plan('arms'), isNull);
      expect(
        await workouts.start('arms', nameOf: nameOf),
        isA<NothingToStart>(),
      );
      expect(await bin.keys(), isEmpty);
      expect([
        for (final it in await database.read.all(Exercises.table)) it.id,
      ], isNot(contains('own')));
      expect(() => database.restoreOwnExercise('own'), throwsStateError);
    });

    test('the empty row goes with the last workout that needs it', () async {
      await plans.binPlan('arms');
      await binExercise();
      await bin.empty(await bin.read());
      for (final it in await workouts.past()) {
        if (it.workout.planId == 'arms') await workouts.remove(it.workout.id);
      }
      expect(await plan('arms'), isNotNull);
      await bin.empty(await bin.read());
      expect(await plan('arms'), isNull);
      expect(await database.read.one(Exercises.table, 'own'), isNull);
    });

    test('an own exercise stays as long as a plan has it', () async {
      await binExercise();
      await bin.look();
      await openDaily(bin, clock, 40);
      final it = await bin.thing('exercise own') as BinExercise;
      expect(it.stillIn, ['Arms']);
      expect((await bin.read()).canGo, 0);
      await bin.empty(await bin.read());
      expect(
        (await database.read.one(Exercises.table, 'own'))!.ownName,
        'Curl on the red machine',
      );

      // Out of the plan its four weeks begin.
      final undo = await PlanEditor(database).removeExercise('arms own');
      await openDaily(bin, clock, 27);
      expect(await bin.keys(), ['exercise own']);
      await openDaily(bin, clock, 1);
      expect(await bin.keys(), isEmpty);
      await expectLater(undo(), throwsStateError);
    });

    test('an own exercise waits for a plan that is in the bin, too', () async {
      await binExercise();
      await bin.look();
      clock.forward(days: 1);
      await plans.binPlan('arms');
      await bin.look();
      await openDaily(bin, clock, 27);
      expect(await bin.keys(), unorderedEquals(['exercise own', 'plan arms']));
      await openDaily(bin, clock, 1);
      expect(await bin.keys(), isEmpty);
    });

    test('a set of a deleted workout has its own four weeks', () async {
      final workout = (await past()).first;
      final [first, second, ...] = await setsOf(workout, 1);
      await workouts.removeSet(first.id);
      await bin.look();
      await openDaily(bin, clock, 20);
      await workouts.removeSet(second.id);
      clock.forward(minutes: 1);
      await workouts.remove(workout);
      await bin.look();
      await openDaily(bin, clock, 8);
      expect(await database.read.one(LoggedSets.table, first.id), isNull);
      await bin.bringBack(await bin.thing('workout $workout'));
      expect(await bin.keys(), ['logged_set ${second.id}']);
      expect((await bin.thing('logged_set ${second.id}')).daysLeft, 20);
    });

    test('something deleted again has all its days again', () async {
      final undo = await plans.binPlan('arms');
      await bin.look();
      await openDaily(bin, clock, 20);
      expect((await bin.thing('plan arms')).daysLeft, 8);
      await undo();
      clock.forward(minutes: 1);
      await plans.binPlan('arms');
      expect((await bin.thing('plan arms')).daysLeft, 28);
      await openDaily(bin, clock, 27);
      expect(await bin.keys(), ['plan arms']);
      await openDaily(bin, clock, 1);
      expect(await bin.keys(), isEmpty);
    });
  });

  group('looks', () {
    /// Looks after each of these numbers of hours, the first since it was
    /// deleted, and which of them finds the plan gone.
    Future<int?> goneAt(List<int> hours) async {
      await plans.binPlan('arms');
      for (final (index, it) in hours.indexed) {
        clock.forward(minutes: it * 60);
        await bin.look();
        if ((await bin.keys()).isEmpty) return index + 1;
      }
      return null;
    }

    const week = 7 * 24;

    test('once a week: gone at the fourth, not earlier', () async {
      // Nobody looks at the moment of deleting; it counts from there anyway.
      expect(await goneAt([week, week, week, week - 1, 1]), 5);
    });

    test('a little over a week apart: gone at the fourth', () async {
      expect(await goneAt([for (var i = 0; i < 4; i++) week + 5]), 4);
    });

    test('one gap over a week delays by what is over', () async {
      expect(await goneAt([week + 5, week, week, week - 5, 4, 1]), 6);
    });

    test('one gap over a week after days with the app', () async {
      expect(await goneAt([24, week + 5, week, week, 6 * 24 - 5, 4, 1]), 7);
    });

    test('every two weeks: eight weeks at most', () async {
      expect(await goneAt([for (var i = 0; i < 5; i++) 2 * week]), 4);
    });

    test('a few minutes after another look, once it is over', () async {
      await plans.binPlan('arms');
      await openDaily(bin, clock, 27);
      clock.forward(minutes: 24 * 60 - 20);
      await bin.look();
      expect(await bin.keys(), ['plan arms']);
      clock.forward(minutes: 19);
      await bin.look();
      expect(await bin.keys(), ['plan arms']);
      clock.forward(minutes: 1);
      await bin.look();
      expect(await bin.keys(), isEmpty);
    });
  });

  group('a wrong clock', () {
    Moment inDays(int days) =>
        Moment(clock.now.utc.add(Duration(days: days)), offsetMinutes: 60);

    Future<void> look(Moment at) async {
      clock.now = at;
      await bin.look();
    }

    Future<int> left() async => (await bin.thing('plan arms')).daysLeft;

    /// Still there after all of [days] but the last, and then gone.
    Future<void> expectGoneIn(int days) async {
      await openDaily(bin, clock, days - 1);
      expect(await bin.keys(), ['plan arms']);
      await openDaily(bin, clock, 1);
      expect(await bin.keys(), isEmpty);
    }

    test('years ahead costs a week, and nothing once it is right '
        'again', () async {
      for (final daysBefore in [0, 1, 14, 20]) {
        await plans.binPlan('arms');
        await openDaily(bin, clock, daysBefore);
        final right = clock.now;
        await look(inDays(3650));
        await bin.look();
        expect(await left(), 21 - daysBefore);
        // At worst it has its four weeks once more.
        await look(right);
        expect(await left(), 28);
        await openDaily(bin, clock, 27);
        expect(await bin.keys(), ['plan arms']);
        await bin.bringBack(await bin.thing('plan arms'));
        clock.forward(minutes: 1);
      }
    });

    test('years ahead for good: gone after three weeks', () async {
      await plans.binPlan('arms');
      await look(inDays(3650));
      expect(await left(), 21);
      await expectGoneIn(21);
    });

    test('years ahead in the last week: gone at once', () async {
      await plans.binPlan('arms');
      await openDaily(bin, clock, 21);
      await look(inDays(3650));
      expect(await bin.keys(), isEmpty);
    });

    test('deleted while it was behind, and set right: three weeks '
        'left', () async {
      for (final looksBefore in [false, true]) {
        final right = clock.now;
        clock.now = berlin('1970-01-0${looksBefore ? 1 : 2}T00:00:00');
        await plans.binPlan('arms');
        if (looksBefore) await bin.look();
        await look(right);
        expect(await left(), 21);
        await openDaily(bin, clock, 20);
        expect(await bin.keys(), ['plan arms']);
        await bin.bringBack(await bin.thing('plan arms'));
      }
    });

    test('deleted while it was ahead, and set right: all four weeks', () async {
      for (final looksBefore in [false, true]) {
        final right = clock.now;
        clock.now = berlin('2099-01-0${looksBefore ? 1 : 2}T00:00:00');
        await plans.binPlan('arms');
        if (looksBefore) await bin.look();
        await look(right);
        expect(await left(), 28);
        await openDaily(bin, clock, 27);
        expect(await bin.keys(), ['plan arms']);
        await bin.bringBack(await bin.thing('plan arms'));
      }
    });

    test('set back, things stay longer', () async {
      await plans.binPlan('arms');
      await openDaily(bin, clock, 25);
      await look(inDays(-10));
      expect(await left(), 13);
      await expectGoneIn(13);
    });

    test('behind and right again, many times: one week in all', () async {
      await plans.binPlan('arms');
      final right = clock.now;
      for (var i = 0; i < 10; i++) {
        await look(inDays(-900));
        await look(right);
        expect(await left(), 21);
      }
      await expectGoneIn(21);
    });

    test('ahead and right again, many times: nothing in all', () async {
      await plans.binPlan('arms');
      await openDaily(bin, clock, 5);
      final right = clock.now;
      for (var i = 0; i < 10; i++) {
        await look(inDays(3));
        expect(await left(), 20);
        await look(right);
        expect(await left(), 23);
      }
      await expectGoneIn(23);
    });

    test('behind, right, and later ahead: two weeks at worst', () async {
      final right = clock.now;
      clock.now = inDays(-900);
      await plans.binPlan('arms');
      await look(right);
      await openDaily(bin, clock, 13);
      final before = clock.now;
      await look(inDays(900));
      expect(await left(), 1);
      await look(before);
      expect(await left(), 28);
    });

    test('ahead, further each time and never back: a week each', () async {
      await plans.binPlan('arms');
      for (final expected in [21, 14, 7]) {
        await look(inDays(100));
        expect(await left(), expected);
      }
      await look(inDays(100));
      expect(await bin.keys(), isEmpty);
    });

    test('a long holiday looks the same as one that is ahead', () async {
      await plans.binPlan('arms');
      await bin.look();
      clock.forward(days: 60);
      await bin.look();
      expect(await left(), 21);
      await expectGoneIn(21);
    });

    test('a bin from before there was a page has three weeks left', () async {
      clock.now = berlin('2026-11-20T10:00:00');
      await plans.binPlan('arms');
      await look(berlin('2027-03-01T10:00:00'));
      expect(await left(), 21);
    });

    test(
      'a stored time that can not be read counts from the deleting',
      () async {
        await plans.binPlan('arms');
        for (final (broken, expected) in <(Object, int)>[
          ('x', 26),
          ({'last_look_utc_ms': 'x', 'things': <String, Object?>{}}, 24),
          (
            {
              'last_look_utc_ms': 0,
              'things': {
                'plan arms': 'x',
                'plan push': [1, 2],
              },
            },
            22,
          ),
        ]) {
          await database.write((it) => it.setSetting(binSetting, broken));
          clock.forward(days: 2);
          await bin.look();
          expect(await left(), expected);
        }
      },
    );

    for (final (what, stored) in [
      ('is no JSON', '{"last_look_utc_ms": 17'),
      ('is empty', ''),
      (
        'is too late for a date',
        '{"last_look_utc_ms": 8640000000000001, "things": {}}',
      ),
      (
        'is too early for a date',
        '{"last_look_utc_ms": -8640000000000001, "things": {}}',
      ),
    ]) {
      test('a stored time that $what counts as new in the bin', () async {
        await plans.binPlan('arms');
        await bin.look();
        await database.write(
          (it) => it.run('UPDATE setting SET value_json = ? WHERE key = ?', [
            stored,
            binSetting,
          ]),
        );
        expect(await left(), 28);
        clock.forward(days: 2);
        await bin.look();
        expect(await left(), 26);
        // From here on it is counted as always.
        await openDaily(bin, clock, 25);
        expect(await left(), 1);
        await openDaily(bin, clock, 1);
        expect(await bin.keys(), isEmpty);
      });
    }

    test('a stored time that is no JSON does not stop the emptying', () async {
      await plans.binPlan('arms');
      await bin.look();
      await database.write(
        (it) => it.run("UPDATE setting SET value_json = 'x' WHERE key = ?", [
          binSetting,
        ]),
      );
      await bin.empty(await bin.read());
      expect(await bin.keys(), isEmpty);
    });
  });

  group('empty now', () {
    test('only what the user was asked about', () async {
      await plans.binPlan('arms');
      final asked = await bin.read();
      clock.forward(minutes: 1);
      await plans.binPlan('push');
      await bin.empty(asked);
      expect(await bin.keys(), ['plan push']);
    });

    test('workouts that lost all their sets: the archive stays as it '
        'was', () async {
      await plans.archivePlan('push');
      await plans.archivePlan('chest');
      Future<List<(String, String?)>> archive() async => [
        for (final it in (await plans.read()).archive)
          (it.plan.id, it.lastDone),
      ];
      final [_, chest, push, ...] = await past();
      expect(await archive(), [
        ('chest', (await workouts.workout(chest))!.workout.started.day),
        ('push', (await workouts.workout(push))!.workout.started.day),
      ]);
      final view = (await workouts.workout(chest))!;
      for (final exercise in view.exercises) {
        for (final it in exercise.sets) {
          await workouts.removeSet(it.set.id);
        }
      }
      // What the bin still has counts nowhere.
      final before = await archive();
      expect(before.map((it) => it.$1), ['push', 'chest']);
      await bin.empty(await bin.read());
      expect(await workouts.workout(chest), isNull);
      expect(await archive(), before);
    });

    test('a removed set of the workout that runs', () async {
      await workouts.begin('push');
      final set = await workouts.next(0, kilos(80, 8));
      await workouts.next(0, kilos(80, 7));
      await workouts.removeSet(set.id);
      await bin.empty(await bin.read());
      final view = (await workouts.running())!;
      expect(view.exercises.first.sets, hasLength(1));
      await workouts.next(0, kilos(80, 6));
      expect(await workouts.finish(view.workout.id), FinishOutcome.saved);
    });

    test(
      'the last measurement of an own body part takes its name along',
      () async {
        final other = Directory.systemTemp.createTempSync('jolokilo');
        final full = await openerFor(other).open();
        await fill(full);
        final bin = BinStore(full, now: clock.call);
        await bin.empty(await bin.read());
        final after = await rowsOf(full);
        expect(after.keys, isNot(contains('measurement m2')));
        expect(after.keys, isNot(contains('body_part b1')));
        expect(after.keys, contains('measurement m1'));
        expect(after.keys, contains('body_part weight'));
        await full.close();
        other.deleteSync(recursive: true);
      },
    );
  });
}
