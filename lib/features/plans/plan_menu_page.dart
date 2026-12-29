// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/plans/plan_store.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/plan_library.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import 'list/name_page.dart';
import 'list/plan_actions.dart';

/// Picture 1.6. After copying, archiving and deleting it also closes the page
/// of the plan and leads back to the list.
class PlanMenuPage extends StatefulWidget {
  const PlanMenuPage({super.key});

  @override
  State<PlanMenuPage> createState() => _PlanMenuPageState();
}

class _PlanMenuPageState extends State<PlanMenuPage> {
  var _busy = false;

  /// A second tap while something is stored does nothing.
  Future<void> _once(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _rename(Plan plan) {
    final texts = AppLocalizations.of(context);
    return openPlanPage<void>(
      context,
      NamePage(
        title: texts.plansRenamePlan,
        button: texts.commonSave,
        name: plan.name,
        onSave: (context, name) async {
          final isDone = await changePlans(
            context,
            (store) => store.renamePlan(plan.id, name),
          );
          if (isDone && context.mounted) Navigator.pop(context);
        },
      ),
    );
  }

  Future<void> _move(PlanLine line) async {
    if (await movePlan(context, line) && mounted && isStillOpen(context)) {
      Navigator.pop(context);
    }
  }

  /// Does [change], says so with the text and the way back it gives, and
  /// returns to the list.
  Future<void> _andLeave(
    Future<(String, Undo)> Function(PlanStore store) change,
  ) async {
    if (await changePlansWithUndo(context, change) &&
        mounted &&
        isStillOpen(context)) {
      leavePlan(context);
    }
  }

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) => PlanStore(services.database).read(),
    onError: plansNotRead,
    builder: _build,
  );

  Widget _build(BuildContext context, PlanLibrary? library) {
    final line = library?.plan(AppRoute.argumentOf<String>(context));
    if (line == null) return const AppPage(title: '', children: []);
    final texts = AppLocalizations.of(context);
    final plan = line.plan;
    AppRow row(
      String title,
      Future<void> Function() action, {
      String? sub,
      bool last = false,
    }) => AppRow(
      title: title,
      sub: sub,
      trailing: const SizedBox.shrink(),
      last: last,
      onTap: () => _once(action),
    );
    return AppPage(
      title: plan.name,
      gap: 6,
      bottom: [
        Text(
          texts.plansKeptApart,
          textAlign: TextAlign.center,
          style: context.text.sub,
        ),
        AppButton.secondary(
          texts.plansToBin,
          danger: true,
          icon: AppIcons.bin,
          onPressed: () => _once(
            () => _andLeave(
              (store) async =>
                  (texts.plansInBin(plan.name), await store.binPlan(plan.id)),
            ),
          ),
        ),
        Text(
          '${texts.plansBinNote} ${texts.plansBinNoteWorkouts}',
          textAlign: TextAlign.center,
          style: context.text.sub,
        ),
      ],
      children: [
        row(texts.plansRename, () => _rename(plan)),
        row(
          texts.plansCopy,
          () => _andLeave((store) async {
            final (:undo, :name) = await store.copyPlan(
              plan.id,
              nameOf: texts.plansCopyName,
            );
            return (texts.plansCopied(name), undo);
          }),
        ),
        row(texts.plansMove, () => _move(line)),
        row(
          texts.plansToArchive,
          () => _andLeave(
            (store) async => (
              texts.plansArchived(plan.name),
              await store.archivePlan(plan.id),
            ),
          ),
          sub: texts.plansToArchiveNote,
          last: true,
        ),
      ],
    );
  }
}
