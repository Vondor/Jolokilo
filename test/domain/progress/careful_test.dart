// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/careful.dart';

import '../../support/services.dart';
import 'made_up_people.dart';

void main() {
  test('which basic movements use which part, from the real list', () async {
    final folder = Directory.systemTemp.createTempSync('jolokilo');
    final services = await servicesIn(folder);
    addTearDown(() async {
      await services.database.close();
      folder.deleteSync(recursive: true);
    });
    final all = await services.database.knownExercises(
      await services.exerciseList,
    );
    KnownExercise known(String id) => all.firstWhere((it) => it.id == id);
    for (final (region, uses, usesNot) in const [
      (
        BodyRegion.lowerBack,
        ['romanian_deadlift', 'squat', 'deadlift', 'row', 'back_extension'],
        ['bench_press', 'leg_extension', 'biceps_curl'],
      ),
      (
        BodyRegion.knee,
        ['squat', 'leg_press', 'leg_extension', 'leg_curl', 'calf_raise'],
        ['bench_press', 'pull_up'],
      ),
      (
        BodyRegion.shoulder,
        ['bench_press', 'overhead_press', 'side_raise', 'pull_up', 'dips'],
        ['squat', 'leg_curl', 'biceps_curl'],
      ),
      (
        BodyRegion.elbow,
        ['biceps_curl', 'triceps_pushdown', 'bench_press', 'pull_up'],
        ['squat', 'side_raise'],
      ),
      (
        BodyRegion.hip,
        ['squat', 'hip_thrust', 'romanian_deadlift', 'lunge'],
        ['bench_press', 'biceps_curl'],
      ),
      (BodyRegion.other, ['squat', 'biceps_curl'], <String>[]),
    ]) {
      for (final id in uses) {
        expect(region.isUsedBy(known(id)), isTrue, reason: '$region, $id');
      }
      for (final id in usesNot) {
        expect(region.isUsedBy(known(id)), isFalse, reason: '$region, $id');
      }
    }
  });

  test('a part that this app does not know stops everything', () {
    expect(BodyRegion.of('left_big_toe'), BodyRegion.other);
    const unknown = KnownExercise(
      id: 'x',
      names: {'en': 'X'},
      kind: ExerciseKind.weightAndReps,
      muscles: {},
      checkState: CheckState.notChecked,
    );
    expect(BodyRegion.knee.isUsedBy(unknown), isTrue);
  });

  test('careful up to and including the last day', () {
    CarefulWith it(String region, String? until) => CarefulWith(
      id: region,
      region: region,
      sinceDay: onDay(1).day,
      untilDay: until,
    );
    expect(
      carefulRegions([
        it('hip', null),
        it('knee', onDay(9).day),
        it('lower_back', onDay(10).day),
      ], now: onDay(10)),
      [BodyRegion.lowerBack, BodyRegion.hip],
    );
  });

  test('"not now" after pain does not end the care', () {
    ProgressAnswer it(int day, String? answer) => ProgressAnswer(
      id: '$day',
      exerciseId: 'x',
      question: 'why_weaker',
      answer: answer,
      asked: onDay(day),
    );
    expect(hurtsHere([it(1, 'pain'), it(2, null)]), isTrue);
    expect(hurtsHere([it(1, 'pain'), it(2, 'pain_over')]), isFalse);
    expect(hurtsHere(const []), isFalse);
  });
}
