// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';

import '../../../app/services.dart';
import '../../../data/new_id.dart';
import '../../../data/plans/plan_editor.dart';
import '../../exercises/pick_exercise_page.dart';
import '../list/plan_actions.dart';

extension PlanEditorOfApp on BuildContext {
  PlanEditor get planEditor => PlanEditor(services.database, now: services.now);
}

/// Opens the list of exercises. Each choice is in the plan at once, so nothing
/// is lost if the phone rings or Android ends the app before "Done".
Future<void> addExercises(BuildContext context, String planId) async {
  final app = Navigator.of(context).context;
  final editor = context.planEditor;
  // Exercise and its id in the plan, for a choice that is taken back.
  final added = <String, String>{};
  await pickExercises(
    context,
    onChoose: (exercise, {required chosen}) {
      if (chosen) {
        final id = added[exercise.id] = newId();
        changePlans(
          app,
          (_) => editor.addExercise(planId, exercise.id, id: id),
        ).ignore();
      } else if (added.remove(exercise.id) case final id?) {
        changePlans(app, (_) => editor.removeExercise(id)).ignore();
      }
    },
  );
}
