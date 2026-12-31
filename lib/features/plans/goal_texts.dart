// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/records.dart';
import '../../domain/plans/set_goals.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../exercises/exercise_texts.dart';

/// Words for what the sets of an exercise ask for.
extension GoalTexts on AppLocalizations {
  /// "4 sets, 80 kg × 8". If the sets differ: "3 sets: 40/50/60 kg × 12/10/8",
  /// with a single number for what is the same in all of them.
  String goals(SetGoals goals) {
    final sets = commonSets(goals.sets);
    if (!goals.differ) return plansContent(sets, effort(goals.target));
    final each = goals.each;
    String numbers(String? Function(Effort it) of) {
      final all = [for (final it in each) of(it) ?? '–'];
      // A line may end after a stroke, or many sets would not fit.
      return all.toSet().length == 1 ? all.first : all.join('/\u200b');
    }

    final reps = numbers((it) => it.reps?.toString());
    final formats = Formats(localeName);
    return plansNumbersOfSets(
      sets,
      each.any((it) => it.seconds != null)
          ? plansEachSeconds(numbers((it) => it.seconds?.toString()))
          : each.any((it) => it.weightGrams != null)
          ? plansEachWeight(
              numbers(
                (it) => switch (it.weightGrams) {
                  final grams? => formats.decimal(grams, decimals: 3),
                  null => null,
                },
              ),
              reps,
            )
          : plansEachReps(reps),
    );
  }

  /// The same for a screen reader, set by set if they differ. Null if it can
  /// read what is on the screen.
  String? goalsSpoken(SetGoals goals) => goals.differ
      ? plansNumbersOfSets(
          commonSets(goals.sets),
          [
            for (final (index, it) in goals.each.indexed)
              plansLabelOfSet(workoutSet(index + 1), effort(it)),
          ].join('; '),
        )
      : null;
}
