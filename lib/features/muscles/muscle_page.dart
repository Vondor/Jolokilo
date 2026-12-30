// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/muscles/limits_store.dart';
import '../../data/muscles/trained_workouts.dart';
import '../../domain/model/choices.dart' hide Stored;
import '../../domain/model/moment.dart';
import '../../domain/muscles/muscle_balance.dart';
import '../../domain/muscles/set_limits.dart';
import '../../domain/muscles/trained_sets.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/picture_texts.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../exercises/exercise_texts.dart';
import '../workout/parts/workout_texts.dart';
import 'muscle_charts.dart';
import 'muscle_texts.dart';
import 'today.dart';

/// Picture 3.4: how much one muscle was trained, and by what.
class MusclePage extends StatelessWidget {
  const MusclePage(this.muscle, this.period, {super.key});

  final TrainedMuscle muscle;
  final TrainedPeriod period;

  @override
  Widget build(BuildContext context) => Today(
    builder: (context, now) => Stored(
      read: (services) async => (
        workouts: await services.database.trainedWorkouts(
          await services.exerciseList,
          now: services.now(),
        ),
        limits: await services.database.muscleLimits(),
      ),
      onError: (context) => _page(context, [
        Text(
          AppLocalizations.of(context).musclesNotRead,
          style: context.text.bodyMuted,
        ),
      ]),
      builder: (context, stored) => _page(
        context,
        stored == null
            ? const []
            : _content(context, stored.workouts, stored.limits, now),
      ),
    ),
  );

  Widget _page(BuildContext context, List<Widget> children) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: texts.trainedMuscle(muscle),
      sub: texts.lastDays(period),
      children: children,
    );
  }

  List<Widget> _content(
    BuildContext context,
    List<TrainedWorkout> workouts,
    MuscleLimits allLimits,
    Moment now,
  ) {
    final texts = AppLocalizations.of(context);
    final sets = trainedBalance(
      workouts,
      period: period,
      now: now,
    ).muscles[muscle]!;
    final weeks = weeksOfMuscle(muscle, workouts, now: now);
    final limits = allLimits.of(muscle);
    final notChecked = [
      for (final it in sets.from)
        if (it.isNotChecked) it.exercise,
    ];
    return [
      _Number(sets, limits, period),
      LimitScale(sets.perWeek, limits),
      if (sets.from.isEmpty)
        Text(texts.musclesNoSets(period.days), style: context.text.bodyMuted)
      else ...[
        _Title(switch (period) {
          TrainedPeriod.sevenDays => texts.musclesFrom,
          TrainedPeriod.fourteenDays => texts.musclesFromPerWeek,
        }),
        Column(
          children: [
            for (final it in sets.from)
              _share(context, it, last: it == sets.from.last),
          ],
        ),
        if (notChecked.isNotEmpty)
          Text(texts.notCheckedOnes(notChecked), style: context.text.sub),
      ],
      if (weeks.any((it) => !it.sets.isNone)) ...[
        _Title(texts.musclesWeeks(weeks.length)),
        WeekBars(weeks, limits),
      ],
      AppBox(
        gap: 4,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        children: [
          Text(texts.musclesHow, style: context.text.label),
          Text(texts.musclesHowText, style: context.text.bodyMuted),
        ],
      ),
      AppButton.secondary(
        texts.musclesChangeLimits,
        onPressed: () => AppRoute.limits.open<void>(context).ignore(),
      ),
    ];
  }

  /// At the right what the exercise gives this muscle. If that is not simply
  /// the sets that were done, because each counts half or it is an average,
  /// the small line says how many those were.
  Widget _share(BuildContext context, ExerciseShare it, {required bool last}) {
    final texts = AppLocalizations.of(context);
    return AppRow(
      title: it.exercise.nameIn(texts.localeName),
      sub: it.perWeek.hundredths == it.sets * 100
          ? texts.musclesWorkouts(it.workouts)
          : texts.musclesSetsInWorkouts(it.workouts, texts.commonSets(it.sets)),
      value: Text(
        texts.setsOf(it.perWeek),
        style: context.text.rowTitle.copyWith(fontWeight: FontWeight.w700),
      ),
      last: last,
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Semantics(
      header: true,
      child: FitText(text, style: context.text.sectionTitle),
    ),
  );
}

/// "14 sets, enough"
class _Number extends StatelessWidget {
  const _Number(this.sets, this.limits, this.period);

  final MuscleSets sets;
  final SetLimits limits;
  final TrainedPeriod period;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final count = sets.perWeek.hundredths / 100;
    final number = FitText(
      Formats.of(context).sets(sets.perWeek),
      maxLines: 1,
      style: context.text.number.copyWith(
        fontSize: 72,
        color: context.colors.accent,
      ),
    );
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FitText(
          switch (period) {
            TrainedPeriod.sevenDays => texts.musclesSetsWord(count),
            TrainedPeriod.fourteenDays => texts.musclesSetsAWeek(count),
          },
          style: context.text.pageTitle.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
        FitText(
          texts.muscleMark(markOf(limits.levelOf(sets.perWeek))).toLowerCase(),
          style: context.text.lead.copyWith(fontWeight: FontWeight.w500),
        ),
      ],
    );
    return MergeSemantics(
      child: hasLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [number, words],
            )
          : Row(
              spacing: 14,
              children: [
                Flexible(child: number),
                Expanded(child: words),
              ],
            ),
    );
  }
}
