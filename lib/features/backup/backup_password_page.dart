// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/backup/backups.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/fit_text.dart';
import 'backup_warning.dart';

/// Picture 6.3: setting, changing and removing the password for the backups,
/// and entering it again if the phone has lost its key.
class BackupPasswordPage extends StatefulWidget {
  const BackupPasswordPage({super.key});

  @override
  State<BackupPasswordPage> createState() => _BackupPasswordPageState();
}

class _BackupPasswordPageState extends State<BackupPasswordPage> {
  late final _backup = context.services.backup;

  /// As it was when the page was opened, so that nothing moves while it works.
  late final BackupPasswordState _before = _backup.password;

  final _password = TextEditingController();
  final _again = TextEditingController();
  var _isShown = false;
  var _isWorking = false;
  String? _wrong;
  String? _wrongAgain;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  void _clearErrors([String? _]) {
    if (_wrong == null && _wrongAgain == null && _problem == null) return;
    setState(() => _wrong = _wrongAgain = _problem = null);
  }

  Future<void> _set() async {
    final texts = AppLocalizations.of(context);
    _clearErrors();
    await _work(() async {
      final backups = _backup.backups!;
      final password = await backups.preparePassword(_password.text);
      final again = await backups.preparePassword(_again.text);
      if (!mounted) return false;
      if (!BackupPassword.isLongEnough(password)) {
        _wrong = texts.backupPasswordShort(BackupPassword.shortest);
        return false;
      }
      if (password != again) {
        _wrongAgain = texts.backupPasswordDiffers;
        return false;
      }
      await _backup.setPassword(password);
      return true;
    });
  }

  Future<void> _remove() async {
    final texts = AppLocalizations.of(context);
    // It is off already.
    if (_before == BackupPasswordState.off) return Navigator.pop(context);
    final yes = await askFirst(
      context,
      title: texts.backupPasswordRemoveTitle,
      text: texts.backupPasswordRemoveText,
      yes: texts.backupPasswordRemove,
      danger: true,
    );
    if (!yes || !mounted) return;
    _clearErrors();
    await _work(() async {
      await _backup.removePassword();
      return true;
    });
  }

  /// Goes back if [action] says that it is done.
  Future<void> _work(Future<bool> Function() action) async {
    if (_isWorking) return;
    setState(() => _isWorking = true);
    var isDone = false;
    try {
      isDone = await action();
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) {
        _problem = AppLocalizations.of(context).backupPasswordNotKept;
      }
    }
    if (!mounted) return;
    setState(() => _isWorking = false);
    if (isDone) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isSet = _before != BackupPasswordState.off;
    final page = AppPage(
      title: texts.backupPasswordTitle,
      footer: [
        if (_problem case final problem?)
          Semantics(
            liveRegion: true,
            child: Text(
              problem,
              style: context.text.body.copyWith(color: context.colors.warning),
            ),
          ),
        AppButton.primary(
          _isWorking
              ? texts.backupPasswordWorking
              : _before == BackupPasswordState.on
              ? texts.backupPasswordChange
              : texts.backupPasswordSet,
          onPressed: _isWorking ? null : () => unawaited(_set()),
        ),
        AppButton.secondary(
          isSet ? texts.backupPasswordRemove : texts.backupPasswordNone,
          danger: isSet,
          onPressed: _isWorking ? null : () => unawaited(_remove()),
        ),
      ],
      children: [
        if (_before == BackupPasswordState.gone)
          AppBox(
            children: [
              WarningTitle(texts.backupPasswordGoneTitle),
              Text(texts.backupPasswordGone, style: context.text.body),
            ],
          ),
        PasswordField(
          label: _before == BackupPasswordState.on
              ? texts.backupPasswordNew
              : texts.backupPasswordField,
          controller: _password,
          isShown: _isShown,
          error: _wrong,
          onChanged: _clearErrors,
          textInputAction: TextInputAction.next,
        ),
        PasswordField(
          label: texts.backupPasswordAgain,
          controller: _again,
          isShown: _isShown,
          error: _wrongAgain,
          onChanged: _clearErrors,
          onSubmitted: (_) => unawaited(_set()),
        ),
        ShowPassword(
          isShown: _isShown,
          onChanged: (isShown) => setState(() => _isShown = isShown),
        ),
        AppBox(
          children: [
            WarningTitle(texts.backupForgottenTitle),
            Text(texts.backupForgottenText, style: context.text.body),
          ],
        ),
        if (_wrong == null)
          Text(
            texts.backupPasswordShort(BackupPassword.shortest),
            style: context.text.bodyMuted,
          ),
        Text(
          isSet ? texts.backupPasswordOldKeep : texts.backupPasswordOldOpen,
          style: context.text.bodyMuted,
        ),
        if (!isSet)
          Text(texts.backupPasswordHelps, style: context.text.bodyMuted),
      ],
    );
    // It is a moment only. Whoever went back in it would not see whether the
    // password counts now.
    return PopScope(canPop: !_isWorking, child: page);
  }
}

/// A field for a password.
class PasswordField extends StatelessWidget {
  const PasswordField({
    required this.label,
    required this.controller,
    required this.isShown,
    this.error,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction = TextInputAction.done,
    this.autofocus = false,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final bool isShown;
  final String? error;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction textInputAction;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => AppTextField(
    label: label,
    controller: controller,
    isSecret: true,
    obscure: !isShown,
    error: error,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    autofocus: autofocus,
    textInputAction: textInputAction,
  );
}

/// Whoever sees what they type makes fewer mistakes.
class ShowPassword extends StatelessWidget {
  const ShowPassword({
    required this.isShown,
    required this.onChanged,
    super.key,
  });

  final bool isShown;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => AppButton.quiet(
    isShown
        ? AppLocalizations.of(context).backupPasswordHide
        : AppLocalizations.of(context).backupPasswordShow,
    accent: true,
    onPressed: () => onChanged(!isShown),
  );
}

/// Asks for the password of a backup until [open] works with what was typed,
/// and returns what it gave. Null if the user gave up; then [discard] gets what
/// comes too late. Any other problem than a wrong password is thrown.
Future<ReadyRestore?> openWithPassword(
  BuildContext context, {
  required Future<ReadyRestore> Function(String typed) open,
  required Future<void> Function(ReadyRestore) discard,
}) async {
  final answer = await showAppSheet<Object>(
    context,
    title: AppLocalizations.of(context).backupPasswordAsk,
    children: (context) => [_AskPassword(open, discard)],
  );
  return switch (answer) {
    final ReadyRestore ready => ready,
    final RestoreProblem problem => throw problem,
    _ => null,
  };
}

class _AskPassword extends StatefulWidget {
  const _AskPassword(this.open, this.discard);

  final Future<ReadyRestore> Function(String typed) open;
  final Future<void> Function(ReadyRestore) discard;

  @override
  State<_AskPassword> createState() => _AskPasswordState();
}

class _AskPasswordState extends State<_AskPassword> {
  final _password = TextEditingController();
  var _isShown = false;
  var _isWorking = false;
  String? _wrong;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_isWorking || _password.text.isEmpty) return;
    setState(() {
      _isWorking = true;
      _wrong = null;
    });
    Object answer;
    try {
      answer = await widget.open(_password.text);
    } on RestoreProblem catch (problem) {
      answer = problem;
    } catch (error) {
      answer = RestoreProblem(RestoreProblemKind.failed, error);
    }
    if (!mounted || !(ModalRoute.isCurrentOf(context) ?? true)) {
      if (answer is ReadyRestore) await widget.discard(answer);
      return;
    }
    if (answer case RestoreProblem(kind: RestoreProblemKind.passwordWrong)) {
      setState(() {
        _isWorking = false;
        _wrong = AppLocalizations.of(context).backupPasswordWrong;
      });
    } else {
      Navigator.pop(context, answer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.gap,
      children: [
        FitText(texts.backupPasswordAskText, style: context.text.body),
        PasswordField(
          label: texts.backupPasswordField,
          controller: _password,
          isShown: _isShown,
          error: _wrong,
          autofocus: true,
          onChanged: (_) {
            if (_wrong != null) setState(() => _wrong = null);
          },
          onSubmitted: (_) => unawaited(_open()),
        ),
        ShowPassword(
          isShown: _isShown,
          onChanged: (isShown) => setState(() => _isShown = isShown),
        ),
        AppButton.primary(
          _isWorking ? texts.backupChecking : texts.backupPasswordOpen,
          onPressed: _isWorking ? null : () => unawaited(_open()),
        ),
        AppButton.quiet(
          texts.commonCancel,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
