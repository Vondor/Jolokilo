// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../domain/model/choices.dart';
import '../../../domain/model/records.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_row.dart';
import '../../../widgets/number_kind.dart';
import '../../../widgets/number_stepper.dart';
import '../../../widgets/tap_guard.dart';
import '../../exercises/exercise_texts.dart';

/// The weight and the repetitions of a set, or its seconds: the big steppers of
/// picture 1.8.
class GoalSteppers extends StatelessWidget {
  const GoalSteppers({
    required this.kind,
    required this.goal,
    required this.onChanged,
    this.set,
    super.key,
  });

  final ExerciseKind kind;
  final Effort goal;
  final ValueChanged<Effort> onChanged;

  /// Which set this is, for a screen reader; null if it is for all of them.
  final int? set;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final Effort(weightGrams: grams, :reps, :seconds) = goal;
    String? spoken(String label) => switch (set) {
      final set? => texts.plansLabelOfSet(texts.workoutSet(set), label),
      null => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.gap,
      children: [
        if (kind == ExerciseKind.weightAndReps)
          NumberStepper(
            label: texts.plansWeight,
            spokenLabel: spoken(texts.plansWeight),
            value: grams,
            kind: const NumberKind.decimal(3),
            step: 2500,
            max: 999000,
            unit: texts.plansKilos,
            onChanged: (it) => onChanged(Effort(weightGrams: it, reps: reps)),
            onCleared: () => onChanged(Effort(reps: reps)),
          ),
        if (kind == ExerciseKind.seconds)
          NumberStepper(
            label: texts.plansSeconds,
            spokenLabel: spoken(texts.plansSeconds),
            value: seconds,
            step: 5,
            min: 1,
            max: 9999,
            onChanged: (it) => onChanged(Effort(seconds: it)),
          )
        else
          NumberStepper(
            label: texts.plansReps,
            spokenLabel: spoken(texts.plansReps),
            value: reps,
            min: 1,
            max: 999,
            onChanged: (it) => onChanged(Effort(weightGrams: grams, reps: it)),
          ),
      ],
    );
  }
}

/// "Set 1, 40 kg × 12" and so on. A tap on a set opens its steppers below it.
/// The others stay as they are, so nothing above moves away from the finger.
class SetGoalsList extends StatefulWidget {
  const SetGoalsList({
    required this.kind,
    required this.goals,
    required this.onChanged,
    super.key,
  });

  final ExerciseKind kind;

  /// Of each set in its order.
  final List<Effort> goals;

  /// With the place of the set, from 0.
  final void Function(int index, Effort goal) onChanged;

  @override
  State<SetGoalsList> createState() => _SetGoalsListState();
}

class _SetGoalsListState extends State<SetGoalsList> {
  /// The first one shows how it works.
  final _open = {0};

  void _tap(int index) {
    // A quick second tap would close it again.
    TapGuard.of(context)?.changed(alsoLater: false);
    setState(() {
      if (!_open.remove(index)) _open.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, goal) in widget.goals.indexed) ...[
          MergeSemantics(
            child: Semantics(
              button: true,
              expanded: _open.contains(index),
              child: AppRow(
                title: texts.workoutSet(index + 1),
                value: Text(texts.effort(goal), style: context.text.body),
                trailing: RotatedBox(
                  quarterTurns: _open.contains(index) ? 3 : 1,
                  child: AppIcon(
                    AppIcons.next,
                    size: 20,
                    color: context.colors.muted,
                  ),
                ),
                last: _open.contains(index) || index == widget.goals.length - 1,
                onTap: () => _tap(index),
              ),
            ),
          ),
          if (_open.contains(index))
            Container(
              key: ValueKey(index),
              padding: const EdgeInsets.only(bottom: 14),
              decoration: index == widget.goals.length - 1
                  ? null
                  : BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: context.colors.line),
                      ),
                    ),
              child: GoalSteppers(
                kind: widget.kind,
                goal: goal,
                set: index + 1,
                onChanged: (it) => widget.onChanged(index, it),
              ),
            ),
        ],
      ],
    );
  }
}
