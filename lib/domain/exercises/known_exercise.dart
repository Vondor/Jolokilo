// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';

/// An exercise with everything a screen or a new workout needs to know about
/// it, one of the app's or one of the user's own.
final class KnownExercise {
  const KnownExercise({
    required this.id,
    required this.names,
    required this.kind,
    required this.muscles,
    required CheckState this.checkState,
    this.equipment,
    this.isBasic = false,
    this.variationOf,
  });

  KnownExercise.own({
    required this.id,
    required String name,
    required this.kind,
    required this.muscles,
  }) : names = {'': name},
       checkState = null,
       equipment = null,
       isBasic = false,
       variationOf = null;

  final String id;

  /// By language code. One of the app has an English name; one of the user's
  /// own has a single name for all languages.
  final Map<String, String> names;
  final ExerciseKind kind;

  /// The main ones first, then the helping ones.
  final Map<TrainedMuscle, MuscleRole> muscles;
  final String? equipment;

  /// Null for the user's own exercises.
  final CheckState? checkState;

  /// One of the 30 basic movements.
  final bool isBasic;

  /// Id of the basic movement this is a kind of.
  final String? variationOf;

  bool get isOwn => checkState == null;

  /// The name in [language], or the only one there is.
  String nameIn(String language) =>
      names[language] ?? names['en'] ?? names.values.first;

  Iterable<TrainedMuscle> musclesWith(MuscleRole role) =>
      muscles.keys.where((muscle) => muscles[muscle] == role);
}
