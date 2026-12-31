// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What the pages of a test say is what happens, with made-up numbers.
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/progress/test_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/comparable.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/progress/plan_change.dart';
import 'package:jolokilo/domain/progress/questions.dart';
import 'package:jolokilo/domain/progress/test_result.dart';
import 'package:jolokilo/domain/workout/effort_rules.dart';
import 'package:jolokilo/features/progress/try_texts.dart';
import 'package:jolokilo/l10n/generated/app_localizations_de.dart';
import 'package:jolokilo/l10n/generated/app_localizations_en.dart';
import 'package:jolokilo/l10n/generated/app_localizations_pl.dart';

import '../../domain/progress/made_up_people.dart';
import '../../support/services.dart';
import 'samples.dart' show today;
import 'try_samples.dart';

const _place = 'Push bench_press';

/// The numbers that a text names on one side of "instead of".
({int? sets, int? grams, int? reps, int? seconds}) _named(
  String side, {
  required bool isSets,
}) {
  final text = side.replaceAll('\u00a0', ' ');
  String? find(String pattern) => RegExp(pattern).firstMatch(text)?.group(1);
  int? whole(String? it) => it == null ? null : int.parse(it);
  final kilos = find(r'([\d.]+) kg');
  return (
    sets: isSets ? whole(find(r'^(\d+)')) : null,
    grams: kilos == null ? null : (double.parse(kilos) * 1000).round(),
    reps: whole(find(r'× (\d+)') ?? find(r'(\d+) reps?')),
    seconds: whole(find(r'(\d+) second')),
  );
}

void main() {
  final texts = AppLocalizationsEn();

  test(
    'any plan, any history: what is said changes, and back is back',
    () async {
      final folder = Directory.systemTemp.createTempSync('jolokilo');
      final services = await servicesIn(folder, now: () => today);
      addTearDown(() async {
        await services.database.close();
        folder.deleteSync(recursive: true);
      });
      final database = services.database;
      final store = TestStore(database, now: () => today);
      await database.write((it) async {
        await it.add(
          Folders.table,
          const Folder(id: 'split', name: 'Split', position: 0),
        );
        await addPlan(it, 'Push');
      });
      Future<PlanExercise> row() async =>
          (await database.read.one(PlanExercises.table, _place))!;

      final random = Random(111);
      T any<T>(List<T> some) => some[random.nextInt(some.length)];
      int around(int middle) => max(1, middle + random.nextInt(5) - 2);
      final seen = <ProgressChange, int>{};
      for (var turn = 0; turn < 250; turn++) {
        final kind = any(['kilos', 'kilos', 'kilos', 'reps', 'seconds']);
        final reps = 3 + random.nextInt(20), kilos = 10 + random.nextInt(60);
        Effort effort() => switch (kind) {
          'kilos' => Effort(
            weightGrams: any([kilos, kilos, kilos, around(kilos)]) * 1250,
            reps: around(reps),
          ),
          'reps' => Effort(reps: around(reps)),
          _ => Effort(seconds: around(reps) * 5),
        };
        final planned = any([true, true, true, true, false])
            ? effort()
            : kind == 'kilos'
            ? Effort(reps: reps)
            : const Effort();
        final sets = 1 + random.nextInt(5);
        await database.write(
          (it) => it.change(PlanExercises.table, _place, [
            PlanExercises.sets(sets),
            PlanExercises.target(planned),
            PlanExercises.numbersChanged(
              any([null, null, onDay(random.nextInt(60)).utc]),
            ),
          ]),
        );
        final before = await row();
        final done = valuesOf([
          for (var day = 1; day <= random.nextInt(6); day++)
            workoutOn(day * 10, [
              for (var i = 0; i < max(1, sets + random.nextInt(4) - 1); i++)
                effort(),
            ]),
        ], now: onDay(900)).reversed.toList();
        final all = suggestedChanges(
          ProgressChange.values,
          places: [
            PlaceInPlan(
              before,
              goals: SetGoals.same(before.sets, before.target),
              planName: 'Push',
              done: done,
            ),
          ],
          values: done.reversed.toList(),
        );
        for (final wanted in all) {
          seen.update(wanted.change, (it) => it + 1, ifAbsent: () => 1);
          final said = texts.changeAt(wanted.places.single);
          expect(await store.start('bench_press', wanted), isNotNull);
          final after = await row();

          final [now, old] = said
              .replaceFirst(RegExp(r' \((you|your) last .*\)$'), '')
              .split(' instead of ');
          final reason =
              '$said, but ${before.sets} × '
              '${texts.tryInPlan('', '${before.target.weightGrams} g '
                  '${before.target.reps} ${before.target.seconds}')}';
          final isSets = after.sets != before.sets;
          final a = _named(now, isSets: isSets),
              b = _named(old, isSets: isSets);
          void agrees(int? is_, int? was, int? saidNow, int? saidOld) {
            if (is_ == was) {
              // Said only if the same on both sides.
              expect(saidNow ?? is_, is_, reason: reason);
              expect(saidOld ?? was, was, reason: reason);
            } else {
              expect((saidNow, saidOld), (is_, was), reason: reason);
            }
          }

          final Effort(:weightGrams, reps: newReps, :seconds) = after.target;
          final target = before.target;
          agrees(after.sets, before.sets, a.sets, b.sets);
          agrees(weightGrams, target.weightGrams, a.grams, b.grams);
          agrees(newReps, target.reps, a.reps, b.reps);
          agrees(seconds, target.seconds, a.seconds, b.seconds);
          expect(
            isSets || !after.target.isSameAs(target),
            isTrue,
            reason: 'nothing changed: $reason',
          );

          final it = (await store.read(
            'bench_press',
            await services.exerciseList,
          ))!;
          expect(it.back.isExact, isTrue);
          await store.end(it.test!, goBack: true);
          final back = await row();
          expect(back.sets, before.sets, reason: reason);
          expect(back.target.isSameAs(target), isTrue, reason: reason);
        }
      }
      // Every kind of change came often enough to mean something.
      expect(seen.keys.toSet(), ProgressChange.values.toSet());
      expect(seen.values.reduce(min), greaterThan(30), reason: '$seen');
    },
    // 250 turns need 20 seconds on a computer with nothing else to do.
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('stronger or weaker always shows two different numbers', () {
    final random = Random(12);
    var judged = 0;
    for (var turn = 0; turn < 600; turn++) {
      final kind = turn % 3;
      final level = kind == 0 ? 2 + random.nextInt(60) : 8 + random.nextInt(12);
      Effort effort(int more) => switch (kind) {
        0 => Effort(weightGrams: level * 1000 + more * 100, reps: 5),
        1 => Effort(reps: level + more),
        _ => Effort(seconds: level + more),
      };
      final low = random.nextInt(4), high = random.nextInt(4);
      final result = resultOfTest(
        valuesOf([
          for (var i = 0; i < 16; i++)
            workoutOn(1 + i * 7 ~/ 2, [effort(i % 4 < low ? 0 : 1)]),
          for (var i = 0; i < 16; i++)
            workoutOn(58 + i * 7 ~/ 2, [effort(i % 4 < high ? 0 : 1)]),
        ], now: onDay(900)),
        startDay: onDay(56).day,
        endsDay: onDay(112).day,
        moreIsStronger: true,
      );
      if (result.outcome == TestOutcome.cannotTell) continue;
      judged++;
      for (final texts in [
        AppLocalizationsEn(),
        AppLocalizationsDe(),
        AppLocalizationsPl(),
      ]) {
        final (before, now) = texts.beforeAndNow(
          result.measure!,
          result.before!,
          result.now!,
          mustDiffer: true,
        );
        expect(before, isNot(now));
      }
      expect(
        result.now! > result.before!,
        result.outcome == TestOutcome.better,
      );
    }
    expect(judged, greaterThan(50));
  });

  test('averages are as exact as they have to be', () {
    (String, String) both(Measure measure, double a, double b) =>
        texts.beforeAndNow(measure, a, b, mustDiffer: true);
    expect(both(Measure.reps, 11.5, 12), ('11.5 reps', '12 reps'));
    expect(both(Measure.reps, 14.52, 15.4), ('14.5 reps', '15.4 reps'));
    expect(both(Measure.seconds, 11.96, 12.04), (
      '11.96 seconds',
      '12.04 seconds',
    ));
    expect(both(Measure.reps, 10.2, 12.4), ('10 reps', '12 reps'));
    expect(both(Measure.weight, 80100, 80400), ('80.1 kg', '80.4 kg'));
    expect(both(Measure.weight, 4510, 4540), ('4.51 kg', '4.54 kg'));
    expect(both(Measure.weight, 100200, 112700), ('100 kg', '113 kg'));
    expect(texts.beforeAndNow(Measure.reps, 11.8, 12.2, mustDiffer: false), (
      '12 reps',
      '12 reps',
    ));
    expect(
      AppLocalizationsPl().beforeAndNow(
        Measure.reps,
        11.5,
        12,
        mustDiffer: true,
      ),
      ('11,5 powtórzenia', '12 powtórzeń'),
    );
  });
}
