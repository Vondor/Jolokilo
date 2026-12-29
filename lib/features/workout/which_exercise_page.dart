// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../domain/workout/workout_view.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../exercises/pick_exercise_page.dart';

/// N12: every exercise of the workout in any order, and any other one. Gives
/// the id of the chosen exercise in the workout, or null if the user went
/// back.
class WhichExercisePage extends StatefulWidget {
  const WhichExercisePage(this.view, {super.key});

  final WorkoutView view;

  static Future<String?> open(BuildContext context, WorkoutView view) =>
      Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => WhichExercisePage(view)),
      );

  @override
  State<WhichExercisePage> createState() => _WhichExercisePageState();
}

class _WhichExercisePageState extends State<WhichExercisePage> {
  var _busy = false;

  /// "Another exercise instead": any one from the list.
  Future<void> _addOther() async {
    if (_busy) return;
    _busy = true;
    final texts = AppLocalizations.of(context);
    try {
      final picked = await pickExercise(context, title: texts.workoutWhich);
      if (picked == null || !mounted) return;
      final id = await context.services.workouts.addExercise(
        widget.view.workout.id,
        picked.id,
        nameOf: (_) => picked.nameIn(texts.localeName),
      );
      // The user may have gone back meanwhile.
      if (mounted && ModalRoute.isCurrentOf(context) != false) {
        Navigator.pop(context, id);
      }
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) showNotice(context, texts.workoutNotSaved);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final view = widget.view;
    final open = view.open!;
    final next = view.after(open);
    return AppPage(
      title: texts.workoutWhich,
      sub: view.workout.planName,
      gap: 0,
      footer: [
        FitText(
          texts.workoutAnyOrder,
          textAlign: TextAlign.center,
          style: context.text.sub,
        ),
        if (next != null)
          AppButton.primary(
            texts.workoutNext(next.exercise.exerciseName),
            size: AppButtonSize.huge,
            onPressed: () => Navigator.pop(context, next.exercise.id),
          ),
      ],
      children: [
        for (final it in view.exercises)
          AppRow(
            title: it.exercise.exerciseName,
            sub: switch (it.setsPlanned) {
              null => texts.workoutSetsDoneExtra(it.setsDone),
              final planned when it.setsDone == 0 => texts.commonSets(planned),
              final planned => texts.workoutSetsDone(it.setsDone, planned),
            },
            value: identical(it, open)
                ? AppTag(texts.workoutHere, strong: true)
                : null,
            trailing: it.isDone && !identical(it, open)
                ? AppIcon(AppIcons.check, color: context.colors.accent)
                : null,
            onTap: () => Navigator.pop(context, it.exercise.id),
          ),
        AppRow(
          title: texts.workoutNotInPlan,
          icon: AppIcons.plus,
          last: true,
          onTap: _addOther,
        ),
      ],
    );
  }
}
