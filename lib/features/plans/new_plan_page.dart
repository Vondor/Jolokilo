// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../domain/plans/starter_plans.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import 'editor/add_exercises.dart';
import 'list/plan_actions.dart';

/// Picture 1.2. `AppRoute.argumentOf<String?>(context)` is the id of the folder
/// the plan goes into, or null if the user came from the list or the first
/// start. After starter plans it goes back to where it was opened.
class NewPlanPage extends StatefulWidget {
  const NewPlanPage({super.key});

  @override
  State<NewPlanPage> createState() => _NewPlanPageState();
}

class _NewPlanPageState extends State<NewPlanPage> {
  var _busy = false;

  /// A second tap must not make the plans twice.
  Future<void> _once(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _addStarter(StarterChoice choice) async {
    final texts = AppLocalizations.of(context);
    final folderId = AppRoute.argumentOf<String?>(context);
    final isDone = await changePlansWithUndo(context, (store) async {
      final (:undo, :folder, :current) = await store.addStarterPlans(
        choice,
        folderId: folderId,
        folderName: _name(texts, choice),
        nameOf: (plan) => _planName(texts, plan),
      );
      final text = current
          ? texts.plansNowTraining(folder)
          : texts.plansAddedTo(choice.plans.length, folder);
      return (text, undo);
    });
    if (isDone && mounted && isStillOpen(context)) Navigator.pop(context);
  }

  /// The plan is there before the first exercise is chosen.
  Future<void> _addEmpty() async {
    final name = AppLocalizations.of(context).plansMyPlan;
    final folderId = AppRoute.argumentOf<String?>(context);
    final navigator = Navigator.of(context);
    String? id;
    await changePlans(
      context,
      (store) async => id = await store.addPlan(name, folderId: folderId),
    );
    if (id == null || !mounted || !isStillOpen(context)) return;
    navigator
      ..pushReplacementNamed<void, void>(
        AppRoute.plan.name,
        arguments: id,
      ).ignore()
      ..pushNamed<void>(AppRoute.changePlan.name, arguments: id).ignore();
    await addExercises(navigator.context, id!);
  }

  static String _name(AppLocalizations texts, StarterChoice choice) =>
      switch (choice) {
        StarterChoice.fullBody => texts.plansFullBody,
        StarterChoice.upperLower => texts.plansUpperLower,
        StarterChoice.pushPullLegs => texts.plansPushPullLegs,
      };

  static String _planName(AppLocalizations texts, StarterPlan plan) =>
      switch (plan) {
        StarterPlan.fullBody => texts.plansFullBody,
        StarterPlan.upperBody => texts.plansUpperBody,
        StarterPlan.lowerBody => texts.plansLowerBody,
        StarterPlan.push => texts.plansPush,
        StarterPlan.pull => texts.plansPull,
        StarterPlan.legs => texts.plansLegs,
      };

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: texts.plansNewPlan,
      bottom: [
        Text(
          texts.plansChangeLater,
          textAlign: TextAlign.center,
          style: context.text.bodyMuted,
        ),
      ],
      children: [
        Text(texts.plansHowToStart, style: context.text.lead),
        AppRow(
          title: texts.plansEmpty,
          sub: texts.plansEmptyNote,
          icon: AppIcons.plus,
          height: 78,
          onTap: () => _once(_addEmpty),
        ),
        for (final choice in StarterChoice.values)
          AppRow(
            title: _name(texts, choice),
            sub: choice == StarterChoice.fullBody
                ? texts.plansFullBodyNote
                : texts.commonPlans(choice.plans.length),
            icon: AppIcons.body,
            height: 78,
            last: choice == StarterChoice.values.last,
            onTap: () => _once(() => _addStarter(choice)),
          ),
      ],
    );
  }
}
