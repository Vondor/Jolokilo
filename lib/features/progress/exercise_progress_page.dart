// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/progress/progress_queries.dart';
import '../../domain/model/day.dart';
import '../../domain/progress/comparable.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../domain/progress/judging.dart';
import '../../domain/progress/statistics.dart';
import '../../domain/progress/trend.dart';
import '../../domain/workout/effort_rules.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/time_chart.dart';
import '../exercises/message_page.dart';
import '../history/history_texts.dart';
import '../workout/parts/workout_texts.dart';
import 'progress_texts.dart';

/// Pictures 4.2 and 8.4. Needs the id of the exercise.
class ExerciseProgressPage extends StatefulWidget {
  const ExerciseProgressPage({super.key});

  @override
  State<ExerciseProgressPage> createState() => _ExerciseProgressPageState();
}

class _ExerciseProgressPageState extends State<ExerciseProgressPage> {
  var _showsTrend = true;

  /// Null until the user chose one.
  ProgressSpan? _span;

  @override
  Widget build(BuildContext context) {
    final id = AppRoute.argumentOf<String>(context);
    return Stored(
      read: (services) async => (
        exercise: await services.database.progressOf(
          id,
          await services.exerciseList,
          now: services.now(),
        ),
      ),
      onError: (_) => const ExerciseMessagePage.cantLoad(),
      builder: (context, answer) => switch (answer) {
        null => const AppPage(title: '', children: []),
        (exercise: null) => const ExerciseMessagePage.gone(),
        (exercise: final it?) => AppPage(
          title: it.exercise.nameIn(AppLocalizations.of(context).localeName),
          gap: 12,
          children: it.values.isEmpty
              ? [
                  Text(
                    AppLocalizations.of(context).progressNone,
                    style: context.text.lead,
                  ),
                ]
              : _content(context, it),
        ),
      },
    );
  }

  List<Widget> _content(BuildContext context, ExerciseProgress progress) {
    final texts = AppLocalizations.of(context);
    final now = context.services.now();
    final span = progress.spans.contains(_span) ? _span! : progress.spans.first;
    final shown = progress.valuesIn(span);
    final last = shown.last;
    final trend = progress.trend;
    final measure = progress.measureIn(span);
    final what = texts.measureName(
      measure,
      hasWeight: last.best.weightGrams != null,
    );
    // Not every workout has the number that the chart shows.
    final inChart = having(measure, shown);
    final dots = [
      for (final it in inChart) (day: it.day, value: measure.of(it)!),
    ];
    final hasLine = trend.line != null;
    final sets = progress.setsIn(span);
    String date(String day) => dateOf(context, day, now: now);
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          FitText(texts.effortUnbroken(last.best), style: context.text.result),
          Text(
            texts.bestSetOn(last, dayWords(context, last.day, now: now)),
            style: context.text.bodyMuted,
          ),
          if (inChart.first != last)
            Text(
              texts.progressStart(
                date(inChart.first.day),
                texts.effortUnbroken(inChart.first.best),
              ),
              style: context.text.bodyMuted,
            ),
        ],
      ),
      if (progress.spans.length > 1)
        AppChips(
          children: [
            for (final it in progress.spans)
              AppChip(
                texts.spanName(it),
                chosen: it == span,
                onTap: () => setState(() => _span = it),
              ),
          ],
        ),
      TimeChart(
        dots: dots,
        today: now.day,
        trend: hasLine && _showsTrend ? _lineOf(trend) : null,
        inWords: _inWords(context, measure, dots, what),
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
            15 *
            measure.onePercentAt(medianOf([for (final it in dots) it.value])),
      ),
      Text(
        [
          if (measure == Measure.estimatedMax)
            texts.progressMaxText
          else
            texts.progressSentence(what),
          texts.progressEachDot,
          if (TimeChart.hasGap(dots)) texts.progressDashed,
          if (hasLine && _showsTrend) texts.progressTrendText,
          if (dots.length < shown.length)
            texts.progressLeftOut(shown.length - dots.length),
        ].join(' '),
        style: context.text.bodyMuted,
      ),
      if (hasLine)
        AppSwitchRow(
          title: texts.progressShowTrend,
          sub: texts.trendSentence(trend),
          on: _showsTrend,
          height: AppSizes.touch,
          last: true,
          onChanged: (it) => setState(() => _showsTrend = it),
        )
      else if (texts.whyNoTrend(progress, date: date) case (
        final title,
        final why,
      ))
        AppBox(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          children: [
            Text(title, style: context.text.sectionTitle),
            Text(why, style: context.text.bodyMuted),
          ],
        ),
      if (sets != null) ...[
        Semantics(
          header: true,
          child: Text(
            texts.progressSets(date(shown.first.day)),
            style: context.text.sectionTitle,
          ),
        ),
        _SetWords(sets),
      ],
    ];
  }

  static TimeTrend _lineOf(Trend trend) {
    TimeDot at(Dot dot) =>
        (day: dayAfter(trend.from.first.day, dot.day), value: dot.value);
    return (
      start: at(trend.line!.start),
      end: at(trend.line!.end),
      isWarning: trend.state == TrendState.falling,
    );
  }

  /// The chart for whoever can't see it. What the trend says stands below it
  /// as a text.
  String _inWords(
    BuildContext context,
    Measure measure,
    List<TimeDot> dots,
    String what,
  ) {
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

/// How many sets count as max strength, muscle building and endurance: three
/// boxes side by side, or rows if a word would not fit.
class _SetWords extends StatelessWidget {
  const _SetWords(this.sets);

  final Map<SetWord, int> sets;

  static const _gap = 8.0;
  static const _side = 12.0;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = (constraints.maxWidth - 2 * _gap) / 3 - 2 * _side;
        final fits = SetWord.values.every(
          (it) => _longestWord(context, texts.setWord(it)) <= room,
        );
        if (!fits) {
          return Column(
            children: [
              for (final MapEntry(key: word, value: count) in sets.entries)
                AppRow(
                  title: texts.setWord(word),
                  sub: texts.setWordRange(word),
                  value: Text(
                    texts.commonSets(count),
                    style: context.text.rowTitle,
                  ),
                  last: word == SetWord.values.last,
                ),
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _gap,
            children: [
              for (final MapEntry(key: word, value: count) in sets.entries)
                Expanded(
                  child: MergeSemantics(
                    child: AppBox(
                      padding: const EdgeInsets.all(_side),
                      gap: 2,
                      children: [
                        Text(
                          '$count',
                          semanticsLabel: texts.commonSets(count),
                          style: context.text.setCount,
                        ),
                        Text(texts.setWord(word), style: context.text.small),
                        Text(
                          texts.setWordRange(word),
                          style: context.text.axis,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static double _longestWord(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: context.text.small),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.minIntrinsicWidth;
    painter.dispose();
    return width.ceilToDouble();
  }
}
