// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/backup/backup_folder.dart';
import '../../widgets/app_messages.dart';

/// Lets the user pick the folder and says why if that did not work. True if
/// one was chosen.
Future<bool> pickBackupFolder(
  BuildContext context, {
  bool turnOn = false,
}) async {
  final choice = await context.services.backup.choose(turnOn: turnOn);
  if (!context.mounted) return choice == FolderChoice.chosen;
  return isFolderChosen(context, choice);
}

bool isFolderChosen(BuildContext context, FolderChoice choice) {
  final texts = AppLocalizations.of(context);
  final problem = switch (choice) {
    FolderChoice.chosen || FolderChoice.cancelled => null,
    FolderChoice.noWindow => texts.backupNoWindow,
    FolderChoice.failed => texts.backupNotAllowed,
  };
  if (problem != null) showNotice(context, problem);
  return choice == FolderChoice.chosen;
}
