// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/tabs_page.dart';
import '../../app/theme.dart';
import '../../data/progress/test_store.dart';
import '../../domain/workout/workout_view.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/body_key.dart';
import '../../pictures/body_picture.dart';
import '../../pictures/muscle.dart';
import '../../pictures/trained_marks.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../exercises/exercise_texts.dart';
import '../progress/question_box.dart';
import 'change_set_page.dart';
import 'parts/workout_texts.dart';

/// Picture 2.7.
class WorkoutDonePage extends StatefulWidget {
  const WorkoutDonePage({super.key});

  @override
  State<WorkoutDonePage> createState() => _WorkoutDonePageState();
}

class _WorkoutDonePageState extends State<WorkoutDonePage> {
  /// The one question of this workout. Once it is answered no other follows.
  WorkoutQuestion? _asked;

  @override
  Widget build(BuildContext context) {
    final id = AppRoute.argumentOf<String>(context);
    return Stored(
      read: (services) async {
        final question = await questionAfter(services, id);
        _asked ??= question;
        return (
          view: (await services.workouts.workout(id))!,
          question:
              (question?.kind, question?.exercise.exercise.id) ==
                  (_asked?.kind, _asked?.exercise.exercise.id)
              ? question
              : null,
        );
      },
      onError: workoutCantLoad,
      builder: (context, done) => done == null
          ? const AppPage(title: '', children: [])
          : _page(context, done.view, done.question),
    );
  }

  Widget _page(
    BuildContext context,
    WorkoutView view,
    WorkoutQuestion? question,
  ) {
    final texts = AppLocalizations.of(context);
    void close() => TabsPage.show(context, 0);
    final minutes = view.minutes(context.services.now().utc);
    final better = [...view.exercises.where((it) => it.isBetter)];
    final boxes = [
      if (minutes != null) _Number(minutes, texts.workoutMinutesLabel(minutes)),
      _Number(view.setsDone, texts.workoutSetsLabel(view.setsDone)),
      // Nothing to compare the first time.
      if (view.exercises.any((it) => it.setsDone > 0 && it.lastTime != null))
        _Number(view.betterThanLastTime, texts.workoutBetterLabel),
    ];
    return AppPage(
      title: texts.workoutDoneTitle(view.workout.planName ?? texts.tabsTrain),
      back: false,
      actions: [
        AppIconButton(
          AppIcons.close,
          label: texts.commonDone,
          onPressed: close,
        ),
      ],
      footer: [AppButton.primary(texts.commonDone, onPressed: close)],
      children: [
        if (hasLargeText(context))
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: boxes,
          )
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [for (final box in boxes) Expanded(child: box)],
            ),
          ),
        if (question != null) QuestionBox(question),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 250),
            child: BodyPicture(marks: marksOf(view.muscles)),
          ),
        ),
        const BodyKey(marks: MuscleMark.usedKey),
        Column(
          children: [
            for (final (index, it) in better.indexed)
              AppRow(
                title: it.exercise.exerciseName,
                sub: texts.workoutBetterSet(
                  texts.effort(it.betterSet!.set.done),
                  texts.effort(it.betterSet!.lastTime!.done),
                ),
                trailing: AppIcon(AppIcons.check, color: context.colors.accent),
                last: index == better.length - 1,
                onTap: () => correctSet(context, it, it.betterSet!),
              ),
          ],
        ),
      ],
    );
  }
}

/// What a page shows when a workout can't be read.
Widget workoutCantLoad(BuildContext context) {
  final texts = AppLocalizations.of(context);
  return AppPage(
    title: texts.workoutCantLoad,
    children: [FitText(texts.workoutCantLoadText, style: context.text.lead)],
  );
}

class _Number extends StatelessWidget {
  const _Number(this.number, this.label);

  final int number;
  final String label;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: AppBox(
      gap: 2,
      padding: const EdgeInsets.all(14),
      children: [
        Text('$number', style: context.text.tabTitle),
        Text(label, style: context.text.value),
      ],
    ),
  );
}
