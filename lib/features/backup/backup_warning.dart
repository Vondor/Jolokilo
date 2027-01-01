// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/backup_job.dart';
import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/backup/backups.dart';
import '../../data/home/home_queries.dart';
import '../../domain/backup/reminder.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/tap_guard.dart';
import 'backup_texts.dart';
import 'pick_place.dart';

/// The box on the first page after a week without a backup (6.5), and at once
/// if the database turned out to be damaged or a password has to be entered
/// again.
class BackupWarning extends StatefulWidget {
  /// [days] without a backup. Null if the database is damaged, or if there is
  /// none until a password is entered.
  const BackupWarning({
    required this.days,
    this.needsPassword = false,
    super.key,
  });

  final int? days;
  final bool needsPassword;

  /// The box, if there is something to say today and the user has not put it
  /// off on the day [putOffOn]. A lost password has a day of its own,
  /// [passwordPutOffOn]: it is another reason, and nobody knew of it before.
  static BackupWarning? ifNeeded(
    BuildContext context, {
    required Object? putOffOn,
    required Object? passwordPutOffOn,
  }) {
    final services = context.services;
    final backup = services.backup;
    // Nothing is stored any more: this can't wait.
    if (backup.isDatabaseDamaged) return const BackupWarning(days: null);
    final days = backup.daysWithout;
    final needsPassword = backup.needsPassword;
    return days == null && !needsPassword ||
            isReminderPutOff(
              needsPassword ? passwordPutOffOn : putOffOn,
              today: services.now().day,
            )
        ? null
        : BackupWarning(days: days, needsPassword: needsPassword);
  }

  @override
  State<BackupWarning> createState() => _BackupWarningState();
}

class _BackupWarningState extends State<BackupWarning> {
  late final BackupJob _backup = context.services.backup;
  TapGuard? _guard;

  /// Not below another page or tab: a tap there is no second tap here.
  var _isSeen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isNew = _guard == null;
    _guard = TapGuard.of(context);
    _isSeen =
        Visibility.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    // It comes by itself, and its buttons stand where others just were.
    if (isNew && _isSeen) _guard?.changed(alsoLater: false);
  }

  @override
  void dispose() {
    // "Start workout" moves to where its buttons just were.
    if (_isSeen) _guard?.changed();
    super.dispose();
  }

  void _tryAgain() {
    unawaited(_backup.backUp());
    _tellHowItGoes();
  }

  Future<void> _after(Future<bool> picking) async {
    if (await picking && mounted) _tellHowItGoes();
  }

  /// Says how the backup that runs has ended. The box can't: it goes as soon as
  /// one has worked, perhaps before the app is done with it.
  void _tellHowItGoes() {
    final backup = _backup;
    final navigator = Navigator.of(context);
    void look() {
      if (backup.isRunning) return;
      backup.removeListener(look);
      if (!navigator.mounted || !backup.isOn || backup.isDatabaseDamaged) {
        return;
      }
      final texts = AppLocalizations.of(navigator.context);
      showNotice(
        navigator.context,
        backup.hasFailed ? texts.backupNotDone : texts.backupDone,
      );
    }

    backup.addListener(look);
    look();
  }

  Future<void> _putOff() async {
    final services = context.services;
    try {
      await putOffBackupReminder(
        services.database,
        on: services.now().day,
        ofPassword: widget.needsPassword,
      );
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) {
        showNotice(context, AppLocalizations.of(context).workoutNotSaved);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final days = widget.days;
    final isRunning = _backup.isRunning;
    // What does not help comes second, or not at all.
    final isGone =
        _backup.needsFolderThere || _backup.failure == BackupFailure.placeGone;
    final again = isRunning ? texts.backupRunning : texts.backupTryAgain;
    return Semantics(
      container: true,
      child: AppBox(
        gap: 10,
        children: [
          if (widget.needsPassword)
            WarningTitle(
              texts.backupPasswordGoneTitle,
              onTap: () => AppRoute.backup.open<void>(context),
            )
          else if (days == null)
            WarningTitle(texts.backupDamagedHereTitle)
          else
            WarningTitle(
              texts.backupDaysWithout(days),
              onTap: () => AppRoute.backup.open<void>(context),
            ),
          FitText(
            widget.needsPassword
                ? texts.backupPasswordGone
                : texts.whyNotBackedUp(_backup),
            style: context.text.body.copyWith(fontSize: 17),
          ),
          if (widget.needsPassword) ...[
            AppButton.primary(
              texts.backupPasswordEnter,
              onPressed: () => AppRoute.backupPassword.open<void>(context),
            ),
            AppButton.quiet(texts.backupRemindLater, onPressed: _putOff),
          ] else if (days != null) ...[
            if (isGone) ...[
              AppButton.primary(
                _backup.needsFolderThere
                    ? texts.cloudFolderPick
                    : _backup.place == BackupPlaceKind.nextcloud
                    ? texts.cloudSignInAgain
                    : texts.backupPickAgain,
                onPressed: () => unawaited(_after(pickPlaceAgain(context))),
              ),
              AppButton.secondary(
                again,
                onPressed: isRunning ? null : _tryAgain,
              ),
            ] else ...[
              AppButton.primary(again, onPressed: isRunning ? null : _tryAgain),
              AppButton.secondary(
                texts.backupPickOther,
                onPressed: () => unawaited(_after(moveBackup(context))),
              ),
            ],
            AppButton.quiet(texts.backupRemindLater, onPressed: _putOff),
          ],
        ],
      ),
    );
  }
}

/// A title beside the warning sign, inside a box. With [onTap] it has an arrow
/// and leads to a page.
class WarningTitle extends StatelessWidget {
  const WarningTitle(this.text, {this.onTap, super.key});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      spacing: 10,
      children: [
        AppIcon(AppIcons.warning, size: 28, color: context.colors.warning),
        Expanded(
          child: Semantics(
            header: true,
            child: FitText(text, style: context.text.boxTitle),
          ),
        ),
        if (onTap != null)
          AppIcon(AppIcons.next, size: 20, color: context.colors.muted),
      ],
    );
    if (onTap == null) return row;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.touch),
          child: row,
        ),
      ),
    );
  }
}
