// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';

import '../../../app/routes.dart';
import '../../../app/services.dart';
import '../../../data/workouts/workout_service.dart';
import '../../../domain/model/records.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_messages.dart';
import '../list/plan_actions.dart';

/// Starts a workout with this plan and opens it. If another workout is still
/// running, the user can go on with that one instead.
Future<void> startWorkout(BuildContext context, String planId) async {
  final texts = AppLocalizations.of(context);
  final services = context.services;
  StartOutcome? outcome;
  await changePlans(context, (_) async {
    final list = await services.exerciseList;
    String nameOf(Exercise exercise) =>
        list.byKey[exercise.id]?.nameIn(texts.localeName) ??
        exercise.id.replaceAll('_', ' ');
    outcome = await WorkoutService(services.database)
        .start(planId, nameOf: nameOf);
  });
  if (!context.mounted) return;
  switch (outcome) {
    case WorkoutStarted(:final workoutId):
      await AppRoute.workout.open<void>(context, argument: workoutId);
    case AlreadyRunning(:final workoutId):
      final goOn = await askFirst(
        context,
        title: texts.plansStillTraining,
        text: texts.plansStillTrainingText,
        yes: texts.plansGoOn,
      );
      if (goOn && context.mounted) {
        await AppRoute.workout.open<void>(context, argument: workoutId);
      }
    case NothingToStart() || null:
      return;
  }
}
