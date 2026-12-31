// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/share/share_file.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';

import 'support.dart';

/// A good file as JSON, to break one thing after the other.
Map<String, Object?> _good() => {
  'format': 'jolokilo-plans',
  'format_version': 1,
  'folder': 'My split',
  'plans': [
    {
      'name': 'Push',
      'exercises': [
        {
          'exercise': 'bench_press',
          'sets': [
            {'weight_g': 40000, 'reps': 12},
            {'reps': 8},
          ],
          'rest_s': 120,
        },
        {
          'own_exercise': 0,
          'sets': [
            {'duration_s': 30},
          ],
          'rest_s': 0,
        },
      ],
    },
    {'name': 'Pull', 'exercises': <Object?>[]},
  ],
  'own_exercises': [
    {
      'name': 'Wall sit',
      'kind': 'seconds',
      'muscles': {'front_thighs': 'main'},
    },
  ],
};

Uint8List _bytes(Object? json) => utf8.encode(jsonEncode(json));

ShareProblem? _problemOf(Uint8List bytes) {
  try {
    readShared(bytes, kinds: sampleKinds);
    return null;
  } on ShareException catch (error) {
    return error.problem;
  }
}

ShareProblem? _of(Object? json) => _problemOf(_bytes(json));

/// The good file with [value] at [path]; without a value the field is gone.
ShareProblem? _with(List<Object> path, Object? value, {bool gone = false}) {
  final json = jsonDecode(jsonEncode(_good()));
  dynamic at = json;
  for (final step in path.take(path.length - 1)) {
    // ignore: avoid_dynamic_calls
    at = at[step];
  }
  if (gone) {
    (at as Map<String, Object?>).remove(path.last);
  } else {
    // ignore: avoid_dynamic_calls
    at[path.last] = value;
  }
  return _of(json);
}

void main() {
  const broken = ShareProblem.broken;

  test('what was written is read again, whatever it was', () {
    final random = Random(118);
    for (var i = 0; i < 400; i++) {
      final plans = randomPlans(random);
      final bytes = writeShared(plans);
      final read = readShared(bytes, kinds: sampleKinds);
      expect(textOf(read), textOf(plans));
      expect(writeShared(read), bytes);
      expect(
        textOf(
          readShared(writeShared(plans.withoutWeights()), kinds: sampleKinds),
        ),
        textOf(plans.withoutWeights()),
      );
      expect(plans.withoutWeights().hasWeights, isFalse);
    }
  });

  test('a file that was written can always be read', () {
    // Numbers and names no page takes, but an older database may have.
    const wild = SharedPlans(
      folder: '\u200b',
      plans: [
        SharedPlan('a\nb', [
          SharedExercise(
            ListedShared('bench_press'),
            goals: SetGoals.same(
              120,
              Effort(weightGrams: 5000000, reps: 123456),
            ),
            restSeconds: 99999,
          ),
          SharedExercise(
            ListedShared('plank'),
            goals: SetGoals.same(1, Effort(seconds: 0)),
            restSeconds: 0,
          ),
          SharedExercise(
            ListedShared('bench_press'),
            goals: SetGoals.same(1, Effort()),
            restSeconds: 0,
          ),
        ]),
      ],
    );
    expect(textOf(readShared(writeShared(wild), kinds: sampleKinds)), [
      'folder –',
      'plan a b',
      '  bench_press, rest 3600: ${List.filled(99, '999000 9999 null').join(' | ')}',
      '  plank, rest 0: null null 1',
      '  bench_press, rest 0: null 10 null',
    ]);
  });

  test('nothing to share, or too much of it', () {
    ShareProblem? problem(SharedPlans plans) {
      try {
        writeShared(plans);
        return null;
      } on ShareException catch (error) {
        return error.problem;
      }
    }

    SharedPlan plan(int exercises, {int sets = 1}) => SharedPlan('Push', [
      for (var i = 0; i < exercises; i++)
        SharedExercise(
          const ListedShared('bench_press'),
          goals: SetGoals.same(sets, const Effort(reps: 8)),
          restSeconds: 60,
        ),
    ]);
    SharedPlans folder(int plans, SharedPlan plan) =>
        SharedPlans(folder: 'All', plans: List.filled(plans, plan));

    expect(problem(SharedPlans(plans: [plan(0)])), ShareProblem.empty);
    expect(problem(folder(3, plan(0))), ShareProblem.empty);
    expect(problem(folder(0, plan(0))), ShareProblem.empty);
    expect(problem(folder(100, plan(10))), isNull);
    expect(problem(folder(101, plan(1))), ShareProblem.tooBig);
    expect(problem(folder(10, plan(101))), ShareProblem.tooBig);
    expect(problem(folder(5, plan(100, sets: 10))), isNull);
    expect(problem(folder(6, plan(100, sets: 10))), ShareProblem.tooBig);
  });

  test('the good file is good, also with fields of a later app', () {
    expect(_of(_good()), isNull);
    expect(_with(['made_by'], 'somebody'), isNull);
    expect(_with(['plans', 0, 'colour'], {'a': 1}), isNull);
    // A field that is empty counts as missing.
    expect(_with(['plans', 0, 'exercises', 0, 'own_exercise'], null), isNull);
  });

  test('other files are told apart', () {
    expect(_problemOf(Uint8List(0)), ShareProblem.notPlans);
    expect(_problemOf(utf8.encode('hello')), ShareProblem.notPlans);
    expect(_problemOf(utf8.encode('%PDF-1.7')), ShareProblem.notPlans);
    expect(
      _problemOf(Uint8List.fromList([0xff, 0xd8, 0, 1])),
      ShareProblem.notPlans,
    );
    for (final json in [null, 1, 'x', <Object?>[], <String, Object?>{}]) {
      expect(_of(json), ShareProblem.notPlans);
    }
    expect(_with(['format'], 'other'), ShareProblem.notPlans);
    expect(_with(['format'], 7), ShareProblem.notPlans);
    expect(
      _problemOf(utf8.encode('JOLOKILO-BACKUP 1\n{"app":"jolokilo"}\n')),
      ShareProblem.isBackup,
    );
    expect(
      _problemOf(utf8.encode('{\n  "format": "jolokilo-export",\n')),
      ShareProblem.isExport,
    );
    // Of another file that is too big, that is not what matters.
    expect(_problemOf(Uint8List(ShareLimits.bytes + 1)), ShareProblem.notPlans);
    // Both can be big, and it still helps to know what they are.
    expect(
      _problemOf(
        Uint8List(ShareLimits.bytes + 1)
          ..setAll(0, utf8.encode('JOLOKILO-BACKUP 1\n')),
      ),
      ShareProblem.isBackup,
    );
  });

  test('cut off anywhere it is refused, never half read', () {
    final bytes = _bytes(_good());
    for (var length = 0; length < bytes.length; length++) {
      expect(
        _problemOf(Uint8List.sublistView(bytes, 0, length)),
        anyOf(broken, ShareProblem.notPlans),
      );
    }
    expect(_problemOf(Uint8List.sublistView(bytes, 0, 100)), broken);
  });

  test('with any byte changed it is read or refused, and nothing else', () {
    final bytes = _bytes(_good());
    final random = Random(7);
    for (var i = 0; i < 20000; i++) {
      final changed = Uint8List.fromList(bytes);
      for (var n = random.nextInt(3); n >= 0; n--) {
        changed[random.nextInt(changed.length)] = random.nextInt(256);
      }
      _problemOf(changed);
    }
  });

  test('any value in any place is read or refused, and nothing else', () {
    const values = [
      null, true, -1, 0, 1, 7.5, 9007199254740993, '', 'x', 'main', //
      <Object?>[], <String, Object?>{}, [null], [1], {'name': 1},
    ];
    var refused = 0;
    void walk(Object? json, List<Object> path) {
      final steps = switch (json) {
        final Map<String, Object?> it => it.entries.map(
          (it) => (it.key, it.value),
        ),
        final List<Object?> it => it.indexed.map((it) => (it.$1, it.$2)),
        _ => const <(Object, Object?)>[],
      };
      for (final (Object step, value) in steps) {
        for (final other in values) {
          if (_with([...path, step], other) != null) refused++;
        }
        if (step is String) _with([...path, step], null, gone: true);
        walk(value, [...path, step]);
      }
    }

    walk(_good(), []);
    expect(refused, greaterThan(300));
  });

  test('a newer version or an unknown exercise needs a newer app', () {
    expect(_with(['format_version'], 2), ShareProblem.newer);
    expect(_with(['format_version'], 0), broken);
    expect(_with(['format_version'], '1'), broken);
    expect(_with(['format_version'], 1.5), broken);
    expect(
      _with(['plans', 0, 'exercises', 0, 'exercise'], 'moon_press'),
      ShareProblem.newer,
    );
    // It looks no further, because a newer file can look quite different.
    expect(
      _of({'format': 'jolokilo-plans', 'format_version': 9, 'plans': 1}),
      ShareProblem.newer,
    );
  });

  test('a field that is there twice', () {
    final good = jsonEncode(_good());
    ShareProblem? of(String from, String to) {
      expect(good, contains(from));
      return _problemOf(utf8.encode(good.replaceFirst(from, to)));
    }

    for (final (from, to) in [
      ('"folder"', '"folder":"Other","folder"'),
      ('"rest_s"', '"rest_s":60, "rest_s"'),
      ('"reps":12', '"reps":12,"reps" \n :12'),
      // Written in another way it is still the same name.
      ('"reps":12', r'"reps":12,"\u0072eps":12'),
      ('"main"}', '"main","front_thighs":"main"}'),
      // Also where the app does not look.
      ('"folder"', r'"x":[{"\"":1,"\"":2}],"folder"'),
    ]) {
      expect(of(from, to), broken, reason: to);
    }
    // The same name in another object, or as a text, is none.
    expect(of('"folder"', '"x":{"folder":["a","a"]},"folder"'), isNull);
    expect(of('My split', r'\"folder\":\\'), isNull);
  });

  test('numbers outside what a page takes', () {
    for (final (field, bad) in [
      ('weight_g', [-1, 999001, 82.5, 1e3, double.maxFinite, '80', true]),
      ('reps', [0, -5, 10000, 8.0, 1 << 60, '8', null]),
    ]) {
      for (final value in bad) {
        // An empty weight is one the sender did not give.
        expect(
          _with(['plans', 0, 'exercises', 0, 'sets', 0, field], value),
          broken,
          reason: '$field $value',
        );
      }
    }
    for (final value in [-1, 3601, 0.5, null, '60']) {
      expect(_with(['plans', 0, 'exercises', 0, 'rest_s'], value), broken);
    }
    // More digits than a whole number has, and what is no JSON at all.
    for (final text in ['99999999999999999999999', 'NaN', 'Infinity', '08']) {
      expect(
        _problemOf(
          utf8.encode(jsonEncode(_good()).replaceFirst('40000', text)),
        ),
        broken,
        reason: text,
      );
    }
  });

  test('numbers that do not belong to the kind of exercise', () {
    const first = ['plans', 0, 'exercises', 0, 'sets', 0];
    const own = ['plans', 0, 'exercises', 1, 'sets', 0];
    expect(_with([...first, 'duration_s'], 30), broken);
    expect(_with([...own, 'reps'], 30), broken);
    expect(_with([...own, 'weight_g'], 0), broken);
    expect(_with(['own_exercises', 0, 'kind'], 'reps'), broken);
    // The kind of the app's exercises comes from the app, never from the file.
    expect(_with(['plans', 0, 'exercises', 0, 'exercise'], 'plank'), broken);
  });

  test('which exercise it is has to be clear', () {
    const place = ['plans', 0, 'exercises', 0];
    expect(_with([...place, 'own_exercise'], 0), broken, reason: 'both');
    expect(_with([...place, 'exercise'], null), broken, reason: 'none');
    expect(_with([...place, 'exercise'], 5), broken);
    for (final other in [1, -1, '0', 0.0]) {
      expect(
        _with(['plans', 0, 'exercises', 1, 'own_exercise'], other),
        broken,
      );
    }
    expect(_with(['own_exercises'], null), broken);
  });

  test('names that hide something or are too long', () {
    for (final name in [
      '', ' ', ' Push', 'a\nb', 'a\u0000', '\u202epush', 'x\u200b', //
      'e${'\u0301' * 9}', 'a' * 201, 5, null, <Object?>[],
    ]) {
      for (final path in [
        ['folder'],
        ['plans', 0, 'name'],
        ['own_exercises', 0, 'name'],
      ]) {
        expect(_with(path, name), broken, reason: '$path $name');
      }
    }
    expect(_with(['folder'], 'a' * 200), isNull);
    // Half of a sign from two, which is no text.
    expect(
      _problemOf(
        utf8.encode(jsonEncode(_good()).replaceFirst('My split', r'\ud800')),
      ),
      broken,
    );
  });

  test('muscles and kinds the app does not have', () {
    expect(_with(['own_exercises', 0, 'kind'], 'metres'), broken);
    expect(_with(['own_exercises', 0, 'muscles'], {'tail': 'main'}), broken);
    expect(_with(['own_exercises', 0, 'muscles'], {'abs': 'most'}), broken);
    expect(_with(['own_exercises', 0, 'muscles'], null), broken);
    expect(_with(['own_exercises', 0, 'muscles'], <String, Object?>{}), isNull);
  });

  test('several plans need a folder, and something has to be in it', () {
    expect(_with(['folder'], null, gone: true), broken);
    expect(_with(['plans'], <Object?>[]), ShareProblem.empty);
    expect(_with(['plans', 0, 'exercises'], <Object?>[]), ShareProblem.empty);
    expect(_with(['plans', 0, 'exercises', 0, 'sets'], <Object?>[]), broken);
  });

  test('too much of anything', () {
    final set = {'reps': 8};
    Map<String, Object?> exercise(int sets) => {
      'exercise': 'bench_press',
      'sets': List.filled(sets, set),
      'rest_s': 60,
    };
    Map<String, Object?> plan(int exercises, [int sets = 1]) => {
      'name': 'P',
      'exercises': List.filled(exercises, exercise(sets)),
    };
    const tooBig = ShareProblem.tooBig;
    expect(_with(['plans'], List.filled(100, plan(1))), isNull);
    expect(_with(['plans'], List.filled(101, plan(1))), tooBig);
    expect(_with(['plans'], List.filled(10, plan(100))), isNull);
    expect(_with(['plans'], List.filled(11, plan(100))), tooBig);
    expect(_with(['plans'], [plan(1, 99)]), isNull);
    expect(_with(['plans'], [plan(1, 100)]), broken);
    expect(_with(['plans'], [plan(60, 99)]), tooBig);
    final own = (_good()['own_exercises']! as List<Object?>).single;
    expect(_with(['own_exercises'], List.filled(1001, own)), tooBig);
    expect(_with(['x'], 'x' * ShareLimits.bytes), tooBig);
  });

  test('brackets without end cost nothing', () {
    final watch = Stopwatch()..start();
    for (final text in [
      '[' * ShareLimits.bytes,
      '{"a":' * (ShareLimits.bytes ~/ 5),
      '{"format":"jolokilo-plans","x":${'[' * 900000}',
      '{"format":"jolokilo-plans","x":${'[' * 400000}${']' * 400000}}',
    ]) {
      expect(
        _problemOf(utf8.encode(text)),
        anyOf(broken, ShareProblem.notPlans),
      );
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    // Brackets in a text are no brackets.
    expect(_with(['folder'], '[{"' * 40), isNull);
  });
}
