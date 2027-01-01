// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/backup_job.dart';
import '../../app/services.dart';
import '../../data/backup/backups.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_row.dart';
import 'backup_texts.dart';
import 'nextcloud_folder_page.dart';
import 'nextcloud_page.dart';
import 'pick_folder.dart';

/// The places there are, as in picture 6.1.
class PlaceRows extends StatelessWidget {
  const PlaceRows({
    required this.onPick,
    this.cloudSub,
    this.last = true,
    this.toGetBack = false,
    super.key,
  });

  final ValueChanged<BackupPlaceKind> onPick;

  /// Instead of "Your own cloud".
  final String? cloudSub;

  /// False if other rows come below.
  final bool last;

  /// To look for backups, not to keep them there.
  final bool toGetBack;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      children: [
        AppRow(
          title: texts.cloudRow,
          sub: cloudSub ?? texts.cloudRowSub,
          icon: AppIcons.cloud,
          height: 78,
          onTap: () => onPick(BackupPlaceKind.nextcloud),
        ),
        AppRow(
          title: texts.backupFolderRow,
          sub: toGetBack ? texts.backupFolderPickSub : texts.backupFolderSub,
          icon: AppIcons.folder,
          height: 78,
          last: last,
          onTap: () => onPick(BackupPlaceKind.folder),
        ),
      ],
    );
  }
}

/// Asks which place. Null if the user went back.
Future<BackupPlaceKind?> askForPlace(
  BuildContext context, {
  required String title,
  bool toGetBack = false,
}) => showAppSheet<BackupPlaceKind>(
  context,
  title: title,
  children: (context) => [
    PlaceRows(
      toGetBack: toGetBack,
      onPick: (kind) => Navigator.pop(context, kind),
    ),
  ],
);

/// Asks where the backup should go from now on, and goes there. True if it
/// does.
Future<bool> moveBackup(BuildContext context) async {
  final texts = AppLocalizations.of(context);
  final backup = context.services.backup;
  final go = await showAppSheet<Future<bool> Function(BuildContext)>(
    context,
    title: texts.backupWhere,
    children: (context) => [
      Column(
        children: [
          // Signed in there already, so this needs no browser.
          if (backup.isOn &&
              backup.place == BackupPlaceKind.nextcloud &&
              backup.failure != BackupFailure.placeGone)
            AppRow(
              title: texts.cloudFolderRow,
              sub: shownPath(backup.folderThere, isShort: true),
              icon: AppIcons.cloud,
              height: 78,
              onTap: () => Navigator.pop(context, moveInNextcloud),
            ),
          PlaceRows(
            onPick: (kind) => Navigator.pop(
              context,
              (BuildContext context) => switch (kind) {
                BackupPlaceKind.folder => pickBackupFolder(
                  context,
                  turnOn: true,
                ),
                BackupPlaceKind.nextcloud => signInToNextcloud(
                  context,
                  turnOn: true,
                ),
              },
            ),
          ),
        ],
      ),
    ],
  );
  return go != null && context.mounted && await go(context);
}

/// For a place that does not let the app in any more: the same one again. Or
/// for one in a Nextcloud whose folder can't be used: another one there. True
/// if it can go on.
Future<bool> pickPlaceAgain(BuildContext context) =>
    switch (context.services.backup.place) {
      BackupPlaceKind.nextcloud when context.services.backup.needsFolderThere =>
        moveInNextcloud(context),
      BackupPlaceKind.folder => pickBackupFolder(context, turnOn: true),
      BackupPlaceKind.nextcloud => signInToNextcloud(
        context,
        turnOn: true,
        again: true,
      ),
    };
