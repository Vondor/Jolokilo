// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/progress/test_store.dart';
import '../../domain/model/day.dart';
import '../../domain/progress/comparable.dart';
import '../../domain/progress/direction_known.dart';
import '../../domain/progress/judging.dart';
import '../../domain/progress/open_test.dart';
import '../../domain/progress/questions.dart';
import '../../domain/progress/test_result.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/time_chart.dart';
import '../exercises/message_page.dart';
import '../plans/list/plan_actions.dart';
import '../workout/parts/workout_texts.dart';
import 'no_change_page.dart';
import 'progress_chart.dart';
import 'progress_texts.dart';
import 'try_texts.dart';

/// Picture 4.4: before and after the eight weeks, and what the user makes of
/// it. Needs the id of the exercise.
class TestResultPage extends StatefulWidget {
  const TestResultPage({super.key});

  @override
  State<TestResultPage> createState() => _TestResultPageState();
}

class _TestResultPageState extends State<TestResultPage> {
  /// While the answer is stored and the page closes, it stays as it was.
  var _leaving = false;
  ExerciseToTry? _shown;

  @override
  Widget build(BuildContext context) {
    final id = AppRoute.argumentOf<String>(context);
    return Stored(
      read: (services) async =>
          (it: await services.tests.read(id, await services.exerciseList)),
      onError: (_) => const ExerciseMessagePage.cantLoad(),
      builder: (context, answer) {
        if (answer == null) return const AppPage(title: '', children: []);
        if (!_leaving) _shown = answer.it;
        final it = _shown;
        if (it == null) return const ExerciseMessagePage.gone();
        final test = it.test;
        return test != null && test.isOver(context.services.now())
            ? _page(context, it, test)
            : AppPage(
                title: it.progress.exercise.nameIn(
                  AppLocalizations.of(context).localeName,
                ),
                children: [
                  Text(
                    AppLocalizations.of(context).tryNoResult,
                    style: context.text.lead,
                  ),
                ],
              );
      },
    );
  }

  Widget _page(BuildContext context, ExerciseToTry it, OpenTest test) {
    final texts = AppLocalizations.of(context);
    final exercise = it.progress.exercise;
    final review = TestReview(
      test,
      all: it.progress.values,
      moreIsStronger: moreMeansStronger(exercise),
    );
    final TestReview(:result) = review;
    final measure = result.measure;
    final inPlans = texts.backInPlans(it.back);
    return AppPage(
      title: exercise.nameIn(texts.localeName),
      sub: texts.tryTest,
      footer: _buttons(texts, it, test, result.outcome),
      children: [
        Semantics(
          header: true,
          child: FitText(
            texts.outcome(result.outcome),
            style: context.text.headline,
          ),
        ),
        ?_chart(context, test, review),
        if (measure != null) _Numbers(review),
        Text(texts.meaning(review), style: context.text.body),
        if (measure != null)
          Text(
            texts.tryNumbers(
              texts.measureName(
                measure,
                hasWeight: review.values.last.best.weightGrams != null,
              ),
            ),
            style: context.text.bodyMuted,
          ),
        if (it.back.isEmpty)
          Text(texts.tryNoWayBack, style: context.text.bodyMuted)
        else if (inPlans != null)
          FitText(inPlans, style: context.text.bodyMuted),
      ],
    );
  }

  /// The page leans to one side only where the numbers do. Where something
  /// hurts it never leans to more.
  List<Widget> _buttons(
    AppLocalizations texts,
    ExerciseToTry it,
    OpenTest test,
    TestOutcome outcome,
  ) {
    if (it.back.isEmpty) {
      return [
        AppButton.primary(
          texts.commonDone,
          onPressed: () => _end(test, outcome, goBack: false),
        ),
      ];
    }
    final isMore = test.change != ProgressChange.fewerSets;
    final leansToKeep = outcome == TestOutcome.better && !(it.hurts && isMore);
    final leansToBack = outcome == TestOutcome.worse && !(it.hurts && !isMore);
    void keep() => _end(test, outcome, goBack: false);
    void back() => _end(test, outcome, goBack: true);
    final keepText = texts.keep(test), backText = texts.goBack(it.back);
    return [
      if (leansToBack) ...[
        AppButton.primary(backText, onPressed: back),
        AppButton.secondary(keepText, onPressed: keep),
      ] else ...[
        if (leansToKeep)
          AppButton.primary(keepText, onPressed: keep)
        else
          AppButton.secondary(keepText, onPressed: keep),
        AppButton.secondary(backText, onPressed: back),
      ],
    ];
  }

  /// Null if there is no workout to show.
  Widget? _chart(BuildContext context, OpenTest test, TestReview review) {
    final TestReview(:values, :result) = review;
    if (values.isEmpty) return null;
    final measure = result.measure ?? measuresFor(values).first;
    final shown = having(measure, values);
    if (shown.isEmpty) return null;
    final texts = AppLocalizations.of(context);
    final first = shown.first.day;
    String notBefore(String day) =>
        daysSince(first, today: day) < 0 ? first : day;
    TimeTrend level(String from, String to, double value) => (
      start: (day: notBefore(from), value: value),
      end: (day: to, value: value),
      isWarning: result.outcome == TestOutcome.worse,
    );
    return ProgressChart(
      measure: measure,
      what: texts.measureName(
        measure,
        hasWeight: shown.last.best.weightGrams != null,
      ),
      dots: [for (final it in shown) (day: it.day, value: measure.of(it)!)],
      today: test.endsDay,
      height: 210,
      mark: daysSince(first, today: test.startDay) < 0
          ? null
          : (day: test.startDay, label: texts.tryMark),
      // The two averages that were compared, over their days.
      before: result.before == null
          ? null
          : level(first, test.startDay, result.before!),
      trend: result.now == null
          ? null
          : level(
              dayAfter(test.endsDay, 1 - nowDays),
              test.endsDay,
              result.now!,
            ),
    );
  }

  Future<void> _end(
    OpenTest test,
    TestOutcome outcome, {
    required bool goBack,
  }) async {
    if (_leaving) return;
    _leaving = true;
    var isDone = false;
    try {
      isDone = await endTest(context, test, goBack: goBack, outcome: outcome);
      if (isDone && mounted && isStillOpen(context)) Navigator.pop(context);
    } finally {
      if (!isDone) _leaving = false;
    }
  }
}

/// Stores what the user decided, says so and offers to take it back.
Future<bool> endTest(
  BuildContext context,
  OpenTest test, {
  required bool goBack,
  TestOutcome? outcome,
}) {
  final texts = AppLocalizations.of(context);
  final tests = context.services.tests;
  return changePlansWithUndo(
    context,
    (_) async => (
      goBack ? texts.tryWentBack : texts.tryKept,
      await tests.end(test, goBack: goBack, outcome: outcome),
    ),
  );
}

/// Asks before a test ends early, and what happens to the plans.
Future<void> stopTest(
  BuildContext context,
  OpenTest test,
  List<WayBack> back,
) async {
  final texts = AppLocalizations.of(context);
  final inPlans = texts.backInPlans(back);
  final goBack = await showAppSheet<bool>(
    context,
    title: texts.tryStopTitle,
    children: (context) => [
      Text(texts.tryStopText, style: context.text.lead),
      if (back.isEmpty)
        Text(texts.tryNoWayBack, style: context.text.bodyMuted)
      else if (inPlans != null)
        FitText(inPlans, style: context.text.bodyMuted),
      if (back.isEmpty)
        AppButton.secondary(
          texts.tryStop,
          onPressed: () => Navigator.pop(context, false),
        )
      else ...[
        AppButton.secondary(
          texts.goBack(back),
          onPressed: () => Navigator.pop(context, true),
        ),
        AppButton.secondary(
          texts.keep(test),
          onPressed: () => Navigator.pop(context, false),
        ),
      ],
      AppButton.quiet(texts.tryGoOn, onPressed: () => Navigator.pop(context)),
    ],
  );
  if (goBack == null || !context.mounted) return;
  await endTest(context, test, goBack: goBack);
}

/// Before and now, with the sets that were really done.
class _Numbers extends StatelessWidget {
  const _Numbers(this.review);

  final TestReview review;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final TestReview(:result, :setsBefore, :setsNow) = review;
    final before = result.before!, now = result.now!;
    // An average is not exact to the gram. For light weights a kilo is a lot,
    // and two different results must not look the same.
    int kilos(double average) => (average / 1000).round();
    final isFine =
        min(before, now) < 50000 ||
        result.outcome != TestOutcome.cannotTell && kilos(before) == kilos(now);
    final step = isFine ? 100 : 1000;
    String written(double average) => switch (result.measure!) {
      final measure && (Measure.reps || Measure.seconds) => texts.measured(
        measure,
        average,
      ),
      _ => texts.bodyKilos(
        Formats.of(context)
            .decimal((average / step).round() * step, decimals: 3),
      ),
    };
    Widget box(
      String title,
      double average,
      int? sets, {
      bool strong = false,
    }) => MergeSemantics(
      child: AppBox(
        gap: 2,
        children: [
          Text(title, style: context.text.value),
          Text(
            written(average),
            style: context.text.result.copyWith(
              color: strong ? context.colors.accent : null,
            ),
          ),
          if (sets != null)
            Text(texts.commonSets(sets), style: context.text.value),
        ],
      ),
    );
    final boxes = [
      box(texts.tryBefore, before, setsBefore),
      box(
        texts.tryNow,
        now,
        setsNow,
        strong: result.outcome == TestOutcome.better,
      ),
    ];
    return hasLargeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: boxes,
          )
        : IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [for (final it in boxes) Expanded(child: it)],
            ),
          );
  }
}
