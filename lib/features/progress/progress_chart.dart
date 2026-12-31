// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../domain/model/day.dart';
import '../../domain/progress/comparable.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../domain/progress/judging.dart';
import '../../domain/progress/statistics.dart';
import '../../domain/progress/trend.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/time_chart.dart';
import '../workout/parts/workout_texts.dart';
import 'progress_texts.dart';

/// The workouts of one exercise as dots, also in words for a screen reader.
class ProgressChart extends StatelessWidget {
  const ProgressChart({
    required this.measure,
    required this.what,
    required this.dots,
    required this.today,
    this.trend,
    this.before,
    this.mark,
    this.height = 250,
    super.key,
  });

  /// The number the [dots] stand for, and its name.
  final Measure measure;
  final String what;

  /// The rest is that of the [TimeChart].
  final List<TimeDot> dots;
  final String today;
  final TimeTrend? trend;
  final TimeTrend? before;
  final ({String day, String label})? mark;
  final double height;

  @override
  Widget build(BuildContext context) => TimeChart(
    dots: dots,
    today: today,
    trend: trend,
    before: before,
    mark: mark,
    height: height,
    inWords: _inWords(context),
    writeValue: (value) => switch (measure) {
      Measure.reps || Measure.seconds => '${value.round()}',
      _ => Formats.of(context).decimal(value.round(), decimals: 3),
    },
    unit: switch (measure) {
      Measure.reps || Measure.seconds => 1,
      _ => 1000,
    },
    // Less than 15 % of strength never fills the chart.
    leastRange:
        15 * measure.onePercentAt(medianOf([for (final it in dots) it.value])),
  );

  /// The chart for whoever can't see it. What the trend says stands below it
  /// as a text.
  String _inWords(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final now = context.services.now();
    String date(String day) => dateOf(context, day, now: now);
    String written(double value) => texts.measured(measure, value);
    final workouts = texts.progressWorkouts(dots.length);
    final values = [for (final it in dots) it.value];
    if (dots.length == 1) {
      return texts.progressChartOne(
        what,
        workouts,
        date(dots.single.day),
        written(values.single),
      );
    }
    final gap = [
      for (var i = 1; i < dots.length; i++)
        daysSince(dots[i - 1].day, today: dots[i].day),
    ].reduce(max);
    return [
      texts.progressChart(
        what,
        workouts,
        dots.first.day == dots.last.day
            ? date(dots.first.day)
            : texts.progressPeriod(date(dots.first.day), date(dots.last.day)),
        written(values.first),
        written(values.last),
        written(values.reduce(min)),
        written(values.reduce(max)),
      ),
      if (gap > 0) texts.progressLongestGap(gap),
    ].join(' ');
  }
}

/// The last 3 months of an exercise that has a trend, with its line.
class RecentChart extends StatelessWidget {
  const RecentChart(this.progress, {this.height = 170, super.key});

  final ExerciseProgress progress;
  final double height;

  @override
  Widget build(BuildContext context) {
    final trend = progress.trend;
    final measure = trend.measure!;
    final shown = having(measure, progress.valuesIn(ProgressSpan.months));
    return ProgressChart(
      measure: measure,
      what: AppLocalizations.of(context)
          .measureName(measure, hasWeight: shown.last.best.weightGrams != null),
      dots: [for (final it in shown) (day: it.day, value: measure.of(it)!)],
      today: progress.today,
      trend: lineOfTrend(trend),
      height: height,
    );
  }
}

/// The line of [trend], ready for a [ProgressChart].
TimeTrend lineOfTrend(Trend trend) {
  TimeDot at(Dot dot) =>
      (day: dayAfter(trend.from.first.day, dot.day), value: dot.value);
  return (
    start: at(trend.line!.start),
    end: at(trend.line!.end),
    isWarning: trend.state == TrendState.falling,
  );
}
