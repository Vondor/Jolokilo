// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../domain/model/moment.dart';
import '../../../domain/model/records.dart';
import '../../../domain/workout/effort_rules.dart';
import '../../../domain/workout/workout_view.dart';
import '../../../l10n/formats.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../exercises/exercise_texts.dart';

/// Words that several pages of a workout need.
extension WorkoutTexts on AppLocalizations {
  /// "Set 2", or "Warm-up".
  String setName(SetView set) => switch (set.number) {
    final number? => workoutSet(number),
    null => workoutWarmup,
  };

  /// "80 kg × 8", "12 reps" or "45 s", as short as possible for a table.
  String effortShort(Effort done) => switch (done) {
    Effort(:final seconds?) => workoutSecondsShort(seconds),
    Effort(weightGrams: null, :final reps?) => workoutRepsShort(reps),
    _ => effort(done),
  };

  /// For a sentence or button that may go on in the next line: "80 kg × 8"
  /// stays together there.
  String effortUnbroken(Effort done) => done.weightGrams == null
      ? effort(done)
      : effort(done).replaceAll(' ', '\u00a0');

  /// "40 kg × 10, 55 kg × 8 and 70 kg × 5"
  String efforts(Iterable<Effort> several) {
    final all = [for (final one in several) effortUnbroken(one)];
    return all.length < 2
        ? all.join()
        : workoutAnd(all.take(all.length - 1).join(', '), all.last);
  }

  /// What the repetitions of a set count as, and where the next kind starts.
  /// Neither side sounds wrong. Null for seconds and for no repetitions.
  (String, String)? hintAbout(int? reps) => switch (SetWord.of(reps)) {
    null => null,
    SetWord.maxStrength => (
      workoutBuildingFrom(SetWord.muscleBuilding.fromReps),
      workoutCountsStrength(reps!),
    ),
    SetWord.muscleBuilding => (
      workoutEnduranceFrom(SetWord.endurance.fromReps),
      workoutCountsBuilding(reps!),
    ),
    SetWord.endurance => (
      workoutBuildingUpTo(SetWord.endurance.fromReps - 1),
      workoutCountsEndurance(reps!),
    ),
  };
}

/// "24 Dec", with the year if it was another one.
String dayOf(BuildContext context, Moment moment, {required Moment now}) =>
    dateOf(context, moment.day, now: now);

/// The same for a day written as `2026-12-24`.
String dateOf(BuildContext context, String day, {required Moment now}) {
  final date = DateTime.parse(day);
  final formats = Formats.of(context);
  return date.year == DateTime.parse(now.day).year
      ? formats.day(date)
      : formats.dayAndYear(date);
}

/// Whether things that stand side by side need a line each.
bool hasLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 16 * 1.4;
