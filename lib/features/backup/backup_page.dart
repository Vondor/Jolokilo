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
import 'nextcloud_page.dart';
import 'pick_folder.dart';
import 'pick_place.dart';

/// Pictures 6.1 while the backup is off, and 6.2 while it is on. Google Drive
/// gets its row with M3.5.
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

  /// That page may have found out that the folder is gone.
  Future<void> _getBack() async {
    await AppRoute.restore.open<void>(context);
    if (mounted) await _backup.countThem();
  }

  Future<void> _turnOff() async {
    final texts = AppLocalizations.of(context);
    final yes = await askFirst(
      context,
      title: texts.backupTurnOffTitle,
      text: _backup.place == BackupPlaceKind.nextcloud
          ? texts.cloudTurnOffText
          : texts.backupTurnOffText,
      yes: texts.backupTurnOff,
      no: texts.backupKeepIt,
      danger: true,
    );
    // It can take minutes until a Nextcloud has the password back.
    if (yes) unawaited(_backup.turnOff());
  }

  /// Signed in already, if only to get a backup back: then it needs no second
  /// yes in the browser.
  void _turnOnIn(BackupPlaceKind place) => unawaited(switch (place) {
    BackupPlaceKind.folder => pickBackupFolder(context, turnOn: true),
    BackupPlaceKind.nextcloud when _isSignedInOnly => _backup.turnOnHere(),
    BackupPlaceKind.nextcloud => signInToNextcloud(context, turnOn: true),
  });

  bool get _isSignedInOnly =>
      !_backup.isOn &&
      !_backup.asks &&
      _backup.place == BackupPlaceKind.nextcloud;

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
        for (final it in _backup.nextcloud.remains) _Remains(_backup, it),
        if (_backup.asks)
          AppBox(
            gap: 10,
            children: [
              WarningTitle(texts.backupAskTitle),
              Text(texts.backupAskText, style: context.text.body),
              FitText(
                texts.backupKeepOn(texts.placeNamed(_backup)),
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
            PlaceRows(
              cloudSub: _backup.nextcloud.isWaiting
                  ? texts.cloudRowWaiting
                  : _isSignedInOnly
                  ? texts.cloudSignedIn(
                      '${_backup.serverName!}\n'
                      '${shownPath(_backup.folderThere, isShort: true)}',
                    )
                  : null,
              last: false,
              onPick: _turnOnIn,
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
        if (_isSignedInOnly)
          AppButton.quiet(
            texts.cloudSignOut(_backup.serverName!),
            onPressed: () => unawaited(_backup.nextcloud.leave()),
          ),
        Text(texts.backupHowTo, style: context.text.bodyMuted),
      ],
    );
  }

  Widget _on(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isCloud = _backup.place == BackupPlaceKind.nextcloud;
    final needsFolder = _backup.needsFolderThere;
    final isGone = needsFolder || _backup.failure == BackupFailure.placeGone;
    final now = AppButton.secondary(
      _backup.isRunning ? texts.backupRunning : texts.backupNow,
      onPressed: _backup.isRunning ? null : () => unawaited(_backup.backUp()),
    );
    return AppPage(
      title: texts.backupTitle,
      bottom: [
        _Note(AppIcons.info, switch (_backup.password) {
          BackupPasswordState.off when isCloud => texts.cloudNoPassword,
          BackupPasswordState.off => texts.backupNoPasswordHere,
          _ when isCloud => texts.cloudHasPassword,
          _ => texts.backupHasPasswordHere,
        }),
      ],
      footer: [
        if (isGone && !_backup.isRunning)
          AppButton.primary(
            needsFolder
                ? texts.cloudFolderPick
                : isCloud
                ? texts.cloudSignInAgain
                : texts.backupPickAgain,
            onPressed: () => unawaited(pickPlaceAgain(context)),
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
        for (final it in _backup.nextcloud.remains) _Remains(_backup, it),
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
                // Beside "the last good one" it would sound as if that is gone.
                0 when needsFolder => null,
                final count => texts.backupCount(count),
              },
              onTap: () => unawaited(_getBack()),
            ),
            AppRow(
              title: texts.backupMove,
              sub: texts.backupMoveSub(
                [
                  texts.placeNamed(_backup, isShort: true),
                  if (isCloud) ?_backup.nextcloud.loginName,
                ].join('\n'),
              ),
              onTap: () => unawaited(moveBackup(context)),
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
    final place = texts.placeNamed(backup, isShort: true);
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
    } else if (backup.isOffline) {
      // Nothing is wrong, and nobody has to do anything.
      box = AppBox(
        children: [
          Semantics(
            header: true,
            child: FitText(
              texts.cloudNoConnection,
              style: context.text.boxTitle,
            ),
          ),
          Text(texts.cloudLater, style: context.text.body),
          Text(lastGood, style: context.text.label),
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
                      backupTime(context, good.when, now: now),
                      style: context.text.body,
                    ),
                    FitText(place, style: context.text.body),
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
          FitText(texts.whyNotBackedUp(backup), style: context.text.body),
          Text(lastGood, style: context.text.label),
        ],
      );
    }
    return Semantics(container: true, liveRegion: true, child: box);
  }
}

/// A server did not say that it took the app's password back. It stays until
/// the user has read it.
class _Remains extends StatelessWidget {
  const _Remains(this.backup, this.server);

  final BackupJob backup;

  /// One of [NextcloudAccess.remains]: empty if nobody knows which.
  final String server;

  /// The app is signed in there again, or perhaps: then the user must not
  /// remove the entry that works.
  bool get _isInUse {
    final nextcloud = backup.nextcloud;
    return server.isEmpty
        ? nextcloud.isSignedIn
        : server == nextcloud.server || server == nextcloud.placeServer;
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppBox(
      children: [
        WarningTitle(
          _isInUse ? texts.cloudRemainsInUseTitle : texts.cloudRemainsTitle,
        ),
        FitText(
          server.isEmpty ? texts.cloudRemainsSomewhere : server,
          style: context.text.label,
        ),
        Text(
          _isInUse ? texts.cloudRemainsInUse : texts.cloudRemainsText,
          style: context.text.body,
        ),
        AppButton.secondary(
          texts.commonDone,
          onPressed: () => unawaited(backup.nextcloud.dismissRemains(server)),
        ),
      ],
    );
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
          BackupJob(isOffline: true) ||
          BackupJob(
            hasFailed: false,
            isWaiting: true,
            lastGood: _?,
          ) => texts.backupNotAll,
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
