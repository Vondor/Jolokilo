// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/workouts/workout_service.dart';
import '../../domain/model/records.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/fit_text.dart';
import '../history/history_texts.dart';

/// Between the tap and the workout page a second tap must do nothing: it would
/// drop the workout that the first one has just begun.
final _starting = Expando<bool>();

/// "Start workout": starts this plan and opens the workout. One with sets that
/// is not finished is only gone on with silently if it has the same plan and
/// was started today; otherwise the user is asked. The future ends when the
/// user is back.
Future<void> startWorkout(BuildContext context, String planId) async {
  final services = context.services;
  if (_starting[services] ?? false) return;
  _starting[services] = true;
  final String? workoutId;
  try {
    workoutId = await _start(context, planId);
  } catch (error, trace) {
    reportToConsole(error, trace);
    if (context.mounted) {
      showNotice(context, AppLocalizations.of(context).workoutNotSaved);
    }
    return;
  } finally {
    _starting[services] = false;
  }
  // The user may have gone somewhere else meanwhile.
  if (workoutId == null ||
      !context.mounted ||
      ModalRoute.isCurrentOf(context) == false) {
    return;
  }
  await AppRoute.workout.open<void>(context, argument: workoutId);
}

/// The id of the workout to open, or null if there is none.
Future<String?> _start(BuildContext context, String planId) async {
  final services = context.services;
  final texts = AppLocalizations.of(context);
  final list = await services.exerciseList;
  Future<StartOutcome> start({bool finishRunning = false}) =>
      services.workouts.start(
        planId,
        finishRunning: finishRunning,
        nameOf: (exercise) =>
            list.byKey[exercise.id]?.nameIn(texts.localeName) ??
            exercise.id.replaceAll('_', ' '),
      );
  var outcome = await start();
  if (outcome is AlreadyRunning) {
    final running = (await services.workouts.workout(outcome.workoutId))!
        .workout;
    final isToday = running.started.day == services.now().day;
    if (running.planId != planId || !isToday) {
      if (!context.mounted || ModalRoute.isCurrentOf(context) == false) {
        return null;
      }
      final goOn = await _ask(context, running, isToday: isToday);
      if (goOn == null) return null;
      if (!goOn) outcome = await start(finishRunning: true);
    }
  }
  switch (outcome) {
    case WorkoutStarted(:final workoutId) || AlreadyRunning(:final workoutId):
      return workoutId;
    case NothingToStart():
      if (context.mounted) showNotice(context, texts.workoutPlanEmpty);
      return null;
  }
}

/// True to go on with [running], false to finish it first, null for neither.
Future<bool?> _ask(
  BuildContext context,
  Workout running, {
  required bool isToday,
}) {
  final texts = AppLocalizations.of(context);
  final plan = running.planName ?? texts.tabsTrain;
  return showAppSheet<bool>(
    context,
    title: texts.plansStillTraining,
    children: (context) => [
      FitText(
        isToday
            ? texts.workoutStillRunning(plan)
            : texts.workoutStillRunningSince(
                plan,
                dayWords(
                  context,
                  running.started.day,
                  now: context.services.now(),
                  on: true,
                ),
              ),
        style: context.text.bodyMuted,
      ),
      AppButton.primary(
        texts.plansGoOn,
        onPressed: () => Navigator.pop(context, true),
      ),
      AppButton.secondary(
        texts.plansFinishAndStart,
        onPressed: () => Navigator.pop(context, false),
      ),
    ],
  );
}
