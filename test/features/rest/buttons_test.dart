// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/workouts/workout_queries.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';
import 'package:jolokilo/domain/workout/workout_view.dart';
import 'package:jolokilo/features/workout/rest/rest_buttons.dart';
import 'package:jolokilo/features/workout/rest/rest_texts.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/platform/rest/rest_notice.dart';

import '../../data/support.dart';
import '../../workouts/support.dart';
import 'samples.dart';

/// The buttons of the notification, on a real database with its own
/// connection, as in the engine that Android starts for them.
void main() {
  late Directory folder;
  late JolokiloDatabase database;
  late Clock clock;
  late WorkoutService app;
  late PretendedSignal signal;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
    await addPlans(database);
    clock = Clock(berlin('2026-12-24T17:00:00'));
    app = WorkoutService(database, now: clock.call);
    signal = PretendedSignal();
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<RestNotice> notice([String language = 'en']) async => restNoticeOf(
    (await app.running())!,
    lookupAppLocalizations(Locale(language)),
    vibrates: true,
  )!;

  Future<void> press(String kind, RestNotice notice) => pressRestButton(
    kind,
    // What Android kept is text.
    RestNotice.parse(notice.text),
    opener: openerFor(folder),
    signal: signal,
    now: clock.call,
  );

  Future<List<LoggedSet>> sets() async => [
    for (final it in (await app.running())!.exercises)
      for (final set in it.sets) set.set,
  ];

  test('every text makes sense alone, in three languages', () async {
    await app.begin('push');
    await app.next(0, kilos(80, 8));
    for (final (language, countdown, over, done) in [
      (
        'en',
        'Next: Name of bench_press, set 2 of 3',
        'Name of bench_press, set 2 of 3: 80 kg × 8',
        'Done, same again',
      ),
      (
        'de',
        'Als Nächstes: Name of bench_press, Satz 2 von 3',
        'Name of bench_press, Satz 2 von 3: 80 kg × 8',
        'Fertig, noch mal so',
      ),
      (
        'pl',
        'Następnie: Name of bench_press, seria 2 z 3',
        'Name of bench_press, seria 2 z 3: 80 kg × 8',
        'Gotowe, tak samo',
      ),
    ]) {
      final words = (await notice(language)).words;
      expect(words.keys, unorderedEquals(RestWord.values));
      expect(words[RestWord.countdownText], countdown);
      expect(words[RestWord.overText], over);
      expect(words[RestWord.doneButton], done);
    }
  });

  test('"Done, same again" stores the set and starts the next rest', () async {
    await app.begin('push');
    await app.next(0, kilos(80, 8));
    clock.forward(minutes: 2);
    await press('done', await notice());

    final [_, second] = await sets();
    expect(second.done.isSameAs(kilos(80, 8)), isTrue);
    expect(second.from, LoggedFrom.notification);
    expect(signal.news, ['ends 17:04:00']);
    expect(signal.shown!.words[RestWord.overText], contains('set 3 of 3'));
    expect(signal.shown!.setId, second.id);
  });

  test(
    'two taps, and one in the app at the same time, store one set',
    () async {
      await app.begin('push');
      await app.next(0, kilos(80, 8));
      final shown = await notice();
      final place = (await app.running())!.open!.next.place;
      await Future.wait([
        press('done', shown),
        press('done', shown),
        app.log(
          shown.done!.workoutExerciseId,
          place: place,
          entry: SetEntry(kilos(80, 8)),
        ),
      ]);
      expect(await sets(), hasLength(2));

      // The one from the bin does not come back as a copy either.
      await app.removeSet((await sets()).last.id);
      await press('done', shown);
      expect(await sets(), hasLength(1));
    },
  );

  test('goes on to the next exercise, and ends with the last set', () async {
    await app.begin('push');
    for (var i = 0; i < 3; i++) {
      await app.next(0, kilos(80, 8));
    }
    final dips = await notice();
    expect(dips.words[RestWord.overText], 'Name of dips, set 1 of 2: 10 reps');
    // Only the plan says so; nothing was done yet.
    expect(dips.words[RestWord.doneButton], 'Done');
    await press('done', dips);
    expect((await app.running())!.open!.exercise.exerciseId, 'dips');

    await app.next(2, const Effort(seconds: 40));
    await app.next(2, const Effort(seconds: 40));
    await app.next(1, const Effort(reps: 10));
    // Nothing is left to rest for.
    final view = (await app.running())!;
    expect(view.isDone, isTrue);
    expect(view.rest, isNull);
  });

  test('the last set of all takes the notification away', () async {
    await app.begin('push');
    for (final exercise in [1, 1, 2, 2, 0, 0]) {
      await app.next(exercise, switch (exercise) {
        0 => kilos(80, 8),
        1 => const Effort(reps: 10),
        _ => const Effort(seconds: 40),
      });
    }
    await press('done', await notice());
    expect((await app.running())!.isDone, isTrue);
    expect(signal.news, ['clear']);
  });

  test(
    '"+ 30 s" adds time, also after the end, but only to its own rest',
    () async {
      final view = await app.begin('push');
      await app.next(0, kilos(80, 8));
      final first = await notice();
      clock.forward(seconds: 60);
      await press('more', first);
      expect(signal.news, ['ends 17:02:30']);
      clock.forward(minutes: 5);
      await press('more', first);
      expect(signal.news, ['ends 17:06:30']);

      // The next set was logged in the app meanwhile.
      await app.next(0, kilos(80, 8));
      await press('more', first);
      expect(signal.news, ['ends 17:08:00']);

      await app.endRest(view.workout.id);
      await press('more', first);
      expect(signal.news, ['clear']);
    },
  );

  test('"Done" stores only what the text says, for what was done', () async {
    final view = await app.begin('push');
    await app.next(0, kilos(80, 8));
    // The rack is taken: chin-ups instead of it.
    await app.addExercise(view.workout.id, 'own', nameOf: nameOf);
    final own = await app.next(3, kilos(20, 12));
    final shown = await notice();
    expect(
      shown.words[RestWord.overText],
      'Curl on the red machine, set 2: 20 kg × 12',
    );
    await press('done', shown);
    expect((await sets()).last.workoutExerciseId, own.workoutExerciseId);
    expect((await sets()).last.done.isSameAs(kilos(20, 12)), isTrue);
    expect(await sets(), hasLength(3));
    expect(signal.shown!.words[RestWord.overText], contains('set 3'));

    // The user moved on: then it is the next exercise that is shown.
    await app.openExercise(view.exercises.first.exercise.id);
    expect((await notice()).words[RestWord.overText], contains('bench_press'));
  });

  test('"Done" stores nothing if its text is no longer true', () async {
    final view = await app.begin('push');
    await app.next(0, kilos(80, 8));
    final shown = await notice();
    Future<void> expectNothing() async {
      final before = [for (final it in await sets()) it.id];
      signal.news;
      await press('done', shown);
      expect([for (final it in await sets()) it.id], before);
      expect(
        signal.shown!.words[RestWord.overText],
        'Nothing was saved. Please open the app.',
      );
      expect(signal.shown!.done, isNull);
    }

    // Another exercise is open.
    await app.openExercise(view.exercises[1].exercise.id);
    await expectNothing();
    // The set before was corrected, so other numbers come next.
    await app.openExercise(view.exercises.first.exercise.id);
    final set = (await sets()).single;
    await app.change(set.id, SetEntry(kilos(85, 8)));
    await expectNothing();
    // Other numbers were logged at its place.
    await app.next(0, kilos(85, 8));
    await expectNothing();
    await app.removeSet((await sets()).last.id);
    await expectNothing();
    // Three days later.
    await app.change(set.id, SetEntry(kilos(80, 8)));
    clock.forward(days: 3);
    await expectNothing();
  });

  test('after the end of the workout a button only cleans up', () async {
    final view = await app.begin('push');
    await app.next(0, kilos(80, 8));
    final shown = await notice();
    await app.finish(view.workout.id);
    await press('done', shown);
    expect(signal.shown!.done, isNull);
    await press('more', shown);
    expect(signal.news.last, 'clear');
    expect((await app.workout(view.workout.id))!.setsDone, 1);
  });

  test('with the switch off, the set is stored and no rest starts', () async {
    await app.begin('push');
    await app.next(0, kilos(80, 8));
    final shown = await notice();
    await database.write((it) => it.setSetting(restStartsSetting, 'false'));
    await press('done', shown);
    expect(await sets(), hasLength(2));
    expect(signal.news, ['clear']);
  });

  test('no button without numbers, no "4 of 3" beyond the plan', () async {
    await app.begin('push');
    for (var i = 0; i < 3; i++) {
      await app.next(0, kilos(80, 8));
    }
    final own = await app.addExercise(
      (await app.running())!.workout.id,
      'own',
      nameOf: nameOf,
    );
    expect(own, isNotNull);
    final shown = await notice();
    expect(shown.done, isNull);
    expect(shown.text, isNot(contains('"done"')));
    expect(shown.words[RestWord.overText], 'Curl on the red machine, set 1');

    // An exercise that isn't in the plan can always go on.
    final ExerciseView(:exercise, :next) = (await app.running())!.open!;
    await app.log(
      exercise.id,
      place: next.place,
      entry: SetEntry(kilos(20, 12)),
    );
    expect((await app.running())!.rest, isNotNull);
  });
}
