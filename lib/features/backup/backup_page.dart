// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/backup_job.dart';
import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../data/backup/backups.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/tap_guard.dart';
import 'backup_texts.dart';
import 'backup_warning.dart';
import 'pick_folder.dart';

/// Pictures 6.1 while the backup is off, and 6.2 while it is on. Google Drive,
/// Nextcloud get their rows with M3.4 and M3.5.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  late final BackupJob _backup = context.services.backup;
  late bool _wasOn;

  @override
  void initState() {
    super.initState();
    _wasOn = _backup.isOn;
    _backup.addListener(_change);
    unawaited(_backup.countThem());
  }

  /// All rows change their place and meaning.
  void _change() {
    if (_wasOn == _backup.isOn) return;
    _wasOn = _backup.isOn;
    // Perhaps the page was there before anybody knew.
    if (_wasOn) unawaited(_backup.countThem());
    if (mounted) TapGuard.of(context)?.changed();
  }

  @override
  void dispose() {
    _backup.removeListener(_change);
    super.dispose();
  }

  Future<void> _turnOff() async {
    final texts = AppLocalizations.of(context);
    final yes = await askFirst(
      context,
      title: texts.backupTurnOffTitle,
      text: texts.backupTurnOffText,
      yes: texts.backupTurnOff,
      no: texts.backupKeepIt,
      danger: true,
    );
    if (yes) await _backup.turnOff();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _backup,
    builder: (context, _) => switch (_backup) {
      BackupJob(isRead: false) => AppPage(
        title: AppLocalizations.of(context).backupTitle,
        children: const [],
      ),
      BackupJob(isOn: true) => _on(context),
      _ => _off(context),
    },
  );

  Widget _off(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: texts.backupTitle,
      bottom: [
        _Note(AppIcons.lock, texts.backupOnlyThere),
        if (_backup.password == BackupPasswordState.off)
          _Note(AppIcons.info, texts.backupNoPassword)
        else
          _Note(AppIcons.info, texts.backupHasPassword),
      ],
      children: [
        if (_backup.asks)
          AppBox(
            gap: 10,
            children: [
              WarningTitle(texts.backupAskTitle),
              Text(texts.backupAskText, style: context.text.body),
              Text(
                texts.backupKeepOn(texts.folderNamed(_backup.folderName)),
                style: context.text.body,
              ),
              AppButton.primary(
                texts.backupKeepOnYes,
                onPressed: () => unawaited(_backup.turnOnHere()),
              ),
            ],
          ),
        Semantics(
          header: true,
          child: FitText(texts.backupHeadline, style: context.text.headline),
        ),
        Text(texts.backupWhere, style: context.text.lead),
        Column(
          children: [
            AppRow(
              title: texts.backupFolderRow,
              sub: texts.backupFolderSub,
              icon: AppIcons.folder,
              height: 78,
              onTap: () => unawaited(pickBackupFolder(context, turnOn: true)),
            ),
            AppRow(
              title: texts.backupGetBack,
              sub: texts.backupGetBackSub,
              icon: AppIcons.archive,
              height: 78,
              last: true,
              onTap: () => AppRoute.restore.open<void>(context),
            ),
          ],
        ),
        Text(texts.backupHowTo, style: context.text.bodyMuted),
      ],
    );
  }

  Widget _on(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final folder = texts.folderNamed(_backup.folderName);
    final isGone = _backup.failure == BackupFailure.placeGone;
    final now = AppButton.secondary(
      _backup.isRunning ? texts.backupRunning : texts.backupNow,
      onPressed: _backup.isRunning ? null : () => unawaited(_backup.backUp()),
    );
    return AppPage(
      title: texts.backupTitle,
      bottom: [
        _Note(
          AppIcons.info,
          _backup.password == BackupPasswordState.off
              ? texts.backupNoPasswordHere
              : texts.backupHasPasswordHere,
        ),
      ],
      footer: [
        if (isGone && !_backup.isRunning)
          AppButton.primary(
            texts.backupPickAgain,
            onPressed: () => unawaited(pickBackupFolder(context, turnOn: true)),
          ),
        if (_backup.needsPassword && !_backup.isRunning)
          AppButton.primary(
            texts.backupPasswordEnter,
            onPressed: () => AppRoute.backupPassword.open<void>(context),
          ),
        if (!_backup.isDatabaseDamaged) now,
      ],
      children: [
        _State(_backup),
        Text(
          texts.backupRuns(Backups.kept),
          style: context.text.bodyMuted.copyWith(fontSize: 17),
        ),
        Column(
          children: [
            AppRow(
              title: texts.backupPassword,
              sub: switch (_backup.password) {
                BackupPasswordState.off => texts.backupPasswordOff,
                BackupPasswordState.on => texts.backupPasswordOn,
                BackupPasswordState.gone => texts.backupPasswordEnter,
              },
              onTap: () => AppRoute.backupPassword.open<void>(context),
            ),
            AppRow(
              title: texts.backupGetBack,
              sub: switch (_backup.count) {
                null => null,
                final count => texts.backupCount(count),
              },
              onTap: () => AppRoute.restore.open<void>(context),
            ),
            AppRow(
              title: texts.backupMove,
              sub: texts.backupMoveSub(folder),
              onTap: () => unawaited(pickBackupFolder(context, turnOn: true)),
            ),
            AppRow(
              title: texts.backupTurnOff,
              sub: texts.backupTurnOffSub,
              trailing: const SizedBox.shrink(),
              last: true,
              onTap: () => unawaited(_turnOff()),
            ),
          ],
        ),
      ],
    );
  }
}

/// How the last backup went.
class _State extends StatelessWidget {
  const _State(this.backup);

  final BackupJob backup;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final now = context.services.now();
    final good = backup.lastGood;
    final folder = texts.folderNamed(backup.folderName);
    final lastGood = good == null
        ? texts.backupNoneYet
        : texts.backupLastGood(backupTime(context, good.when, now: now));
    final Widget box;
    if (backup.isRunning) {
      box = AppBox.strong(
        gap: 2,
        builder: (context) => [
          FitText(texts.backupRunning, style: context.text.headline),
          Text(texts.backupRunningText, style: context.text.body),
        ],
      );
    } else if (!backup.hasFailed && good != null && backup.isWaiting) {
      box = AppBox(
        children: [
          Semantics(
            header: true,
            child: FitText(texts.backupNotAll, style: context.text.boxTitle),
          ),
          Text(texts.backupNotAllText, style: context.text.body),
          Text(lastGood, style: context.text.label),
        ],
      );
    } else if (!backup.hasFailed && good != null) {
      box = AppBox.strong(
        builder: (context) => [
          Row(
            spacing: 14,
            children: [
              const AppIcon(AppIcons.check, size: 34),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitText(texts.backupDone, style: context.text.headline),
                    Text(
                      '${backupTime(context, good.when, now: now)}\n$folder',
                      style: context.text.body,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    } else {
      box = AppBox(
        children: [
          WarningTitle(
            backup.isDatabaseDamaged
                ? texts.backupDamagedHereTitle
                : texts.backupNotDone,
          ),
          Text(
            texts.whyNotBackedUp(backup.failure, backup.folderName),
            style: context.text.body,
          ),
          Text(lastGood, style: context.text.label),
        ],
      );
    }
    return Semantics(container: true, liveRegion: true, child: box);
  }
}

class _Note extends StatelessWidget {
  const _Note(this.icon, this.text);

  final AppIcons icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      AppIcon(icon, color: context.colors.muted),
      Expanded(child: Text(text, style: context.text.bodyMuted)),
    ],
  );
}

/// The row under "More" (7.1).
class BackupRow extends StatelessWidget {
  const BackupRow({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final backup = context.services.backup;
    return ListenableBuilder(
      listenable: backup,
      builder: (context, _) => AppRow(
        title: texts.backupTitle,
        sub: switch (backup) {
          BackupJob(isRead: false) => null,
          BackupJob(isOn: false) => texts.backupOff,
          BackupJob(isRunning: true) => texts.backupRunning,
          BackupJob(hasFailed: false, isWaiting: true, lastGood: _?) =>
            texts.backupNotAll,
          BackupJob(hasFailed: false, :final lastGood?) => backupTime(
            context,
            lastGood.when,
            now: context.services.now(),
          ),
          _ => texts.backupNotDone,
        },
        icon: AppIcons.cloud,
        height: 62,
        onTap: () => AppRoute.backup.open<void>(context),
      ),
    );
  }
}
