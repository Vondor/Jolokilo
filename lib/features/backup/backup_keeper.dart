// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/backup_job.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../domain/model/moment.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import 'backup_texts.dart';

/// Keeps the backup going for as long as the app is open: no page that ends a
/// workout has to do anything for it. After getting a backup back it says how
/// that went.
class BackupKeeper extends StatefulWidget {
  const BackupKeeper({required this.child, super.key});

  final Widget child;

  @override
  State<BackupKeeper> createState() => _BackupKeeperState();
}

class _BackupKeeperState extends State<BackupKeeper> {
  late final AppServices _services = context.services;
  late final BackupJob _backup = _services.backup;
  late final AppLifecycleListener _phone;

  @override
  void initState() {
    super.initState();
    // Android can keep the app for days, and the memory card may be back.
    _phone = AppLifecycleListener(onResume: () => unawaited(_backup.look()));
    unawaited(_start());
  }

  Future<void> _start() async {
    final note = _services.restoreNote;
    _services.restoreNote = null;
    await _backup.start(after: note);
    if (note == null || !mounted) return;
    await _tell(note);
  }

  Future<void> _tell(RestoreNote note) async {
    // Only if the folder with the backup was picked for that.
    final mayTurnOn =
        note.problem == null &&
        note.isFromFolder &&
        !_backup.isOn &&
        await _backup.hasFolder();
    if (!mounted) return;
    final turnOn = await showAppSheet<bool>(
      context,
      title: note.problem == null
          ? AppLocalizations.of(context).backupBackTitle
          : AppLocalizations.of(context).backupNotUsed,
      icon: note.problem == null ? AppIcons.check : AppIcons.warning,
      children: (context) {
        final texts = AppLocalizations.of(context);
        return [
          if (note.problem case final problem?) ...[
            Text(texts.whyNotBack(problem), style: context.text.body),
            Text(texts.backupNothingChanged, style: context.text.body),
          ] else
            Text(
              texts.backupBackText(
                texts.backupHolds(note.workouts, note.plans),
                backupTime(context, note.made, now: Moment.now()),
              ),
              style: context.text.body,
            ),
          if (mayTurnOn) ...[
            Text(
              texts.backupKeepOn(texts.folderNamed(_backup.folderName)),
              style: context.text.body,
            ),
            AppButton.primary(
              texts.backupKeepOnYes,
              onPressed: () => Navigator.pop(context, true),
            ),
            AppButton.quiet(
              texts.backupNotNow,
              onPressed: () => Navigator.pop(context, false),
            ),
          ] else
            AppButton.primary(
              texts.commonDone,
              onPressed: () => Navigator.pop(context, false),
            ),
        ];
      },
    );
    if (!mayTurnOn) return;
    if (turnOn ?? false) {
      await _backup.turnOnHere();
    } else {
      await _backup.forgetFolder();
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    _backup.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
