// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/tabs_page.dart';
import '../../app/theme.dart';
import '../../data/plans/plan_store.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/plan_library.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../share/get_from_file.dart';
import 'list/archive_page.dart';
import 'list/folder_page.dart';
import 'list/new_folder_page.dart';
import 'list/plan_actions.dart';
import 'list/plan_row.dart';

/// Picture 1.4, with the question behind the plus from N1 (provisional).
class PlansPage extends StatelessWidget {
  const PlansPage({super.key});

  void _newPlan(BuildContext context) => AppRoute.newPlan.open<void>(context);

  void _newFolder(BuildContext context) =>
      openPlanPage<String>(context, const NewFolderPage());

  Future<void> _add(BuildContext context) async {
    final texts = AppLocalizations.of(context);
    final open = await showAppSheet<void Function(BuildContext)>(
      context,
      title: texts.plansAddTitle,
      children: (context) => [
        AppButton.primary(
          texts.plansNewPlan,
          onPressed: () => Navigator.pop(context, _newPlan),
        ),
        AppButton.secondary(
          texts.plansNewFolder,
          onPressed: () => Navigator.pop(context, _newFolder),
        ),
        AppButton.secondary(
          texts.shareGet,
          onPressed: () => Navigator.pop(context, getPlanFromFile),
        ),
        AppButton.quiet(
          texts.commonCancel,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
    if (open != null && context.mounted) open(context);
  }

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) => PlanStore(services.database).read(),
    onError: plansNotRead,
    builder: (context, library) => Column(
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: _page(context, library),
          ),
        ),
        const AppTabs(chosen: 0),
      ],
    ),
  );

  Widget _page(BuildContext context, PlanLibrary? library) {
    final texts = AppLocalizations.of(context);
    final current = library?.current;
    final withoutFolder = library?.withoutFolder ?? const [];
    final hasPlan =
        withoutFolder.isNotEmpty ||
        current != null && library!.plansIn(current.id).isNotEmpty;
    return AppPage(
      title: texts.plansTitle,
      actions: [
        AppIconButton(
          AppIcons.plus,
          label: texts.plansAdd,
          onPressed: () => _add(context),
        ),
      ],
      bottom: [
        if (hasPlan)
          Text(
            texts.plansHoldNote,
            textAlign: TextAlign.center,
            style: context.text.sub,
          ),
        if (_isTextLarge(context)) const NoticeRoom(),
      ],
      children: [
        if (library != null && library.isEmpty) ...[
          Text(texts.plansNone, style: context.text.lead),
          AppButton.primary(
            texts.plansNewPlan,
            onPressed: () => _newPlan(context),
          ),
          AppButton.secondary(
            texts.shareGet,
            onPressed: () => getPlanFromFile(context),
          ),
        ] else if (library != null) ...[
          if (current != null) _CurrentFolder(current, library),
          for (final folder in library.others)
            AppRow(
              title: folder.name,
              sub:
                  library.plansIn(folder.id).isEmpty &&
                      library.archivedFrom(folder.id) > 0
                  ? texts.plansFolderArchived
                  : texts.commonPlans(library.plansIn(folder.id).length),
              icon: AppIcons.folder,
              height: 68,
              onTap: () => openPlanPage<void>(context, FolderPage(folder.id)),
            ),
          for (final line in withoutFolder) PlanRow(line, icon: AppIcons.train),
          if (library.oldestYear case final year?)
            AppRow(
              title: texts.plansArchive,
              // "The oldest from" this year says nothing.
              sub: year == DateTime.parse(context.services.now().day).year
                  ? texts.plansOldPlans(library.archive.length)
                  : texts.plansOldPlansSince(library.archive.length, '$year'),
              icon: AppIcons.archive,
              height: 68,
              last: true,
              onTap: () => openPlanPage<void>(context, const ArchivePage()),
            ),
        ],
      ],
    );
  }
}

bool _isTextLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 16 * 1.4;

/// The folder marked "Training now" with its plans. Its name opens the folder.
class _CurrentFolder extends StatelessWidget {
  const _CurrentFolder(this.folder, this.library);

  final Folder folder;
  final PlanLibrary library;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final plans = library.plansIn(folder.id);
    final largeText = _isTextLarge(context);
    final tag = AppTag(texts.plansTrainingNow, strong: true);
    return AppBox(
      gap: 0,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      children: [
        MergeSemantics(
          child: Semantics(
            button: true,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: () => openPlanPage<void>(context, FolderPage(folder.id)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppSizes.touch),
                  child: Row(
                    spacing: 12,
                    children: [
                      AppIcon(
                        AppIcons.folder,
                        size: AppSizes.icon,
                        color: context.colors.accent,
                      ),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            FitText(folder.name, style: context.text.boxTitle),
                            if (largeText) tag,
                          ],
                        ),
                      ),
                      if (!largeText) tag,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (plans.isEmpty)
          Text(
            library.archivedFrom(folder.id) > 0
                ? texts.plansFolderArchived
                : texts.plansNoneInFolder,
            style: context.text.bodyMuted,
          ),
        for (final (index, line) in plans.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 4),
            child: PlanRow(line, height: 54, last: index == plans.length - 1),
          ),
      ],
    );
  }
}
