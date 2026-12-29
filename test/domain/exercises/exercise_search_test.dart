// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/domain/exercises/exercise_search.dart';
import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/exercises/search_words.dart';
import 'package:jolokilo/domain/model/choices.dart';

void main() {
  final list = ExerciseList.parse(File(ExerciseList.asset).readAsStringSync());
  final exercises = [
    for (final it in list.exercises)
      KnownExercise(
        id: it.key,
        names: it.names,
        kind: it.kind,
        muscles: it.muscles,
        checkState: it.checkState,
        equipment: it.equipment,
        isBasic: it.isBasic,
        variationOf: it.variationOf,
      ),
  ];
  final searches = {
    for (final language in ['de', 'en', 'pl'])
      language: ExerciseSearch(exercises, language: language),
  };
  List<String> find(String language, String typed) => [
    for (final it in searches[language]!.find(typed)) it.id,
  ];

  test('nothing typed gives everything, the basic movements first', () {
    final all = searches['en']!.find('  ');
    expect(all, hasLength(741));
    final basics = all.where((it) => it.isBasic).length;
    expect(basics, greaterThanOrEqualTo(30));
    expect(all.take(basics).every((it) => it.isBasic), isTrue);
  });

  test('every name finds its exercise, in every language', () {
    for (final it in exercises) {
      for (final MapEntry(key: language, value: name) in it.names.entries) {
        final found = find(language, name);
        // "Pushups" and "Push-Ups" would be the same, so not always the first.
        expect(found.take(3), contains(it.id), reason: '$language: $name');
      }
    }
  });

  // What people type, and what has to come first.
  const first = {
    'de': {
      'Bankdrücken': 'bench_press',
      'BANKDRUCKEN': 'bench_press',
      'bankdruecken': 'bench_press',
      'bank drücken': 'bench_press',
      'bakdrücken': 'bench_press',
      'bench press': 'bench_press',
      'squat': 'squat',
      'kniebeugen': 'squat',
      'knibeuge': 'squat',
      'klimmzug': 'pull_up',
      'klimzüge': 'pull_up',
      'kreutzheben': 'deadlift',
      'lat zug': 'lat_pulldown',
      'latziehen': 'lat_pulldown',
      'seitheben': 'side_raise',
      'rueckenstrecker': 'back_extension',
      'liegestütze': 'pushups',
      'Liegestuetzen': 'pushups',
    },
    'en': {
      'bench': 'bench_press',
      'bech press': 'bench_press',
      'pullup': 'pull_up',
      'pull ups': 'pull_up',
      'push up': 'pushups',
      'sqaut': 'squat',
      'deadlfit': 'deadlift',
      'lat pull down': 'lat_pulldown',
      'tricep pushdown': 'triceps_pushdown',
      'rows': 'row',
      'rdl': 'romanian_deadlift',
      'ohp': 'overhead_press',
      'situps': 'sit_up',
    },
    'pl': {
      'przysiady': 'squat',
      'przysiady ze sztangą': 'squat',
      'martwy ciag': 'deadlift',
      'wioslowanie': 'row',
      'podciąganie': 'pull_up',
      'pompki': 'pushups',
      'sciaganie drazka': 'lat_pulldown',
      'uginanie mlotkowe': 'hammer_curl',
      'unoszenie bokiem': 'side_raise',
      'rozpietki': 'fly',
    },
  };
  for (final MapEntry(key: language, value: cases) in first.entries) {
    for (final MapEntry(key: typed, value: id) in cases.entries) {
      test('$language: "$typed" finds $id first', () {
        expect(find(language, typed).firstOrNull, id);
      });
    }
  }

  test('words of the own language find exercises that only have an English '
      'name', () {
    for (final (language, typed) in [
      ('de', 'kurzhantel rudern'),
      ('de', 'Kurzhantelrudern'),
      ('de', 'Rudern mit der Kurzhantel'),
      ('en', 'dumbbell rows'),
      ('pl', 'wiosłowanie hantlami'),
    ]) {
      expect(
        find(language, typed),
        contains('one_arm_dumbbell_row'),
        reason: typed,
      );
    }
    expect(find('de', 'enges Bankdrücken'), hasLength(2));
    expect(find('de', 'waden maschine'), contains('smith_machine_calf_raise'));
  });

  test('while a word is typed, its exercise stays in sight', () {
    for (final (language, name, id) in [
      ('de', 'kniebeuge', 'squat'),
      ('en', 'overhead press', 'overhead_press'),
      ('pl', 'wiosłowanie', 'row'),
    ]) {
      for (var end = 5; end <= name.length; end++) {
        final typed = name.substring(0, end);
        expect(find(language, typed).take(5), contains(id), reason: typed);
      }
    }
  });

  test('a word nobody knows does not hide what the others find', () {
    final found = find('en', 'bulgarian split squat');
    expect(found, contains('split_squat_with_dumbbells'));
    expect(found.length, lessThan(10));
  });

  test('nonsense finds nothing', () {
    for (final typed in ['zzzz', 'qwrtx', '???', '🏋']) {
      expect(find('en', typed), isEmpty, reason: typed);
    }
  });

  test('strange input does no harm', () {
    for (final typed in ['.*', '(', '%', 'a' * 5000, 'bench ' * 500]) {
      find('de', typed);
    }
    expect(find('en', 'i'), isNotEmpty);
  });

  test('own exercises come first among equals', () {
    final search = ExerciseSearch([
      KnownExercise.own(
        id: 'mine',
        name: 'Łańcuchowe Bankdrücken',
        kind: ExerciseKind.reps,
        muscles: const {TrainedMuscle.chest: MuscleRole.main},
      ),
      ...exercises,
    ], language: 'pl');
    expect(search.find('lancuchowe').single.id, 'mine');
    expect(search.find('').first.id, 'mine');
  });

  test('every equipment and muscle has its words', () {
    expect(
      wordsForEquipment.keys,
      containsAll({
        for (final it in list.exercises)
          // Says nothing anybody could type.
          if (it.equipment != 'other') it.equipment,
      }),
    );
    expect(wordsForMuscles.keys, containsAll(TrainedMuscle.values));
  });

  test('every other word belongs to a word of some name', () {
    final known = <String>{};
    for (final it in list.exercises) {
      final words = plainWords(it.names['en']!);
      known.addAll(words);
      for (var i = 1; i < words.length; i++) {
        known.add(words[i - 1] + words[i]);
      }
    }
    for (final key in wordsForNames.keys) {
      expect(key.split(' ').any(known.contains), isTrue, reason: key);
    }
  });

  test('a whole search is quick', () {
    final build = Stopwatch()..start();
    final search = ExerciseSearch(exercises, language: 'de');
    build.stop();
    final typed = 'schraegbankdrükcen kurzhantel mti pause';
    final finds = Stopwatch()..start();
    for (var end = 1; end <= typed.length; end++) {
      search.find(typed.substring(0, end));
    }
    finds.stop();
    final each = finds.elapsedMilliseconds / typed.length;
    // ignore: avoid_print
    print(
      'Preparing ${build.elapsedMilliseconds} ms, one letter '
      '${each.toStringAsFixed(1)} ms',
    );
    // Far above what it takes, for a busy computer.
    expect(each, lessThan(100));
  });

  test('the same name', () {
    expect(isSameName('Hip thrust', ' hip-Thrust '), isTrue);
    expect(isSameName('Wiosłowanie', 'wioslowanie'), isTrue);
    expect(isSameName('Row', 'Rows'), isFalse);
  });
}
