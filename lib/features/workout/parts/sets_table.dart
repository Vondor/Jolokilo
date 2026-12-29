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
import 'workout_texts.dart';

/// Today's sets beside those of last time (2.1). A saved set can be tapped.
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
    Effort? before(int number) =>
        lastTime?.sets.elementAtOrNull(number - 1)?.done;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: hasLargeText(context)
              ? lastTime == null
                    ? null
                    : Text(
                        texts.workoutLastTime(
                          dayOf(context, lastTime.workout.started, now: now),
                        ),
                        style: style,
                      )
              : Row(
                  spacing: 8,
                  children: [
                    const SizedBox(width: _Line.nameWidth),
                    Expanded(child: Text(texts.workoutToday, style: style)),
                    if (lastTime != null)
                      Text(
                        texts.workoutLastTime(
                          dayOf(context, lastTime.workout.started, now: now),
                        ),
                        style: style,
                      ),
                  ],
                ),
        ),
        for (final set in exercise.sets)
          _Line(
            name: texts.setName(set),
            done: set.set,
            before: set.number == null ? null : before(set.number!),
            onTap: () => onTap(set),
          ),
        for (var number = next; number <= rows; number++)
          _Line(
            name: texts.workoutSet(number),
            before: before(number),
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
    this.done,
    this.isNow = false,
    this.onTap,
  });

  static const nameWidth = 58.0;

  final String name;
  final LoggedSet? done;
  final Effort? before;
  final bool isNow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final large = hasLargeText(context);
    final style = context.text.rowTitle;
    final done = this.done;
    final before = this.before;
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
            done == null ? texts.workoutNow : texts.effortShort(done.done),
            style: style.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      if (done != null)
        AppIcon(AppIcons.check, size: 22, color: context.colors.accent),
    ];
    final note = done?.note;
    final beforeText = before == null
        ? null
        : Text(texts.effortShort(before), style: context.text.bodyMuted);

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
                    if (large) ...[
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
                          Expanded(child: Row(spacing: 8, children: today)),
                          ?beforeText,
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
