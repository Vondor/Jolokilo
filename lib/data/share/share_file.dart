// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import '../../domain/model/choices.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/set_goals.dart';
import '../../domain/plans/starter_plans.dart';
import '../../domain/share/shared_plans.dart';

/// The version of the format, described in `docs/SHARE_FORMAT.md`. An app reads
/// every version up to its own and refuses a newer one.
const shareFormatVersion = 1;

const _format = 'jolokilo-plans';

/// Why a file is not taken. Each has its own sentence for the user.
enum ShareProblem {
  /// Something else, or nothing at all.
  notPlans,

  /// A backup of this app.
  isBackup,

  /// The file of "Save as a file", which holds everything.
  isExport,

  /// It began as a file with plans but is cut off, damaged or made up.
  broken,
  tooBig,

  /// Made by a newer app: the format is newer, or an exercise is not known.
  newer,

  /// No exercise in it.
  empty,
}

final class ShareException implements Exception {
  const ShareException(this.problem, [this.detail]);

  final ShareProblem problem;

  /// For developers. Never a text from the file.
  final String? detail;

  @override
  String toString() => 'ShareException: ${problem.name}, $detail';
}

/// The file for [plans]. Numbers no page would take become the nearest one
/// that is fine, so that whoever gets the file can always read it.
///
/// Throws [ShareProblem.empty] or [ShareProblem.tooBig].
Uint8List writeShared(SharedPlans plans) {
  if (!plans.hasExercises) throw const ShareException(ShareProblem.empty);
  final exercises = [for (final it in plans.plans) ...it.exercises];
  if (plans.plans.length > ShareLimits.plans ||
      exercises.length > ShareLimits.exercises ||
      exercises.fold(0, (sum, it) => sum + _setsOf(it).length) >
          ShareLimits.sets) {
    throw const ShareException(ShareProblem.tooBig);
  }
  final own = plans.ownExercises;
  final places = {for (final (place, it) in own.indexed) it: place};
  final bytes = utf8.encode(
    jsonEncode({
      // First, so that also a file that was cut off can be told from others.
      'format': _format,
      'format_version': shareFormatVersion,
      if (plans.folder case final folder?) 'folder': _nameFor(folder),
      'plans': [
        for (final plan in plans.plans)
          {
            'name': _nameFor(plan.name),
            'exercises': [
              for (final it in plan.exercises)
                {
                  ...switch (it.exercise) {
                    ListedShared(:final key) => {'exercise': key},
                    final OwnShared it => {'own_exercise': places[it]},
                  },
                  'sets': [for (final goal in _setsOf(it)) _written(goal)],
                  'rest_s': it.restSeconds.clamp(0, ShareLimits.restSeconds),
                },
            ],
          },
      ],
      if (own.isNotEmpty)
        'own_exercises': [
          for (final it in own)
            {
              'name': _nameFor(it.name),
              'kind': it.kind.stored,
              'muscles': {
                for (final MapEntry(:key, :value) in it.muscles.entries)
                  key.stored: value.stored,
              },
            },
        ],
    }),
  );
  if (bytes.length > ShareLimits.bytes) {
    throw const ShareException(ShareProblem.tooBig);
  }
  return bytes;
}

Iterable<Effort> _setsOf(SharedExercise it) =>
    it.goals.each.take(ShareLimits.setsOfExercise);

String _nameFor(String name) {
  final clean = shareableName(name);
  return clean.isEmpty ? '–' : clean;
}

Map<String, int> _written(Effort goal) => {
  if (goal.weightGrams case final grams?)
    'weight_g': grams.clamp(0, ShareLimits.grams),
  if (goal.seconds case final seconds?)
    'duration_s': seconds.clamp(1, ShareLimits.amount)
  else
    'reps': (goal.reps ?? firstNumbers(ExerciseKind.reps).target.reps!).clamp(
      1,
      ShareLimits.amount,
    ),
};

/// Reads a file somebody sent. All of it is foreign text: it is either right
/// from the first to the last sign, or refused with a [ShareException], and
/// nothing else is ever thrown.
///
/// [kinds] has the exercises of the app by their key. Names on the page and in
/// the database come only from here, so none can be longer or stranger than
/// [shareableName] allows.
SharedPlans readShared(
  Uint8List bytes, {
  required Map<String, ExerciseKind> kinds,
}) {
  final head = latin1.decode(Uint8List.sublistView(bytes, 0, _least(bytes)));
  if (head.startsWith('JOLOKILO-BACKUP ')) {
    throw const ShareException(ShareProblem.isBackup);
  }
  if (head.contains('"jolokilo-export"')) {
    throw const ShareException(ShareProblem.isExport);
  }
  // Our files say what they are at once. A film is not "too much" of a plan.
  final looksRight = head.contains('"$_format"');
  if (bytes.length > ShareLimits.bytes) {
    throw ShareException(
      looksRight ? ShareProblem.tooBig : ShareProblem.notPlans,
    );
  }
  final Object? json;
  final String text;
  try {
    text = utf8.decode(bytes);
    if (_isDeeperThan(ShareLimits.depth, text)) {
      throw const FormatException('Too deep');
    }
    json = jsonDecode(text);
  } on FormatException {
    throw ShareException(
      looksRight ? ShareProblem.broken : ShareProblem.notPlans,
      'No JSON',
    );
  }
  if (json is! Map<String, Object?> || json['format'] != _format) {
    throw const ShareException(ShareProblem.notPlans);
  }
  final version = json['format_version'];
  if (version is! int || version < 1) throw _broken('version');
  if (version > shareFormatVersion) {
    throw const ShareException(ShareProblem.newer, 'version');
  }
  if (_hasFieldTwice(text)) throw _broken('a field twice');
  return _Reading(kinds).plansOf(json);
}

int _least(Uint8List bytes) => bytes.length < 200 ? bytes.length : 200;

ShareException _broken(String what) =>
    ShareException(ShareProblem.broken, what);

/// Looked at before the text is taken apart.
bool _isDeeperThan(int most, String text) {
  var depth = 0;
  var inText = false;
  for (var i = 0; i < text.length; i++) {
    switch (text.codeUnitAt(i)) {
      case 0x5C when inText: // A backslash: the next sign is no quote.
        i++;
      case 0x22:
        inText = !inText;
      case 0x5B || 0x7B when !inText:
        if (++depth > most) return true;
      case 0x5D || 0x7D when !inText:
        depth--;
    }
  }
  return false;
}

/// Whether an object names a field twice. Dart would take the last one, other
/// programs the first, so such a file does not say clearly what is in it.
/// [json] is known to be valid; so a text before a colon is the name of a field.
bool _hasFieldTwice(String json) {
  final open = <Set<String>>[];
  for (var i = 0; i < json.length; i++) {
    switch (json.codeUnitAt(i)) {
      case 0x7B:
        open.add({});
      case 0x7D:
        open.removeLast();
      case 0x22:
        final start = i++;
        var isPlain = true;
        for (; json.codeUnitAt(i) != 0x22; i++) {
          if (json.codeUnitAt(i) == 0x5C) {
            isPlain = false;
            i++;
          }
        }
        var next = i + 1;
        while (next < json.length && json.codeUnitAt(next) <= 0x20) {
          next++;
        }
        if (next == json.length || json.codeUnitAt(next) != 0x3A) continue;
        final name = isPlain
            ? json.substring(start + 1, i)
            : jsonDecode(json.substring(start, i + 1)) as String;
        if (!open.last.add(name)) return true;
    }
  }
  return false;
}

/// Fields it does not know are left alone: a later app may add some without a
/// new version if nothing is lost without them.
final class _Reading {
  _Reading(this.kinds);

  final Map<String, ExerciseKind> kinds;
  var _exercises = 0;
  var _sets = 0;

  SharedPlans plansOf(Map<String, Object?> json) {
    final own = [
      for (final it in _list(json['own_exercises'] ?? const [], 'own'))
        _own(_map(it, 'own')),
    ];
    if (own.length > ShareLimits.exercises) throw _tooBig;
    final plans = _list(json['plans'], 'plans');
    if (plans.length > ShareLimits.plans) throw _tooBig;
    if (!json.containsKey('folder') && plans.length > 1) {
      throw _broken('several plans without a folder');
    }
    final read = SharedPlans(
      folder: json.containsKey('folder') ? _name(json['folder']) : null,
      plans: [for (final it in plans) _plan(_map(it, 'plan'), own)],
    );
    if (!read.hasExercises) throw const ShareException(ShareProblem.empty);
    return read;
  }

  static const _tooBig = ShareException(ShareProblem.tooBig);

  SharedPlan _plan(Map<String, Object?> json, List<OwnShared> own) {
    final exercises = _list(json['exercises'], 'exercises');
    if ((_exercises += exercises.length) > ShareLimits.exercises) {
      throw _tooBig;
    }
    return SharedPlan(_name(json['name']), [
      for (final it in exercises) _exercise(_map(it, 'exercise'), own),
    ]);
  }

  SharedExercise _exercise(Map<String, Object?> json, List<OwnShared> own) {
    final (exercise, kind) = switch ((json['exercise'], json['own_exercise'])) {
      (final String key, null) => (
        ListedShared(key),
        kinds[key] ??
            (throw const ShareException(ShareProblem.newer, 'exercise')),
      ),
      (null, final int place) when place >= 0 && place < own.length => (
        own[place],
        own[place].kind,
      ),
      _ => throw _broken('which exercise'),
    };
    final sets = _list(json['sets'], 'sets');
    if (sets.isEmpty || sets.length > ShareLimits.setsOfExercise) {
      throw _broken('number of sets');
    }
    if ((_sets += sets.length) > ShareLimits.sets) throw _tooBig;
    return SharedExercise(
      exercise,
      goals: SetGoals.each([
        for (final it in sets) _goal(_map(it, 'set'), kind),
      ]),
      restSeconds: _number(json['rest_s'], 0, ShareLimits.restSeconds),
    );
  }

  static Effort _goal(Map<String, Object?> json, ExerciseKind kind) {
    final weight = json['weight_g'];
    final isTimed = kind == ExerciseKind.seconds;
    if (json[isTimed ? 'reps' : 'duration_s'] != null ||
        weight != null && kind != ExerciseKind.weightAndReps) {
      throw _broken('numbers of another kind');
    }
    int amount(String field) => _number(json[field], 1, ShareLimits.amount);
    return Effort(
      weightGrams: weight == null
          ? null
          : _number(weight, 0, ShareLimits.grams),
      reps: isTimed ? null : amount('reps'),
      seconds: isTimed ? amount('duration_s') : null,
    );
  }

  static OwnShared _own(Map<String, Object?> json) => OwnShared(
    name: _name(json['name']),
    kind: _choice(ExerciseKind.values, json['kind']),
    muscles: {
      for (final MapEntry(:key, :value) in _map(
        json['muscles'],
        'muscles',
      ).entries)
        _choice(TrainedMuscle.values, key): _choice(MuscleRole.values, value),
    },
  );

  static String _name(Object? json) {
    // The length first: a very long one is not worth a closer look.
    if (json is! String ||
        json.isEmpty ||
        json.length > 2 * ShareLimits.nameLetters ||
        shareableName(json) != json) {
      throw _broken('name');
    }
    return json;
  }

  static T _choice<T extends Stored>(List<T> values, Object? json) => values
      .firstWhere((it) => it.stored == json, orElse: () => throw _broken('$T'));

  /// Never a number with a point: `8.0` is none of ours.
  static int _number(Object? json, int least, int most) {
    if (json is! int || json < least || json > most) throw _broken('number');
    return json;
  }

  static List<Object?> _list(Object? json, String what) =>
      json is List<Object?> ? json : throw _broken(what);

  static Map<String, Object?> _map(Object? json, String what) =>
      json is Map<String, Object?> ? json : throw _broken(what);
}
