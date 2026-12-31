// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../app/stored.dart';
import '../../../app/theme.dart';
import '../../../data/plans/plan_store.dart';
import '../../../domain/model/records.dart';
import '../../../domain/plans/plan_library.dart';
import '../../../l10n/formats.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_page.dart';
import '../../../widgets/app_row.dart';
import '../../muscles/plan_muscles_page.dart';
import 'plan_actions.dart';

/// The old plans, the one done last first: N7 and N8, provisional.
class ArchivePage extends StatelessWidget {
  const ArchivePage({super.key});

  Future<void> _bringBack(BuildContext context, Plan plan) async {
    final texts = AppLocalizations.of(context);
    await changePlansWithUndo(context, (store) async {
      final (:undo, :folder) = await store.bringBack(plan.id);
      return (
        folder == null
            ? texts.plansBack(plan.name)
            : texts.plansBackIn(plan.name, folder.name),
        undo,
      );
    });
  }

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) => PlanStore(services.database).read(),
    onError: plansNotRead,
    builder: _build,
  );

  Widget _build(BuildContext context, PlanLibrary? library) {
    final texts = AppLocalizations.of(context);
    final plans = library?.archive;
    if (plans == null || plans.isEmpty) {
      return AppPage(
        title: texts.plansArchive,
        children: [
          if (plans != null)
            Text(texts.plansArchiveEmpty, style: context.text.bodyMuted),
        ],
      );
    }
    return AppPage(
      title: texts.plansArchive,
      sub: texts.plansOldPlans(plans.length),
      gap: 0,
      children: [
        Text(texts.plantimeArchive, style: context.text.sub),
        for (final (index, line) in plans.indexed)
          _OldPlan(
            line,
            last: index == plans.length - 1,
            onBringBack: () => _bringBack(context, line.plan),
          ),
        const NoticeRoom(),
      ],
    );
  }
}

class _OldPlan extends StatelessWidget {
  const _OldPlan(this.line, {required this.last, required this.onBringBack});

  final PlanLine line;
  final bool last;
  final VoidCallback onBringBack;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final date = Formats.of(context).dayAndYear(DateTime.parse(line.lastDay));
    return AppRow(
      title: line.plan.name,
      sub: line.lastDone == null
          ? texts.plansNeverDone(date)
          : texts.plansLastDone(date),
      height: 70,
      onTap: () =>
          openPlanPage<void>(context, PlanMusclesPage(line.plan.id)).ignore(),
      last: last,
      value: Semantics(
        label: texts.plansBringBackSpoken(line.plan.name),
        button: true,
        excludeSemantics: true,
        onTap: onBringBack,
        child: AppButton.quiet(
          texts.plansBringBack,
          accent: true,
          wide: false,
          onPressed: onBringBack,
        ),
      ),
    );
  }
}
