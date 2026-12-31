// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../domain/model/moment.dart';
import '../../../domain/model/records.dart';
import '../../../domain/workout/workout_view.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/fit_text.dart';
import '../../exercises/exercise_texts.dart';
import 'workout_texts.dart';

/// Today's sets beside those of last time (2.1). A saved set can be tapped.
///
/// If the plan asks for something else from set to set (D-059), every planned
/// set also shows its goal, in the place of today's numbers and later below
/// them. If not, one line of the page says it for all.
class SetsTable extends StatelessWidget {
  const SetsTable(
    this.exercise, {
    required this.showsNext,
    required this.now,
    required this.onTap,
    super.key,
  });

  final ExerciseView exercise;

  /// Whether another set comes, which is then marked with "now".
  final bool showsNext;
  final Moment now;
  final ValueChanged<SetView> onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final style = context.text.small;
    final lastTime = exercise.lastTime;
    final next = exercise.next.number;
    final rows = max(exercise.setsPlanned ?? 0, showsNext ? next : 0);
    final whenBefore = lastTime != null
        ? texts.workoutLastTime(
            dayOf(context, lastTime.workout.started, now: now),
          )
        : !exercise.goalsDiffer || exercise.sets.isNotEmpty
        ? null
        : exercise.isFirstInPlan
        ? texts.workoutFirstTimeInPlan
        : texts.workoutFirstTime;

    // A phone this narrow, or a text this large on it, leaves no room for goal
    // and last time side by side.
    final isNarrow =
        exercise.goalsDiffer &&
        MediaQuery.sizeOf(context).width <
            MediaQuery.textScalerOf(context).scale(350);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: hasLargeText(context) || isNarrow
              ? whenBefore == null
                    ? null
                    : Text(whenBefore, style: style)
              : Row(
                  spacing: 8,
                  children: [
                    const SizedBox(width: _Line.nameWidth),
                    Text(texts.workoutToday, style: style),
                    // The longer one takes a second line if there is no room.
                    if (whenBefore != null)
                      Expanded(
                        child: Text(
                          whenBefore,
                          style: style,
                          textAlign: TextAlign.end,
                        ),
                      ),
                  ],
                ),
        ),
        for (final set in exercise.sets)
          _Line(
            name: texts.setName(set),
            done: set.set,
            before: set.number == null
                ? null
                : exercise.lastTimeAt(set.number!),
            goal: exercise.ownGoalOf(set.number),
            isNarrow: isNarrow,
            onTap: () => onTap(set),
          ),
        for (var number = next; number <= rows; number++)
          _Line(
            name: texts.workoutSet(number),
            before: exercise.lastTimeAt(number),
            goal: exercise.ownGoalOf(number),
            isNarrow: isNarrow,
            isNow: showsNext && number == next,
          ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.name,
    required this.before,
    required this.goal,
    required this.isNarrow,
    this.done,
    this.isNow = false,
    this.onTap,
  });

  static const nameWidth = 58.0;

  final String name;
  final LoggedSet? done;
  final Effort? before;

  /// Null if the page says it once for all sets.
  final Effort? goal;

  /// Whether last time stands below the goal instead of beside it.
  final bool isNarrow;
  final bool isNow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final large = hasLargeText(context);
    final style = context.text.rowTitle;
    final done = this.done;
    final before = this.before;
    final goal = this.goal;
    final nameText = Text(
      name,
      style: style.copyWith(
        fontWeight: isNow ? FontWeight.w700 : FontWeight.w500,
        color: done != null || isNow ? null : context.colors.muted,
      ),
    );
    final today = [
      if (done != null || isNow)
        Flexible(
          child: FitText(
            done == null
                ? texts.workoutNow
                : goal == null
                ? texts.effortShort(done.done)
                : texts.effortShort(done.done).replaceAll(' ', '\u00a0'),
            style: style.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      if (done != null)
        AppIcon(AppIcons.check, size: 22, color: context.colors.accent),
    ];
    final note = done?.note;
    final beforeText = before == null
        ? null
        : goal == null && !isNarrow
        ? Text(texts.effortShort(before), style: context.text.bodyMuted)
        // Three numbers in a row of the table: each says what it is, also to
        // somebody who listens.
        : large || isNarrow
        ? FitText(
            texts.workoutLastTimeSet(texts.effortUnbroken(before)),
            style: context.text.sub,
          )
        : Text(
            texts.effortShort(before),
            semanticsLabel: texts.workoutLastTimeSet(texts.effort(before)),
            style: context.text.bodyMuted,
          );
    final goalText = goal == null
        ? null
        : FitText(
            texts.workoutGoal(texts.effortUnbroken(goal)),
            style: context.text.sub,
          );

    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: Material(
          type: isNow ? MaterialType.canvas : MaterialType.transparency,
          color: context.colors.soft,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSizes.touch),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (large && goalText != null) ...[
                      nameText,
                      if (today.isNotEmpty) Row(spacing: 8, children: today),
                      goalText,
                      ?beforeText,
                    ] else if (large) ...[
                      Wrap(
                        spacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        children: [nameText, ?beforeText],
                      ),
                      if (today.isNotEmpty) Row(spacing: 8, children: today),
                    ] else
                      Row(
                        spacing: 8,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: nameWidth,
                            ),
                            child: nameText,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (today.isNotEmpty)
                                  Row(spacing: 8, children: today),
                                ?goalText,
                                if (isNarrow) ?beforeText,
                              ],
                            ),
                          ),
                          if (!isNarrow) ?beforeText,
                        ],
                      ),
                    if (note != null) FitText(note, style: context.text.sub),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
