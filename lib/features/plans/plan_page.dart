// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/plans/plan_editor.dart';
import '../../domain/plans/plan_content.dart';
import '../../l10n/formats.dart';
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
import '../exercises/exercise_texts.dart';
import 'editor/add_exercises.dart';
import 'editor/start_workout.dart';
import 'list/plan_actions.dart';

/// Picture 1.5.
class PlanPage extends StatefulWidget {
  const PlanPage({super.key});

  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  var _starting = false;

  Future<void> _start(String id) async {
    if (_starting) return;
    _starting = true;
    try {
      await startWorkout(context, id);
    } finally {
      _starting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = AppRoute.argumentOf<String>(context);
    return Stored(
      read: (services) async => (
        await PlanEditor(services.database)
            .read(id, await services.exerciseList),
      ),
      onError: plansNotRead,
      builder: (context, value) => switch (value) {
        (final content?,) => _page(context, content),
        _ => const AppPage(title: '', children: []),
      },
    );
  }

  Widget _page(BuildContext context, PlanContent content) {
    final texts = AppLocalizations.of(context);
    final id = content.plan.id;
    final isEmpty = content.exercises.isEmpty;
    return AppPage(
      title: content.plan.name,
      gap: 10,
      actions: [
        AppIconButton(
          AppIcons.more,
          label: texts.plansMoreForPlan,
          onPressed: () => AppRoute.planMenu.open<void>(context, argument: id),
        ),
      ],
      footer: [
        if (isEmpty)
          Text(
            texts.plansCantStart,
            textAlign: TextAlign.center,
            style: context.text.bodyMuted,
          ),
        AppButton.primary(
          texts.plansStart,
          onPressed: isEmpty ? null : () => _start(id),
        ),
        AppButton.secondary(
          texts.plansChange,
          onPressed: () =>
              AppRoute.changePlan.open<void>(context, argument: id),
        ),
      ],
      children: isEmpty
          ? [
              Text(texts.plansNoExercises, style: context.text.lead),
              AppButton.secondary(
                texts.exercisesPickTitle,
                icon: AppIcons.plus,
                onPressed: () => addExercises(context, id),
              ),
            ]
          : _exercises(context, content),
    );
  }

  List<Widget> _exercises(BuildContext context, PlanContent content) {
    final texts = AppLocalizations.of(context);
    final formats = Formats.of(context);
    final muscles = content.muscles;
    final notOnPicture = muscles.keys.where((it) => !it.isCounted);
    return [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 204),
          child: BodyPicture(marks: marksOf(muscles)),
        ),
      ),
      const BodyKey(marks: MuscleMark.usedKey),
      Column(
        children: [
          for (final (index, it) in content.exercises.indexed)
            AppRow(
              title: it.exercise.nameIn(texts.localeName),
              sub: texts.plansContent(
                texts.commonSets(it.planned.sets),
                texts.effort(it.planned.target),
              ),
              value: AppTag(
                texts.plansRestTag(formats.clock(it.planned.restSeconds)),
              ),
              last: index == content.exercises.length - 1,
              onTap: () => AppRoute.exercise.open<void>(
                context,
                argument: it.exercise.id,
              ),
            ),
        ],
      ),
      if (notOnPicture.isNotEmpty)
        Text(
          texts.exercisesNotOnPicture(texts.muscleList(notOnPicture)),
          style: context.text.sub,
        ),
      if (content.notChecked case final count when count > 0)
        Text(texts.plansNotChecked(count), style: context.text.sub),
    ];
  }
}
