// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/muscles/plan_muscles_store.dart';
import '../../domain/model/choices.dart' hide Stored;
import '../../domain/model/day.dart';
import '../../domain/model/moment.dart';
import '../../domain/muscles/plan_muscles.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/time_chart.dart';
import '../exercises/exercise_texts.dart';
import '../progress/progress_texts.dart';
import '../workout/parts/workout_texts.dart';
import 'muscle_texts.dart';
import 'today.dart';

/// What every workout with one plan gave a muscle, on a true time line. Also for
/// a plan in the archive or the bin. Without a picture.
class PlanMusclesPage extends StatefulWidget {
  const PlanMusclesPage(this.planId, {super.key});

  final String planId;

  @override
  State<PlanMusclesPage> createState() => _PlanMusclesPageState();
}

class _PlanMusclesPageState extends State<PlanMusclesPage> {
  /// Null until the user chose one.
  ProgressSpan? _span;
  TrainedMuscle? _muscle;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Today(
      builder: (context, now) => Stored(
        read: (services) async => (
          it: await services.database.musclesOfPlan(
            widget.planId,
            now: services.now(),
          ),
        ),
        onError: (_) => _message(texts.musclesNotRead),
        builder: (context, read) => switch (read) {
          null => const AppPage(title: '', children: []),
          (it: null) => _message(texts.plantimeGone),
          (it: final all?) => AppPage(
            title: texts.plantimeTitle,
            sub: all.plan.name,
            gap: 12,
            children: _content(context, all.workouts, now),
          ),
        },
      ),
    );
  }

  Widget _message(String text) => AppPage(
    title: AppLocalizations.of(context).plantimeTitle,
    children: [Text(text, style: context.text.bodyMuted)],
  );

  List<Widget> _content(
    BuildContext context,
    List<PlanWorkout> workouts,
    Moment now,
  ) {
    final texts = AppLocalizations.of(context);
    Widget muted(String text) => Text(text, style: context.text.bodyMuted);
    if (workouts.isEmpty) return [muted(texts.plantimeNone)];
    final spans = ProgressSpan.usefulFor([
      for (final it in workouts) it.started.day,
    ], today: now.day);
    final span = spans.contains(_span) ? _span! : spans.first;
    final shown = [
      for (final it in workouts)
        if (span.has(it.started.day, today: now.day)) it,
    ];
    final spanChips = AppChips(
      children: [
        for (final it in spans)
          AppChip(
            texts.spanName(it),
            chosen: it == span,
            onTap: () => setState(() => _span = it),
          ),
      ],
    );
    final muscles = PlanMuscles.musclesOf(shown);
    if (muscles.isEmpty) {
      return [if (spans.length > 1) spanChips, muted(texts.plantimeNoMuscle)];
    }
    // A muscle that got nothing in this time is not offered.
    final muscle = muscles.contains(_muscle) ? _muscle! : muscles.first;
    final months = areShownByMonth(shown) ? PlanMonth.of(shown) : null;
    final dots = months == null
        ? [
            for (final it in shown)
              (day: it.started.day, value: it.setsOf(muscle).hundredths / 100),
          ]
        : [for (final it in months) (day: it.day, value: it.averageOf(muscle))];
    final emptyMonths = {
      for (var i = 1; i < (months?.length ?? 0); i++)
        if (months![i - 1].isApartFrom(months[i])) i - 1,
    };
    return [
      if (spans.length > 1) spanChips,
      if (muscles.length > 1)
        AppChips(
          children: [
            for (final it in muscles)
              AppChip(
                texts.trainedMuscle(it),
                chosen: it == muscle,
                onTap: () => setState(() => _muscle = it),
              ),
          ],
        ),
      Semantics(
        header: true,
        child: FitText(
          months == null
              ? texts.plantimeSets(texts.trainedMuscle(muscle))
              : texts.plantimeAverage(texts.trainedMuscle(muscle)),
          style: context.text.sectionTitle,
        ),
      ),
      TimeChart(
        dots: dots,
        today: now.day,
        inWords: _inWords(context, muscle, shown, now),
        writeValue: (value) => '${value.round()}',
        unit: 1,
        leastRange: 4,
        fromZero: true,
        areAverages: months != null,
        gaps: months == null ? null : emptyMonths,
      ),
      muted(
        [
          if (months == null) ...[
            texts.plantimeText,
            if (TimeChart.hasGap(dots)) texts.plantimeDashed,
          ] else ...[
            texts.plantimeMonths,
            if (emptyMonths.isNotEmpty) texts.plantimeMonthsDashed,
          ],
        ].join(' '),
      ),
      Semantics(
        header: true,
        child: FitText(texts.plantimeAll, style: context.text.sectionTitle),
      ),
      Column(
        children: [
          for (final it in muscles)
            AppRow(
              title: texts.trainedMuscle(it),
              sub: shown.length == 1
                  ? texts.setsOf(shown.single.setsOf(it))
                  : texts.plantimeFirstLast(
                      texts.setsOf(shown.first.setsOf(it)),
                      texts.setsOf(shown.last.setsOf(it)),
                    ),
              last: it == muscles.last,
            ),
        ],
      ),
      muted(texts.musclesHowText),
    ];
  }

  /// The chart for whoever can't see it.
  String _inWords(
    BuildContext context,
    TrainedMuscle muscle,
    List<PlanWorkout> shown,
    Moment now,
  ) {
    final texts = AppLocalizations.of(context);
    String date(PlanWorkout it) => dateOf(context, it.started.day, now: now);
    String written(PlanWorkout it) => texts.setsOf(it.setsOf(muscle));
    final what = texts.trainedMuscle(muscle);
    final workouts = texts.progressWorkouts(shown.length);
    if (shown.length == 1) {
      return texts.progressChartOne(
        what,
        workouts,
        date(shown.single),
        written(shown.single),
      );
    }
    final inOrder = [...shown]
      ..sort(
        (a, b) =>
            a.setsOf(muscle).hundredths.compareTo(b.setsOf(muscle).hundredths),
      );
    var gap = 0;
    for (var i = 1; i < shown.length; i++) {
      final days = daysSince(
        shown[i - 1].started.day,
        today: shown[i].started.day,
      );
      if (days > gap) gap = days;
    }
    return [
      texts.progressChart(
        what,
        workouts,
        shown.first.started.day == shown.last.started.day
            ? date(shown.first)
            : texts.progressPeriod(date(shown.first), date(shown.last)),
        written(shown.first),
        written(shown.last),
        written(inOrder.first),
        written(inOrder.last),
      ),
      if (gap > 0) texts.progressLongestGap(gap),
    ].join(' ');
  }
}
