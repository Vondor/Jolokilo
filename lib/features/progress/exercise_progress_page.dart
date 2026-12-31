// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/progress/test_store.dart';
import '../../domain/progress/comparable.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../domain/progress/judging.dart';
import '../../domain/workout/effort_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/time_chart.dart';
import '../exercises/message_page.dart';
import '../history/history_texts.dart';
import '../workout/parts/workout_texts.dart';
import 'getting_weaker_page.dart';
import 'no_change_page.dart';
import 'pain_page.dart';
import 'progress_chart.dart';
import 'progress_texts.dart';
import 'test_result_page.dart';
import 'try_texts.dart';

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
        exercise: await services.tests.read(id, await services.exerciseList),
      ),
      onError: (_) => const ExerciseMessagePage.cantLoad(),
      builder: (context, answer) => switch (answer) {
        null => const AppPage(title: '', children: []),
        (exercise: null) => const ExerciseMessagePage.gone(),
        (exercise: final all?) => AppPage(
          title: all.progress.exercise.nameIn(
            AppLocalizations.of(context).localeName,
          ),
          gap: 12,
          children: all.progress.values.isEmpty
              ? [
                  Text(
                    AppLocalizations.of(context).progressNone,
                    style: context.text.lead,
                  ),
                ]
              : _content(context, all),
        ),
      },
    );
  }

  List<Widget> _content(BuildContext context, ExerciseToTry all) {
    final ExerciseToTry(:progress, :test) = all;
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
    final isOver = test?.isOver(now) ?? false;
    return [
      if (test != null && isOver)
        _box([
          Text(texts.tryTest, style: context.text.sectionTitle),
          Text(texts.tryAskOver, style: context.text.bodyMuted),
          AppButton.primary(
            texts.tryAskResult,
            size: AppButtonSize.small,
            onPressed: () => unawaited(
              AppRoute.testResult.open<void>(
                context,
                argument: progress.exercise.id,
              ),
            ),
          ),
        ]),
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
      ProgressChart(
        measure: measure,
        what: what,
        dots: dots,
        today: now.day,
        trend: hasLine && _showsTrend ? lineOfTrend(trend) : null,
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
        _box([
          Text(title, style: context.text.sectionTitle),
          Text(why, style: context.text.bodyMuted),
        ]),
      if (all.hurts)
        _box([
          Text(texts.carefulHere, style: context.text.sectionTitle),
          Text(
            texts.carefulHereText(texts.regionNames(all.carefulWith)),
            style: context.text.bodyMuted,
          ),
          AppButton.secondary(
            texts.carefulChange,
            size: AppButtonSize.small,
            onPressed: () => unawaited(openPain(context, progress.exercise.id)),
          ),
        ])
      else if (canAskWhy(all))
        AppButton.secondary(
          texts.weakerAsk,
          onPressed: () => unawaited(
            AppRoute.gettingWeaker.open<void>(
              context,
              argument: progress.exercise.id,
            ),
          ),
        )
      else if (all.suggestions.isNotEmpty)
        AppButton.secondary(
          texts.tryWhat,
          onPressed: () => unawaited(
            AppRoute.noChange.open<void>(
              context,
              argument: progress.exercise.id,
            ),
          ),
        )
      else if (all.setsDiffer)
        Text(texts.tryDifferentSets, style: context.text.bodyMuted),
      if (test != null && !isOver)
        _box([
          Text(texts.tryTest, style: context.text.sectionTitle),
          Text(
            [
              texts.running(test),
              texts.tryUntil(date(test.startDay)),
              texts.tryResultOn(date(test.endsDay)),
            ].join(' '),
            style: context.text.bodyMuted,
          ),
          AppButton.quiet(
            texts.tryStop,
            onPressed: () => unawaited(stopTest(context, test, all.back)),
          ),
        ]),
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

  static Widget _box(List<Widget> children) => AppBox(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    children: children,
  );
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
