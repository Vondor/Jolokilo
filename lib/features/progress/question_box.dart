// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/progress/test_store.dart';
import '../../domain/progress/questions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../plans/list/plan_actions.dart';
import 'no_change_page.dart';

/// The question after this workout, or null. A question is never worth more
/// than the page it stands on, so if reading it fails there is none.
Future<WorkoutQuestion?> questionAfter(
  AppServices services,
  String workoutId,
) async {
  try {
    return await services.tests.questionAfter(
      workoutId,
      await services.exerciseList,
    );
  } catch (error, trace) {
    reportToConsole(error, trace);
    return null;
  }
}

/// One question on the page after a workout. It covers nothing: whoever does
/// not answer simply goes on, and it may come again after another workout.
class QuestionBox extends StatelessWidget {
  const QuestionBox(this.question, {super.key});

  final WorkoutQuestion question;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (:kind, :exercise) = this.question;
    final id = exercise.exercise.id;
    final (route, question, button) = switch (kind) {
      QuestionKind.testResult => (
        AppRoute.testResult,
        texts.tryAskOver,
        texts.tryAskResult,
      ),
      QuestionKind.whyWeaker => (
        AppRoute.gettingWeaker,
        texts.weakerQuestion,
        texts.weakerAnswer,
      ),
      QuestionKind.tryChange => (
        AppRoute.noChange,
        texts.tryAskFlat,
        texts.tryAskLook,
      ),
    };
    return AppBox(
      children: [
        Text(
          exercise.exercise.nameIn(texts.localeName),
          style: context.text.boxTitle,
        ),
        Text(question, style: context.text.body),
        AppButton.secondary(
          button,
          size: AppButtonSize.small,
          onPressed: () => unawaited(route.open<void>(context, argument: id)),
        ),
        AppButton.quiet(
          texts.tryNotNow,
          onPressed: () async {
            final app = Navigator.of(context).context;
            final tests = context.services.tests;
            await changePlans(context, (_) async {
              await tests.putOff(kind, id);
              if (app.mounted) showNotice(app, texts.tryPutOff);
            });
          },
        ),
      ],
    );
  }
}
