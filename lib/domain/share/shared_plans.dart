// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';
import '../model/records.dart';
import '../plans/set_goals.dart';

/// What a file with shared plans holds, and nothing else: whatever is not in
/// here can't get into a file (`docs/SHARE_FORMAT.md`).
final class SharedPlans {
  const SharedPlans({this.folder, required this.plans});

  /// Null if a single plan was shared.
  final String? folder;
  final List<SharedPlan> plans;

  /// The user's own exercises in it, each once.
  List<OwnShared> get ownExercises => [
    ...{
      for (final plan in plans)
        for (final it in plan.exercises)
          if (it.exercise case final OwnShared own) own,
    },
  ];

  bool get hasExercises => plans.any((it) => it.exercises.isNotEmpty);

  bool get hasWeights => plans.any(
    (plan) => plan.exercises.any(
      (it) => it.goals.each.any((goal) => goal.weightGrams != null),
    ),
  );

  SharedPlans withoutWeights() => SharedPlans(
    folder: folder,
    plans: [
      for (final plan in plans)
        SharedPlan(plan.name, [
          for (final it in plan.exercises)
            SharedExercise(
              it.exercise,
              restSeconds: it.restSeconds,
              goals: SetGoals.each([
                for (final goal in it.goals.each)
                  Effort(reps: goal.reps, seconds: goal.seconds),
              ]),
            ),
        ]),
    ],
  );
}

final class SharedPlan {
  const SharedPlan(this.name, this.exercises);

  final String name;

  /// In their order.
  final List<SharedExercise> exercises;
}

final class SharedExercise {
  const SharedExercise(
    this.exercise, {
    required this.goals,
    required this.restSeconds,
  });

  final ExerciseShared exercise;
  final SetGoals goals;
  final int restSeconds;
}

/// Which exercise it is.
sealed class ExerciseShared {
  const ExerciseShared();
}

/// One of the app's list, by its permanent key.
final class ListedShared extends ExerciseShared {
  const ListedShared(this.key);

  final String key;
}

/// One that somebody made. Two are the same if all of it is the same.
final class OwnShared extends ExerciseShared {
  const OwnShared({
    required this.name,
    required this.kind,
    required this.muscles,
  });

  final String name;
  final ExerciseKind kind;
  final Map<TrainedMuscle, MuscleRole> muscles;

  String get _all => [
    kind.stored,
    for (final muscle in TrainedMuscle.values) muscles[muscle]?.stored,
    name,
  ].join(' ');

  @override
  bool operator ==(Object other) => other is OwnShared && other._all == _all;

  @override
  int get hashCode => _all.hashCode;
}

/// How much a file can hold. More than anybody trains, and little enough that
/// a file made to do harm is refused before it costs time. Our own choice.
abstract final class ShareLimits {
  static const bytes = 1024 * 1024;

  /// Brackets inside brackets. The format itself has seven.
  static const depth = 16;
  static const plans = 100;

  /// In all plans together, as the sets.
  static const exercises = 1000;
  static const sets = 5000;

  static const nameLetters = 200;

  // As much as the pages let a user enter.
  static const setsOfExercise = 99;
  static const grams = 999000;
  static const amount = 9999;
  static const restSeconds = 3600;
}

/// The joiners inside a word or an emoji, which some languages need.
const _joiner = r'\u200C\u200D';

/// What is taken out of a name and what stands there instead, one after the
/// other. Nothing here is put in, only taken away or made to a space.
final _cleaning = [
  // Turn the writing direction, hide text or carry nothing. The flags of
  // England, Scotland and Wales are written with such signs and stay.
  (
    RegExp(
      r'(\u{1F3F4}\u{E0067}\u{E0062}(?:\u{E0065}\u{E006E}\u{E0067}'
      r'|\u{E0073}\u{E0063}\u{E0074}|\u{E0077}\u{E006C}\u{E0073})\u{E007F})|'
      '(?![$_joiner])\\p{Cf}|\\p{Cs}|\\p{Co}'
      // Accents and letters that nobody sees, and signs Unicode keeps free for
      // more of them.
      r'|[\u034F\u17B4\u17B5\u2065\uFFF0-\uFFF8\uFFFC]'
      r'|[\u{E0000}-\u{E00FF}\u{E01F0}-\u{E0FFF}]',
      unicode: true,
    ),
    r'$1',
  ),
  (
    RegExp(
      r'(?:[\p{Cc}\p{Z}\u2800\u3164\uFFA0\u{1D159}]'
      // They stand for a missing part of a Korean syllable, and only there.
      r'|\u115F(?![\u1160-\u11A7])|(?<![\u1100-\u115E\uA960-\uA97C])\u1160)+',
      unicode: true,
    ),
    ' ',
  ),
  (RegExp('([$_joiner])[$_joiner]+', unicode: true), r'$1'),
  // They need a letter before them.
  (RegExp('(^| )[\\p{M}$_joiner]+', unicode: true), r'$1'),
  // A pile of accents, also with joiners in between.
  (RegExp('((?:[$_joiner]?\\p{M}){4})[\\p{M}$_joiner]+', unicode: true), r'$1'),
];

/// [name] as it can stand in a file: one line, nothing hidden in it, no pile
/// of accents that covers the lines above, not too long. The same if it is
/// already so. Empty if there is nothing to see.
String shareableName(String name) {
  // Taking one sign away can bring two others together, so until nothing is
  // left to do.
  for (var clean = name; ; name = clean) {
    for (final (what, instead) in _cleaning) {
      clean = clean.replaceAllMapped(
        what,
        (it) => instead == r'$1' ? it[1] ?? '' : instead,
      );
    }
    clean = String.fromCharCodes(
      clean.trim().runes.take(ShareLimits.nameLetters),
    ).trim();
    if (clean == name) return clean;
  }
}

/// The name of the file for [plans]: that of the folder or plan, without signs
/// that some phone or computer does not take in a file name. Only for people:
/// the app never looks at it.
String shareFileName(SharedPlans plans) {
  final name = shareableName(
    (plans.folder ?? plans.plans.single.name).replaceAll(_notInFiles, ' '),
  );
  final short = String.fromCharCodes(name.runes.take(60)).trim();
  return '${short.isEmpty ? 'Jolokilo' : short}$shareFileEnding';
}

const shareFileEnding = '.jolokiloplan';

/// A dot too: Android before 12 counts them to see what the file is.
final _notInFiles = RegExp(r'[\\/:*?"<>|.%#]');
