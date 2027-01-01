// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/backup_job.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/backup/backups.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/fit_text.dart';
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
    // Android can keep the app for days, and the memory card or the network may
    // be back.
    _phone = AppLifecycleListener(
      onResume: () => unawaited(_backup.comeBack()),
    );
    unawaited(_start());
  }

  Future<void> _start() async {
    final note = _services.restoreNote;
    _services.restoreNote = null;
    await _backup.start(after: note);
    if (!mounted) return;
    if (note != null) return await _tell(note);
    if (_backup.asks) await _ask();
  }

  /// An older state took the place of a lost one, and nobody was asked yet.
  Future<void> _ask() async => _answer(
    await showAppSheet<bool>(
      context,
      title: AppLocalizations.of(context).backupAskTitle,
      icon: AppIcons.warning,
      children: (context) => [
        Text(
          AppLocalizations.of(context).backupAskText,
          style: context.text.body,
        ),
        ..._question(context),
      ],
    ),
  );

  List<Widget> _question(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return [
      FitText(
        texts.backupKeepOn(texts.placeNamed(_backup)),
        style: context.text.body,
      ),
      if (_backup.password == BackupPasswordState.on)
        Text(texts.backupKeepPassword, style: context.text.body),
      AppButton.primary(
        texts.backupKeepOnYes,
        onPressed: () => Navigator.pop(context, true),
      ),
      AppButton.quiet(
        texts.backupNotNow,
        onPressed: () => Navigator.pop(context, false),
      ),
    ];
  }

  Future<void> _answer(bool? turnOn) async {
    if (turnOn ?? false) {
      await _backup.turnOnHere();
    } else if (turnOn == false || !_backup.asks) {
      unawaited(_backup.turnOff());
    }
    // Without an answer it is asked again, and the page says so.
  }

  Future<void> _tell(RestoreNote note) async {
    // Only if the place of the backup was picked for that, or was in use
    // before the database was lost.
    final mayTurnOn =
        note.problem == null &&
        !_backup.isOn &&
        (_backup.asks || note.isFromFolder && await _backup.hasPlace());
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
            FitText(
              texts.whyNotBack(
                problem,
                note.place,
                folder: _backup.nextcloud.placeFolder,
              ),
              style: context.text.body,
            ),
            Text(texts.backupNothingChanged, style: context.text.body),
          ] else
            Text(
              texts.backupBackText(
                texts.backupHolds(note.workouts, note.plans, note.weights),
                backupTime(context, note.made, now: _services.now()),
              ),
              style: context.text.body,
            ),
          if (mayTurnOn)
            ..._question(context)
          else if (note.unusedKey != null) ...[
            Text(texts.backupBackOpen, style: context.text.body),
            AppButton.primary(
              texts.backupBackLock,
              onPressed: () => Navigator.pop(context, true),
            ),
            AppButton.quiet(
              texts.backupBackStayOpen,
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
    if (mayTurnOn) return await _answer(turnOn);
    if (note.unusedKey case final key? when turnOn ?? false) await _lock(key);
  }

  Future<void> _lock(BackupKey key) async {
    var isDone = true;
    try {
      await _backup.usePassword(key);
    } catch (error, trace) {
      reportToConsole(error, trace);
      isDone = false;
    }
    if (!mounted) return;
    final texts = AppLocalizations.of(context);
    showNotice(
      context,
      isDone ? texts.backupKeepPassword : texts.backupPasswordNotKept,
    );
  }

  @override
  void dispose() {
    _phone.dispose();
    _backup.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
