// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/progress/test_store.dart';
import '../../domain/progress/questions.dart';
import '../../domain/progress/trend.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/fit_text.dart';
import '../exercises/message_page.dart';
import '../plans/list/plan_actions.dart';
import 'no_change_page.dart';
import 'pain_page.dart';
import 'progress_chart.dart';

/// Whether there is a fall whose reason the app does not know.
bool canAskWhy(ExerciseToTry it) =>
    it.progress.trend.state == TrendState.falling && !it.hurts;

/// Picture 4.5: the numbers of an exercise go down, and the app asks why. Needs
/// the id of the exercise. No answer changes a plan.
class GettingWeakerPage extends StatefulWidget {
  const GettingWeakerPage({super.key});

  @override
  State<GettingWeakerPage> createState() => _GettingWeakerPageState();
}

class _GettingWeakerPageState extends State<GettingWeakerPage> {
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
    Widget headline(String text) => Semantics(
      header: true,
      child: FitText(text, style: context.text.headline),
    );
    if (!canAskWhy(it)) {
      return AppPage(
        title: title,
        children: [
          headline(texts.weakerOver),
          Text(texts.weakerOverText, style: context.text.lead),
        ],
      );
    }
    return AppPage(
      title: title,
      sub: texts.tryPeriod,
      gap: 9,
      children: [
        headline(texts.weakerTitle),
        RecentChart(it.progress, height: 150),
        Text(texts.weakerNumbers, style: context.text.bodyMuted),
        Semantics(
          header: true,
          child: FitText(texts.weakerAsk, style: context.text.boxTitle),
        ),
        AppButton.secondary(
          texts.weakerPain,
          onPressed: () => _pain(exercise.id),
        ),
        for (final (reason, text) in [
          (WeakerReason.illOrBreak, texts.weakerIll),
          (WeakerReason.sleepStressFood, texts.weakerSleep),
          (WeakerReason.onPurpose, texts.weakerPurpose),
          (WeakerReason.unknown, texts.weakerUnknown),
        ])
          AppButton.secondary(
            text,
            onPressed: () => _answer(exercise.id, reason),
          ),
        AppButton.quiet(texts.tryNotNow, onPressed: () => _notNow(exercise.id)),
      ],
    );
  }

  /// This page closes once the user has said where it hurts.
  Future<void> _pain(String exerciseId) async {
    if (_leaving) return;
    _leaving = true;
    try {
      await openPain(
        context,
        exerciseId,
        onAnswered: () {
          if (mounted && isStillOpen(context)) Navigator.pop(context);
        },
      );
    } finally {
      // Closing it keeps showing what it was.
      if (mounted && isStillOpen(context)) setState(() => _leaving = false);
    }
  }

  Future<void> _answer(String exerciseId, WeakerReason reason) => _leave(() {
    final texts = AppLocalizations.of(context);
    final app = Navigator.of(context).context;
    final careful = context.services.careful;
    return changePlans(context, (_) async {
      final undo = await careful.answer(exerciseId, reason);
      if (!app.mounted) return;
      showNotice(
        app,
        reason.startsAfresh ? texts.weakerAfresh : texts.weakerNoted,
        onUndo: () => changePlans(app, (_) => undo()),
      );
    });
  });

  Future<void> _notNow(String exerciseId) => _leave(() {
    final texts = AppLocalizations.of(context);
    final app = Navigator.of(context).context;
    final tests = context.services.tests;
    return changePlans(context, (_) async {
      await tests.putOff(QuestionKind.whyWeaker, exerciseId);
      if (app.mounted) showNotice(app, texts.tryPutOff);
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
