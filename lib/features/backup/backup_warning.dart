// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/theme.dart';
import '../../data/backup/backups.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/tap_guard.dart';
import 'backup_texts.dart';
import 'pick_folder.dart';

/// The box on the first page after a week without a backup (6.5), and at once
/// if the database turned out to be damaged.
class BackupWarning extends StatefulWidget {
  const BackupWarning({super.key});

  static bool isNeeded(BuildContext context) {
    final backup = context.services.backup;
    return backup.isDatabaseDamaged || backup.daysWithout != null;
  }

  @override
  State<BackupWarning> createState() => _BackupWarningState();
}

class _BackupWarningState extends State<BackupWarning> {
  @override
  void initState() {
    super.initState();
    // It comes by itself, and its buttons stand where others just were.
    TapGuard.of(context)?.changed(alsoLater: false);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final backup = context.services.backup;
    final isDamaged = backup.isDatabaseDamaged;
    final isRunning = backup.isRunning;
    // What does not help comes second, or not at all.
    final isGone = backup.failure == BackupFailure.placeGone;
    final again = isRunning ? texts.backupRunning : texts.backupTryAgain;
    void tryAgain() => unawaited(backup.backUp());
    void pick() => unawaited(pickBackupFolder(context));
    return Semantics(
      container: true,
      child: AppBox(
        gap: 10,
        children: [
          WarningTitle(
            isDamaged
                ? texts.backupDamagedHereTitle
                : texts.backupDaysWithout(backup.daysWithout ?? 7),
          ),
          Text(
            texts.whyNotBackedUp(backup.failure, backup.folderName),
            style: context.text.body.copyWith(fontSize: 17),
          ),
          if (!isDamaged) ...[
            if (isGone) ...[
              AppButton.primary(texts.backupPickAgain, onPressed: pick),
              AppButton.secondary(
                again,
                onPressed: isRunning ? null : tryAgain,
              ),
            ] else ...[
              AppButton.primary(again, onPressed: isRunning ? null : tryAgain),
              AppButton.secondary(texts.backupPickOther, onPressed: pick),
            ],
          ],
        ],
      ),
    );
  }
}

/// A title beside the warning sign, inside a box.
class WarningTitle extends StatelessWidget {
  const WarningTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      AppIcon(AppIcons.warning, size: 28, color: context.colors.warning),
      Expanded(
        child: Semantics(
          header: true,
          child: FitText(text, style: context.text.boxTitle),
        ),
      ),
    ],
  );
}
