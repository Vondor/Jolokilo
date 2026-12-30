// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/progress/test_store.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../domain/progress/judging.dart';
import '../../domain/progress/plan_change.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/fit_text.dart';
import '../exercises/message_page.dart';
import '../plans/list/plan_actions.dart';
import 'progress_chart.dart';
import 'progress_texts.dart';
import 'try_texts.dart';

extension TestStoreOfApp on AppServices {
  TestStore get tests => TestStore(database, now: now);
}

/// Picture 4.3: an exercise that stands still, and one thing to try. Needs the
/// id of the exercise. Nothing changes before "Try it for 8 weeks".
class NoChangePage extends StatefulWidget {
  const NoChangePage({super.key});

  @override
  State<NoChangePage> createState() => _NoChangePageState();
}

class _NoChangePageState extends State<NoChangePage> {
  /// How often "Suggest something else" was tapped.
  var _index = 0;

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
        return it == null
            ? const ExerciseMessagePage.gone()
            : _page(context, it);
      },
    );
  }

  Widget _page(BuildContext context, ExerciseToTry it) {
    final texts = AppLocalizations.of(context);
    final exercise = it.progress.exercise;
    final title = exercise.nameIn(texts.localeName);
    if (it.suggestions.isEmpty) {
      return AppPage(
        title: title,
        children: [
          Semantics(
            header: true,
            child: FitText(texts.tryNothing, style: context.text.headline),
          ),
          Text(texts.tryNothingText, style: context.text.lead),
        ],
      );
    }
    final shown = it.suggestions[_index % it.suggestions.length];
    final (what, why) = texts.suggestion(shown, isTooMuch: it.isTooMuch);
    return AppPage(
      title: title,
      sub: texts.tryPeriod,
      footer: [
        AppButton.primary(
          texts.tryStart,
          onPressed: () => _start(exercise.id, shown),
        ),
        if (it.suggestions.length > 1)
          AppButton.secondary(
            texts.tryElse,
            onPressed: () => setState(() => _index++),
          ),
        AppButton.quiet(texts.tryFine, onPressed: () => _isFine(exercise.id)),
      ],
      children: [
        Semantics(
          header: true,
          child: FitText(texts.tryTitle, style: context.text.headline),
        ),
        _chart(context, it.progress),
        Text(texts.tryNoClear, style: context.text.bodyMuted),
        Semantics(
          liveRegion: true,
          container: true,
          child: AppBox(
            children: [
              Text(what, style: context.text.boxTitle),
              // The more plans change, the sooner that has to be seen.
              if (shown.places.length > 1) ..._changes(context, shown),
              Text('$why ${texts.tryThen}', style: context.text.body),
              if (shown.places.length == 1) ..._changes(context, shown),
            ],
          ),
        ),
        if (it.alsoTested.isNotEmpty)
          Text(
            texts.tryAlso(it.alsoTested.first.nameIn(texts.localeName)),
            style: context.text.bodyMuted,
          ),
      ],
    );
  }

  Widget _chart(BuildContext context, ExerciseProgress progress) {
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
      height: 170,
    );
  }

  /// What the yes is for: the numbers in every plan that has the exercise.
  List<Widget> _changes(BuildContext context, SuggestedChange shown) {
    final texts = AppLocalizations.of(context);
    final PlaceChange(:place, :before, :after) = shown.places.first;
    if (place == null) {
      return [
        Text(
          texts.tryNoPlan(texts.instead(after, before)),
          style: context.text.label,
        ),
      ];
    }
    return [
      Text(texts.tryPlans(shown.places.length), style: context.text.label),
      for (final it in shown.places)
        FitText(
          texts.tryInPlan(
            it.place!.planName,
            texts.instead(it.after, it.before),
          ),
          style: context.text.body,
        ),
    ];
  }

  Future<void> _start(String exerciseId, SuggestedChange wanted) =>
      _leave(() async {
        final texts = AppLocalizations.of(context);
        final app = Navigator.of(context).context;
        final tests = context.services.tests;
        var isStarted = false;
        final isStored = await changePlans(context, (_) async {
          final undo = await tests.start(exerciseId, wanted);
          isStarted = undo != null;
          if (!app.mounted) return;
          if (undo == null) {
            showNotice(app, texts.tryPlanChanged);
          } else {
            showNotice(
              app,
              texts.tryStarted,
              onUndo: () => changePlans(app, (_) => undo()),
            );
          }
        });
        return isStored && isStarted;
      });

  Future<void> _isFine(String exerciseId) => _leave(() async {
    final texts = AppLocalizations.of(context);
    final app = Navigator.of(context).context;
    final tests = context.services.tests;
    return changePlans(context, (_) async {
      await tests.isFine(exerciseId);
      if (app.mounted) showNotice(app, texts.tryFineDone);
    });
  });

  Future<void> _leave(Future<bool> Function() store) async {
    if (_leaving) return;
    _leaving = true;
    var isDone = false;
    try {
      isDone = await store();
      if (isDone && mounted && isStillOpen(context)) Navigator.pop(context);
    } finally {
      if (!isDone) _leaving = false;
    }
  }
}
