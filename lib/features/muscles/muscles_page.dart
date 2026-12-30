// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:intl/intl.dart' show toBeginningOfSentenceCase;
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/muscles/current_split.dart';
import '../../domain/model/choices.dart' hide Stored;
import '../../domain/model/records.dart';
import '../../domain/muscles/muscle_balance.dart';
import '../../domain/muscles/planned_sets.dart';
import '../../domain/muscles/set_limits.dart';
import '../../domain/plans/plan_content.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/body_key.dart';
import '../../pictures/body_picture.dart';
import '../../pictures/muscle.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../exercises/exercise_texts.dart';
import '../plans/editor/add_exercises.dart';
import '../plans/list/plan_actions.dart';
import '../workout/parts/workout_texts.dart';
import 'muscle_texts.dart';
import 'often_page.dart';

/// Picture 3.1 (dark: 8.3): what the plans of the current folder train in a
/// week. The choice between "Planned" and "Really trained" comes with M4.3,
/// together with the user's own limits.
class MusclesPage extends StatelessWidget {
  const MusclesPage({super.key});

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) async =>
        services.database.currentSplit(await services.exerciseList),
    onError: (context) => _page(context, [
      Text(
        AppLocalizations.of(context).musclesNotRead,
        style: context.text.bodyMuted,
      ),
    ]),
    builder: (context, split) => _page(context, switch (split) {
      null => const [],
      CurrentSplit(folder: null, :final hasPlans) => [_NoFolder(hasPlans)],
      CurrentSplit(folder: final folder?, plans: []) => [_NoPlan(folder)],
      CurrentSplit(folder: final folder?, :final plans) => _balance(
        context,
        folder,
        plans,
      ),
    }),
  );

  Widget _page(BuildContext context, List<Widget> children) => AppPage(
    title: AppLocalizations.of(context).tabsMuscles,
    back: false,
    // So that the message with "Undo" does not lie on the last lines.
    bottom: [if (hasLargeText(context)) const NoticeRoom()],
    children: children,
  );

  List<Widget> _balance(
    BuildContext context,
    Folder folder,
    List<PlanContent> plans,
  ) {
    final texts = AppLocalizations.of(context);
    final balance = plannedBalance(folder, plans);
    const limits = MuscleLimits();
    final notChecked = balance.notChecked;
    return [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 304),
          child: BodyPicture(marks: balanceMarks(balance, limits)),
        ),
      ),
      BodyKey(
        marks: MuscleMark.trainedKey,
        style: context.text.tab.copyWith(color: context.colors.ink),
      ),
      _Result(balance, limits, plans),
      _Counted(folder, [for (final it in plans) it.plan]),
      if (notChecked.isNotEmpty)
        Text(
          texts.musclesNotChecked(
            notChecked.length,
            [for (final it in notChecked) it.nameIn(texts.localeName)]
                .join(', '),
          ),
          style: context.text.sub,
        ),
    ];
  }
}

/// A box that says one thing, with one button for what to do next.
class _Note extends StatelessWidget {
  const _Note({required this.title, this.text, this.button, this.onPressed});

  final String title;
  final String? text;
  final String? button;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppBox(
    children: [
      FitText(title, style: context.text.boxTitle),
      if (text case final text?) Text(text, style: context.text.bodyMuted),
      if (button case final button?)
        AppButton.primary(button, onPressed: onPressed),
    ],
  );
}

class _NoFolder extends StatelessWidget {
  const _NoFolder(this.hasPlans);

  final bool hasPlans;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return hasPlans
        ? _Note(
            title: texts.musclesNoFolder,
            text: texts.musclesNoFolderText,
            button: texts.homePlans,
            onPressed: () => AppRoute.plans.open<void>(context),
          )
        : _Note(
            title: texts.plansNone,
            text: texts.musclesNoPlanText,
            button: texts.plansNewPlan,
            onPressed: () => AppRoute.newPlan.open<void>(context),
          );
  }
}

class _NoPlan extends StatelessWidget {
  const _NoPlan(this.folder);

  final Folder folder;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return _Note(
      title: texts.musclesFolderEmpty(folder.name),
      text: texts.musclesNoPlanText,
      button: texts.plansAddPlan,
      onPressed: () =>
          AppRoute.newPlan.open<void>(context, argument: folder.id),
    );
  }
}

/// What the picture shows, in words, and how to close a gap.
class _Result extends StatelessWidget {
  const _Result(this.balance, this.limits, this.plans);

  final MuscleBalance balance;
  final MuscleLimits limits;
  final List<PlanContent> plans;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    if (balance.isEmpty) {
      final filled = plans.where((it) => it.exercises.isNotEmpty);
      return filled.isNotEmpty &&
              filled.every((it) => it.plan.timesPerWeek == 0)
          ? _Note(title: texts.musclesNoneTrained, text: texts.musclesAllAtZero)
          : _Note(
              title: texts.musclesNoneTrained,
              text: texts.musclesNoneText,
              button: texts.musclesShowExercises,
              onPressed: () => _showExercises(context, null),
            );
    }
    final missing = balance.withLevel(MuscleLevel.nothing, limits);
    if (missing.isNotEmpty) {
      return _Note(
        title: texts.musclesNotTrained(
          texts.musclesAnd(missing, inSentence: true),
        ),
        text: texts.musclesCloseGap,
        button: texts.musclesShowExercises,
        onPressed: () => _showExercises(context, missing.first),
      );
    }
    final little = balance.withLevel(MuscleLevel.little, limits);
    return _Note(
      title: texts.musclesAllTrained,
      text: little.isEmpty
          ? null
          : texts.musclesOnlyLittle(texts.musclesAnd(little, inSentence: true)),
    );
  }

  /// Every exercise that is chosen there goes into a plan at once, so the plan
  /// has to be known before.
  Future<void> _showExercises(
    BuildContext context,
    TrainedMuscle? muscle,
  ) async {
    final texts = AppLocalizations.of(context);
    final planId = plans.length == 1
        ? plans.single.plan.id
        : await showAppSheet<String>(
            context,
            title: texts.musclesWhichPlan,
            children: (context) => [
              for (final PlanContent(:plan) in plans)
                AppRow(
                  title: plan.name,
                  sub: toBeginningOfSentenceCase(
                    texts.musclesAWeek(texts.musclesTimes(plan.timesPerWeek)),
                    texts.localeName,
                  ),
                  trailing: const SizedBox.shrink(),
                  last: plan == plans.last.plan,
                  onTap: () => Navigator.pop(context, plan.id),
                ),
              AppButton.quiet(
                texts.commonCancel,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          );
    if (planId == null || !context.mounted) return;
    await addExercises(context, planId, muscle: muscle);
  }
}

/// "Counted: each plan twice a week" and the way to change it.
class _Counted extends StatelessWidget {
  const _Counted(this.folder, this.plans);

  final Folder folder;
  final List<Plan> plans;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final text = FitText(
      texts.countedTimes(plans),
      style: context.text.bodyMuted.copyWith(fontWeight: FontWeight.w500),
    );
    final button = Semantics(
      container: true,
      button: true,
      label: texts.musclesChangeSpoken,
      onTap: () => _change(context),
      excludeSemantics: true,
      child: AppButton.quiet(
        texts.musclesChange,
        accent: true,
        wide: false,
        onPressed: () => _change(context),
      ),
    );
    return hasLargeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [text, button],
          )
        : Row(
            spacing: 8,
            children: [
              Expanded(child: text),
              button,
            ],
          );
  }

  void _change(BuildContext context) {
    // An older "Undo" would change the numbers behind the page that shows them.
    removeNotice(context);
    openPlanPage<void>(context, OftenPage(folder, plans)).ignore();
  }
}
