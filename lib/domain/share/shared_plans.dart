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

final _hidden = RegExp(
  // Turn the writing direction, hide text or carry nothing. The two joiners
  // stay, because emoji and some languages need them.
  r'(?![\u200C\u200D])\p{Cf}|\p{Cs}|\p{Co}',
  unicode: true,
);
final _gaps = RegExp(r'[\p{Cc}\p{Z}]+', unicode: true);
final _manyMarks = RegExp(r'(\p{M}{4})\p{M}+', unicode: true);

/// Letters by their class, but nobody sees them.
final _seen = RegExp(
  r'(?![\u115F\u1160\u2800\u3164\uFFA0])[^\p{C}\p{Z}\p{M}]',
  unicode: true,
);

/// [name] as it can stand in a file: one line, nothing hidden in it, no pile
/// of accents that covers the lines above, not too long. The same if it is
/// already so. Empty if there is nothing to see.
String shareableName(String name) {
  final clean = name
      .replaceAll(_hidden, '')
      .replaceAllMapped(_manyMarks, (it) => it[1]!)
      .replaceAll(_gaps, ' ')
      .trim();
  if (!_seen.hasMatch(clean)) return '';
  return String.fromCharCodes(clean.runes.take(ShareLimits.nameLetters)).trim();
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
