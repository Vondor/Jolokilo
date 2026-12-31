// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/plans/plan_editor.dart';
import 'package:jolokilo/data/plans/plan_goals.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';
import 'package:jolokilo/features/workout/rest/rest_buttons.dart';
import 'package:jolokilo/features/workout/rest/rest_texts.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/platform/rest/rest_notice.dart';

import '../data/support.dart';
import '../features/rest/samples.dart';
import 'support.dart';

/// A goal for each set, from the plan through the database to the numbers that
/// are offered and what the notification says.
void main() {
  late Directory folder;
  late JolokiloDatabase database;
  late Clock clock;
  late WorkoutService service;

  final up = [kilos(40, 12), kilos(50, 10), kilos(60, 8)];

  Future<void> plan(String plan, List<Effort> goals) => database.write(
    (writer) => writer.setGoals('$plan bench_press', SetGoals.each(goals)),
  );

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
    await addPlans(database);
    clock = Clock(berlin('2026-12-20T17:00:00'));
    service = WorkoutService(database, now: clock.call);
    await plan('push', up);
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  String show(Effort it) =>
      '${(it.weightGrams ?? 0) / 1000}x${it.reps}'.replaceAll('.0x', 'x');
  Future<ExerciseView> bench([int index = 0]) async =>
      (await service.running())!.exercises[index];

  /// "50x10 lastTime", what the big button would store.
  Future<String> next([int index = 0]) async {
    final ExerciseView(:next) = await bench(index);
    return '${show(next.numbers)} ${next.from.name}';
  }

  /// "40x12", with "w" for a warm-up.
  List<String> sets(ExerciseView view) => [
    for (final it in view.sets)
      '${show(it.set.done)}${it.isWarmup ? ' w' : ''}',
  ];

  Future<WorkoutView> finish() async {
    final id = (await service.running())!.workout.id;
    clock.forward(minutes: 5);
    await service.finish(id);
    return (await service.workout(id))!;
  }

  Future<WorkoutView> train(List<Effort> done, {String plan = 'push'}) async {
    clock.forward(days: 1);
    await service.begin(plan);
    for (final it in done) {
      clock.forward(minutes: 3);
      await service.next(0, it);
    }
    return finish();
  }

  test(
    'only taps on the big button do the pyramid, today and next time',
    () async {
      for (final from in ['plan', 'lastTime']) {
        clock.forward(days: 2);
        await service.begin('push');
        for (final (index, goal) in up.indexed) {
          expect(await next(), '${show(goal)} $from');
          expect((await bench()).next.number, index + 1);
          await service.next(0, (await bench()).next.numbers);
          expect((await bench()).setsDone, index + 1);
        }
        expect((await bench()).isDone, isTrue);
        final done = await finish();
        expect(sets(done.exercises.first), ['40x12', '50x10', '60x8']);
        expect(done.betterThanLastTime, 0);
      }
    },
  );

  test('warm-ups before it, one is recognised only by the next set', () async {
    await service.begin('push');
    await service.next(0, kilos(20, 10));
    expect(sets(await bench()), ['20x10 w']);
    expect(await next(), '40x12 plan');
    await service.next(0, kilos(35, 8));
    expect(sets(await bench()), ['20x10 w', '35x8']);
    final set = await service.next(0, kilos(40, 12));
    expect(sets(await bench()), ['20x10 w', '35x8 w', '40x12']);
    expect(await next(), '50x10 plan');

    // Removed and back again.
    await service.removeSet(set.id);
    expect(sets(await bench()), ['20x10 w', '35x8']);
    await service.restoreSet(set.id);
    expect(sets(await bench()), ['20x10 w', '35x8 w', '40x12']);

    // And the user's word wins, also after everything was computed again.
    final first = (await bench()).sets[1].set;
    await service.change(first.id, SetEntry(first.done, warmupByUser: false));
    await service.next(0, kilos(50, 10));
    expect(sets(await bench()), ['20x10 w', '35x8', '40x12', '50x10']);
  });

  test('one with few repetitions leaves the first set to come', () async {
    await service.begin('push');
    final set = await service.next(0, kilos(35, 3));
    expect(sets(await bench()), ['35x3 w']);
    expect(await next(), '40x12 plan');
    expect((await bench()).next.number, 1);

    // One tap says that it was a set, another one takes that back.
    await service.change(set.id, SetEntry(set.done, warmupByUser: false));
    expect(sets(await bench()), ['35x3']);
    expect(await next(), '45x10 today');
    await service.change(set.id, SetEntry(set.done, warmupByUser: true));
    expect(await next(), '40x12 plan');
  });

  test('a set removed today is offered again', () async {
    await service.begin('push');
    await service.next(0, up[0]);
    final wrong = await service.next(0, kilos(55, 10));
    expect(await next(), '65x8 today');
    await service.removeSet(wrong.id);
    expect(await next(), '50x10 plan');
    expect((await bench()).next.number, 2);
  });

  test('last time ended early: the missing set comes from the plan', () async {
    await train([kilos(42.5, 12), kilos(50, 10)]);
    clock.forward(days: 1);
    await service.begin('push');
    expect(await next(), '42.5x12 lastTime');
    await service.next(0, kilos(42.5, 12));
    await service.next(0, kilos(50, 11));
    expect(await next(), '60x8 plan');
    final done = await finish();
    expect(done.betterThanLastTime, 1);
    expect(show(done.exercises.first.betterSet!.set.done), '50x11');
  });

  test('the plan was changed: it goes first, and the old workout keeps its '
      'own goals', () async {
    final before = await train(up);
    clock.forward(hours: 1);
    final row = (await database.read.one(
      PlanExercises.table,
      'push bench_press',
    ))!;
    await PlanEditor(
      database,
      now: clock.call,
    ).changeExercise(row, goals: SetGoals.each([...up.reversed]));
    clock.forward(days: 1);
    await service.begin('push');
    for (final goal in up.reversed) {
      expect(await next(), '${show(goal)} changedPlan');
      await service.next(0, goal);
    }
    final after = await finish();
    // The same three sets in another order are not better.
    expect(after.betterThanLastTime, 0);
    expect(sets(after.exercises.first), ['60x8', '50x10', '40x12']);

    final old = (await service.workout(before.workout.id))!.exercises.first;
    expect(
      [for (var i = 1; i < 4; i++) show(old.goals!.of(i))],
      ['40x12', '50x10', '60x8'],
    );
    // The goals are still those of then when a set is corrected.
    final set = old.sets.first.set;
    await service.change(set.id, SetEntry(kilos(37.5, 12)));
    final corrected = (await service.workout(before.workout.id))!;
    expect(sets(corrected.exercises.first), ['37.5x12', '50x10', '60x8']);
  });

  test('another plan with the same in every set stays as it was', () async {
    await train(up);
    clock.forward(days: 1);
    await service.begin('chest');
    final view = await bench();
    expect(view.goalsDiffer, isFalse);
    expect(await next(), '60x15 plan');
    await service.next(0, kilos(40, 10));
    await service.next(0, kilos(60, 15));
    expect(sets(await bench()), ['40x10 w', '60x15']);
  });

  test('the exercise twice in a plan, each with its own goals', () async {
    final down = [kilos(45, 8), kilos(35, 10)];
    await database.write((writer) async {
      final first = (await writer.one(
        PlanExercises.table,
        'push bench_press',
      ))!;
      await writer.add(
        PlanExercises.table,
        PlanExercise(
          id: 'again',
          planId: 'push',
          exerciseId: 'bench_press',
          position: 9,
          sets: 1,
          target: down.first,
          restSeconds: first.restSeconds,
        ),
      );
      await writer.setGoals('again', SetGoals.each(down));
    });
    for (final from in ['plan', 'lastTime']) {
      clock.forward(days: 1);
      await service.begin('push');
      for (final (exercise, goals) in [(0, up), (3, down)]) {
        for (final goal in goals) {
          expect(await next(exercise), '${show(goal)} $from');
          await service.next(exercise, goal);
        }
      }
      expect(sets(await bench(3)), ['45x8', '35x10']);
      await finish();
    }
  });

  test(
    'the notification says and stores the numbers of the next set',
    () async {
      final signal = PretendedSignal();
      Future<RestNotice> notice(String language) async => restNoticeOf(
        (await service.running())!,
        lookupAppLocalizations(Locale(language)),
        vibrates: true,
      )!;
      Future<void> press(RestNotice notice) => pressRestButton(
        'done',
        RestNotice.parse(notice.text),
        opener: openerFor(folder),
        signal: signal,
        now: clock.call,
      );
      Future<List<String?>> words(String language) async {
        final it = await notice(language);
        return [it.words[RestWord.overText], it.words[RestWord.doneButton]];
      }

      const name = 'Name of bench_press';
      await service.begin('push');
      await service.next(0, up[0]);
      expect(await words('en'), ['$name, set 2 of 3: 50 kg × 10', 'Done']);
      expect(await words('de'), ['$name, Satz 2 von 3: 50 kg × 10', 'Fertig']);
      expect(await words('pl'), ['$name, seria 2 z 3: 50 kg × 10', 'Gotowe']);
      final old = await notice('en');
      await press(old);
      expect(sets(await bench()), ['40x12', '50x10']);
      expect(
        signal.shown!.words[RestWord.overText],
        '$name, set 3 of 3: 60 kg × 8',
      );
      // An old notification stores nothing.
      await press(old);
      expect(sets(await bench()), ['40x12', '50x10']);
      await press(signal.shown!);
      expect(sets(await bench()), ['40x12', '50x10', '60x8']);
      await finish();

      // Next time it is the same again. After a correction in the app the old
      // text is no longer true, and nothing else is stored in its place.
      clock.forward(days: 1);
      await service.begin('push');
      final first = await service.next(0, up[0]);
      expect((await words('en')).last, 'Done, same again');
      final shown = await notice('en');
      await service.change(first.id, SetEntry(kilos(42.5, 12)));
      await press(shown);
      expect(sets(await bench()), ['42.5x12']);
      expect(await words('en'), ['$name, set 2 of 3: 52.5 kg × 10', 'Done']);
      await press(await notice('en'));
      expect(sets(await bench()), ['42.5x12', '52.5x10']);
    },
  );
}
