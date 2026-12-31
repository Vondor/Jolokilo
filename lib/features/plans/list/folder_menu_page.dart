// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../app/stored.dart';
import '../../../app/theme.dart';
import '../../../data/plans/plan_store.dart';
import '../../../domain/model/records.dart';
import '../../../domain/plans/plan_library.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_page.dart';
import '../../../widgets/app_row.dart';
import '../../share/share_page.dart';
import 'name_page.dart';
import 'plan_actions.dart';

/// N4, provisional. Closes with true if the folder is in the bin.
class FolderMenuPage extends StatefulWidget {
  const FolderMenuPage(this.id, {super.key});

  final String id;

  @override
  State<FolderMenuPage> createState() => _FolderMenuPageState();
}

class _FolderMenuPageState extends State<FolderMenuPage> {
  var _busy = false;

  Future<void> _rename(Folder folder) {
    final texts = AppLocalizations.of(context);
    return openPlanPage<void>(
      context,
      NamePage(
        title: texts.plansRenameFolder,
        button: texts.commonSave,
        name: folder.name,
        onSave: (context, name) async {
          final isDone = await changePlans(
            context,
            (store) => store.renameFolder(folder.id, name),
          );
          if (isDone && context.mounted) Navigator.pop(context);
        },
      ),
    );
  }

  Future<void> _moveToBin(Folder folder) async {
    if (_busy) return;
    _busy = true;
    final text = AppLocalizations.of(context).plansInBin(folder.name);
    final isDone = await changePlansWithUndo(
      context,
      (store) async => (text, await store.binFolder(folder.id)),
    );
    _busy = false;
    if (isDone && mounted && isStillOpen(context)) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) => PlanStore(services.database).read(),
    onError: plansNotRead,
    builder: _build,
  );

  Widget _build(BuildContext context, PlanLibrary? library) {
    final folder = library?.folder(widget.id);
    if (folder == null) return const AppPage(title: '', children: []);
    final texts = AppLocalizations.of(context);
    final others = library!.others;
    final place = others.indexOf(folder);
    final plans = library.plansIn(folder.id).length;
    return AppPage(
      title: folder.name,
      gap: 6,
      bottom: [
        AppButton.secondary(
          texts.plansToBin,
          danger: true,
          icon: AppIcons.bin,
          onPressed: () => _moveToBin(folder),
        ),
        Text(
          [
            plans == 0 ? texts.plansBinNote : texts.plansBinNoteFolder(plans),
            if (library.archivedFrom(folder.id) > 0) texts.plansBinNoteArchive,
            texts.plansBinNoteWorkouts,
          ].join(' '),
          textAlign: TextAlign.center,
          style: context.text.sub,
        ),
      ],
      children: [
        AppRow(
          title: texts.plansRename,
          trailing: const SizedBox.shrink(),
          onTap: () => _rename(folder),
        ),
        AppRow(
          title: texts.shareRow,
          sub: texts.shareRowNote,
          trailing: const SizedBox.shrink(),
          last: folder.isCurrent || others.length < 2,
          onTap: () => openPlanPage<void>(context, SharePage.folder(folder.id)),
        ),
        // The current folder always stands on top.
        if (!folder.isCurrent && others.length > 1)
          Semantics(
            liveRegion: true,
            container: true,
            child: AppRow(
              title: texts.plansPlace,
              sub: texts.plansPlaceOf(place + 1, others.length),
              height: 68,
              last: true,
              value: _UpAndDown(
                up: place == 0
                    ? null
                    : () => changePlans(
                        context,
                        (store) => store.moveFolder(folder.id, up: true),
                      ),
                down: place == others.length - 1
                    ? null
                    : () => changePlans(
                        context,
                        (store) => store.moveFolder(folder.id, up: false),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Null switches a button off.
class _UpAndDown extends StatelessWidget {
  const _UpAndDown({required this.up, required this.down});

  final VoidCallback? up;
  final VoidCallback? down;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, onPressed) in [
          (texts.plansUp, up),
          (texts.plansDown, down),
        ])
          TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              backgroundColor: context.colors.soft,
              disabledBackgroundColor: context.colors.soft,
              foregroundColor: context.colors.ink,
              disabledForegroundColor: context.colors.muted,
              textStyle: context.text.buttonQuiet,
              minimumSize: const Size(AppSizes.touch, AppSizes.touch),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.standard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSizes.fieldRadius),
              ),
            ),
            child: Text(label),
          ),
      ],
    );
  }
}
