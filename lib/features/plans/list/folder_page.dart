// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/stored.dart';
import '../../../app/theme.dart';
import '../../../data/plans/plan_store.dart';
import '../../../domain/model/records.dart';
import '../../../domain/plans/plan_library.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_box.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_page.dart';
import 'folder_menu_page.dart';
import 'plan_actions.dart';
import 'plan_row.dart';

/// One folder with its plans: N3, provisional.
class FolderPage extends StatefulWidget {
  const FolderPage(this.id, {super.key});

  final String id;

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> {
  String get id => widget.id;
  var _saving = false;

  Future<void> _openMenu(BuildContext context) async {
    final isGone = await openPlanPage<bool>(context, FolderMenuPage(id));
    if (isGone == true && context.mounted) Navigator.pop(context);
  }

  Future<void> _trainNow(BuildContext context, Folder folder) async {
    final text = AppLocalizations.of(context).plansNowTraining(folder.name);
    // A second one would only undo itself.
    if (_saving) return;
    _saving = true;
    final isDone = await changePlansWithUndo(
      context,
      (store) async => (text, await store.trainNow(id)),
    );
    if (isDone && context.mounted && isStillOpen(context)) {
      Navigator.pop(context);
    }
    _saving = false;
  }

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) => PlanStore(services.database).read(),
    onError: plansNotRead,
    builder: _build,
  );

  Widget _build(BuildContext context, PlanLibrary? library) {
    final folder = library?.folder(id);
    if (folder == null) return const AppPage(title: '', children: []);
    final texts = AppLocalizations.of(context);
    final plans = library!.plansIn(id);
    return AppPage(
      title: folder.name,
      actions: [
        AppIconButton(
          AppIcons.more,
          label: texts.plansMoreForFolder,
          onPressed: () => _openMenu(context),
        ),
      ],
      bottom: [
        if (!folder.isCurrent)
          Text(
            texts.plansTrainThisNote,
            textAlign: TextAlign.center,
            style: context.text.sub,
          ),
      ],
      footer: [
        if (folder.isCurrent)
          AppTag(texts.plansTrainingNow, strong: true)
        else
          AppButton.primary(
            texts.plansTrainThis,
            onPressed: () => _trainNow(context, folder),
          ),
        AppButton.secondary(
          texts.plansAddPlan,
          onPressed: () => AppRoute.newPlan.open<void>(context, argument: id),
        ),
      ],
      children: [
        if (plans.isEmpty)
          Text(
            library.archivedFrom(id) > 0
                ? texts.plansFolderArchived
                : texts.plansNoneInFolder,
            style: context.text.bodyMuted,
          ),
        for (final (index, line) in plans.indexed)
          PlanRow(line, icon: AppIcons.train, last: index == plans.length - 1),
      ],
    );
  }
}
