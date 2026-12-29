// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';

import '../../domain/model/choices.dart';

/// The app's own exercises with their names, as shipped with this version. The
/// database holds the same ones without names; the user's own are only there.
/// Where the list comes from: `docs/EXERCISES.md`.
final class ExerciseList {
  ExerciseList(List<ListedExercise> exercises)
    : byKey = {for (final exercise in exercises) exercise.key: exercise} {
    if (byKey.length != exercises.length) {
      throw const FormatException('A key comes twice');
    }
  }

  /// Reads the text of [asset].
  factory ExerciseList.parse(String text) {
    final json = jsonDecode(text) as Map<String, Object?>;
    return ExerciseList([
      for (final exercise in json['exercises']! as List<Object?>)
        ListedExercise._fromJson(exercise! as Map<String, Object?>),
    ]);
  }

  static const asset = 'assets/exercises/exercises.json';

  /// In the order of the list: the basic movements, then the rest by name.
  final Map<String, ListedExercise> byKey;

  Iterable<ListedExercise> get exercises => byKey.values;
}

final class ListedExercise {
  const ListedExercise({
    required this.key,
    required this.names,
    required this.kind,
    required this.equipment,
    required this.checkState,
    required this.muscles,
    this.isBasic = false,
    this.variationOf,
  });

  factory ListedExercise._fromJson(Map<String, Object?> json) => ListedExercise(
    key: json['key']! as String,
    names: (json['names']! as Map<String, Object?>).cast(),
    kind: choiceStoredAs(ExerciseKind.values, json['kind']! as String),
    equipment: json['equipment']! as String,
    checkState: choiceStoredAs(CheckState.values, json['check']! as String),
    muscles: {
      for (final MapEntry(:key, :value)
          in (json['muscles']! as Map<String, Object?>).entries)
        choiceStoredAs(TrainedMuscle.values, key): choiceStoredAs(
          MuscleRole.values,
          value! as String,
        ),
    },
    isBasic: json['basic'] as bool? ?? false,
    variationOf: json['variation_of'] as String?,
  );

  /// Permanent, and the id in the database.
  final String key;

  /// By language code. English is always there.
  final Map<String, String> names;
  final ExerciseKind kind;

  /// One of the words in `docs/EXERCISES.md`, for example `barbell`.
  final String equipment;
  final CheckState checkState;

  /// The main ones first.
  final Map<TrainedMuscle, MuscleRole> muscles;

  /// One of the 30 basic movements.
  final bool isBasic;

  /// Key of the basic movement this is a kind of, where that is certain.
  final String? variationOf;

  /// The name in [language], or the English one if there is none; then
  /// [isNamedIn] is false and the screen can say so.
  String nameIn(String language) => names[language] ?? names['en']!;

  bool isNamedIn(String language) => names.containsKey(language);
}
