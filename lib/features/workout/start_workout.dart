// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../data/workouts/workout_service.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_messages.dart';

/// "Start workout": starts this plan and opens the workout. If another one is
/// not finished, that one is opened instead and a message says why. The
/// future ends when the user is back.
Future<void> startWorkout(BuildContext context, String planId) async {
  final services = context.services;
  final texts = AppLocalizations.of(context);
  String? message;
  String workoutId;
  try {
    final list = await services.exerciseList;
    Future<StartOutcome> start() => services.workouts.start(
      planId,
      nameOf: (exercise) =>
          list.byKey[exercise.id]?.nameIn(texts.localeName) ??
          exercise.id.replaceAll('_', ' '),
    );
    var outcome = await start();
    if (outcome is AlreadyRunning) {
      final running = await services.workouts.running();
      if (running != null && running.workout.planId != planId) {
        if (running.isEmpty) {
          // Opened by mistake and never used: nothing to finish first.
          await services.workouts.finish(running.workout.id);
          outcome = await start();
        } else {
          message = texts.workoutStillRunning(running.workout.planName ?? '');
        }
      }
    }
    switch (outcome) {
      case WorkoutStarted(workoutId: final id):
      case AlreadyRunning(workoutId: final id):
        workoutId = id;
      case NothingToStart():
        if (context.mounted) showNotice(context, texts.workoutPlanEmpty);
        return;
    }
  } catch (error, trace) {
    reportToConsole(error, trace);
    if (context.mounted) showNotice(context, texts.workoutNotSaved);
    return;
  }
  // A second quick tap must not open the workout twice.
  if (!context.mounted || ModalRoute.isCurrentOf(context) == false) return;
  final closed = AppRoute.workout.open<void>(context, argument: workoutId);
  if (message != null) showNotice(context, message);
  await closed;
}
