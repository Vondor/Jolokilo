// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/exercises/exercise_warning.dart';
import '../../domain/exercises/muscle_choice.dart';
import '../../domain/model/choices.dart';
import '../../domain/model/records.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/muscle.dart';
import '../../pictures/picture_texts.dart';

/// Words about exercises that more than one page needs.
extension ExerciseTexts on AppLocalizations {
  String trainedMuscle(TrainedMuscle trained) => switch (trained) {
    TrainedMuscle.neck => exercisesNeck,
    TrainedMuscle.outerHips => exercisesOuterHips,
    _ => muscle(Muscle.values.byName(trained.name)),
  };

  /// "Chest, front shoulders, triceps"; [inSentence] for "chest, ...".
  String muscleList(
    Iterable<TrainedMuscle> muscles, {
    bool inSentence = false,
  }) => [
    for (final (index, muscle) in muscles.indexed)
      index == 0 && !inSentence
          ? trainedMuscle(muscle)
          : _insideSentence(trainedMuscle(muscle)),
  ].join(', ');

  /// "Front thighs, inner thighs and glutes"
  String musclesAnd(
    Iterable<TrainedMuscle> muscles, {
    bool inSentence = false,
  }) {
    if (muscles.length < 2) return muscleList(muscles, inSentence: inSentence);
    final last = _insideSentence(trainedMuscle(muscles.last));
    return exercisesMusclesAnd(
      muscleList(muscles.take(muscles.length - 1), inSentence: inSentence),
      last,
    );
  }

  /// In English and Polish small, in German only an adjective before its noun:
  /// "Brust, oberer Rücken, Schulter vorn".
  String _insideSentence(String name) {
    if (localeName == 'de') {
      final words = name.split(' ');
      final startsWithAdjective =
          words.length > 1 && words[1][0] != words[1][0].toLowerCase();
      if (!startsWithAdjective) return name;
    }
    return name[0].toLowerCase() + name.substring(1);
  }

  /// The tag beside the name. Few exercises are checked yet, so those say it
  /// and not all the others; one line above the list explains it.
  String? exerciseTag(CheckState? checkState) => switch (checkState) {
    null => exercisesOwn,
    CheckState.checked => exercisesChecked,
    CheckState.notChecked || CheckState.guess => null,
  };

  String bodyPart(BodyPartGroup group) => switch (group) {
    BodyPartGroup.chest => pictureMuscleChest,
    BodyPartGroup.back => exercisesPartBack,
    BodyPartGroup.legs => exercisesPartLegs,
    BodyPartGroup.arms => exercisesPartArms,
    BodyPartGroup.shoulders => exercisesPartShoulders,
    BodyPartGroup.belly => exercisesPartBelly,
  };

  String exerciseWarning(ExerciseWarning warning) => switch (warning) {
    ExerciseWarning.barToThroat => exercisesBarToThroat,
  };

  String exerciseKind(ExerciseKind kind) => switch (kind) {
    ExerciseKind.weightAndReps => exercisesKindWeight,
    ExerciseKind.reps => exercisesKindReps,
    ExerciseKind.seconds => exercisesKindSeconds,
  };

  /// "100 kg × 8", "12 reps" or "45 seconds"
  String effort(Effort effort) => switch (effort) {
    Effort(:final seconds?) => exercisesSecondsDone(seconds),
    Effort(:final weightGrams?, :final reps?) => exercisesWeightAndReps(
      Formats(localeName).decimal(weightGrams, decimals: 3),
      reps,
    ),
    _ => exercisesRepsDone(effort.reps ?? 0),
  };
}
