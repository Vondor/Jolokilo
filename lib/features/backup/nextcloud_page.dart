// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/backup_job.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/backup/nextcloud_access.dart';
import '../../platform/backup/nextcloud_sign_in.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/tap_guard.dart';
import 'backup_texts.dart';
import 'backup_warning.dart';
import 'nextcloud_folder_field.dart';

/// Lets the user sign in to their Nextcloud. True if they are signed in then.
///
/// With [turnOn] the backup goes there from then on. With [again] the address is
/// known, and the browser opens at once. [rescue] is for the page without a
/// database, where there are no services.
Future<bool> signInToNextcloud(
  BuildContext context, {
  required bool turnOn,
  bool again = false,
  NextcloudAccess? rescue,
}) async =>
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            NextcloudPage(turnOn: turnOn, again: again, rescue: rescue),
      ),
    ) ??
    false;

/// The address of somebody's Nextcloud, and then waiting for their yes in the
/// browser. Nothing goes online before "Connect" is tapped.
class NextcloudPage extends StatefulWidget {
  const NextcloudPage({
    required this.turnOn,
    this.again = false,
    this.rescue,
    super.key,
  });

  final bool turnOn;
  final bool again;
  final NextcloudAccess? rescue;

  @override
  State<NextcloudPage> createState() => _NextcloudPageState();
}

class _NextcloudPageState extends State<NextcloudPage> {
  late final BackupJob? _backup = widget.rescue == null
      ? context.services.backup
      : null;
  late final NextcloudAccess _access = widget.rescue ?? _backup!.nextcloud;
  late final AppLifecycleListener _phone;

  final _address = TextEditingController();

  /// Not to get a backup back: then the app looks for its folder itself.
  late final _folder = FolderTyped(
    widget.turnOn ? _access.folder : null,
    server: () => _address.text,
  );
  SignInProblem? _problem;

  /// "Connect" without an address.
  var _isEmpty = false;
  var _isConnecting = false;
  late bool _wasWaiting;

  /// Signed in: the page closes, or has.
  var _isDone = false;

  @override
  void initState() {
    super.initState();
    _wasWaiting = _access.isWaiting && _access.turnsOn == widget.turnOn;
    // One for something else, which nobody waits for any more.
    if (_access.isWaiting && !_wasWaiting) unawaited(_access.cancel());
    _access.addListener(_change);
    // Whoever comes back from the browser has most likely just agreed.
    _phone = AppLifecycleListener(onResume: _goOn);
    if (_wasWaiting) {
      // Android had ended the app behind the browser.
      _goOn();
    } else if (widget.again) {
      final server = widget.turnOn ? _access.server : _access.placeServer;
      if (server != null) {
        _address.text = server;
        unawaited(
          _connect(
            folder: widget.turnOn ? _access.folder : _access.placeFolder,
          ),
        );
      }
    } else if (_access.problem == SignInProblem.expired) {
      // Nobody has looked since. Otherwise it would seem to have forgotten it.
      _problem = SignInProblem.expired;
    }
  }

  @override
  void dispose() {
    _access.removeListener(_change);
    _phone.dispose();
    _address.dispose();
    _folder.dispose();
    super.dispose();
  }

  /// The buttons are others then.
  void _change() {
    if (!mounted) return;
    if (_wasWaiting != _access.isWaiting) {
      _wasWaiting = _access.isWaiting;
      TapGuard.of(context)?.changed();
    }
    setState(() {});
  }

  /// Into the [folder] that is known, or the one that was typed.
  Future<void> _connect({String? folder}) async {
    if (_isConnecting) return;
    final path = folder ?? _folder.path;
    if (_address.text.trim().isEmpty || path == null) {
      return setState(() {
        _isEmpty = _address.text.trim().isEmpty;
        _problem = null;
      });
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isConnecting = true;
      _problem = null;
    });
    final typed = _address.text;
    await _until(
      _backup?.signInToNextcloud(typed, folder: path, turnOn: widget.turnOn) ??
          _access.signIn(typed, folder: path),
    );
  }

  /// The answer is the same if somebody waits for it already.
  void _goOn() {
    if (!_wasWaiting || _isDone) return;
    setState(() => _problem = null);
    unawaited(_until(_backup?.goOnWithSignIn() ?? _access.goOn()));
  }

  Future<void> _openAgain() async {
    if (await _access.openPage() || !mounted) return;
    showNotice(context, AppLocalizations.of(context).cloudNoBrowser);
  }

  Future<void> _until(Future<SignInProblem?> signIn) async {
    final problem = await signIn;
    if (!mounted || _isDone) return;
    if (problem == null) {
      _isDone = true;
      return Navigator.pop(context, true);
    }
    setState(() {
      _isConnecting = false;
      // The user, or another sign-in: nothing to say.
      if (problem != SignInProblem.cancelled) _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Whoever leaves the page does not want it any more.
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop || _isDone) return;
      _isDone = true;
      unawaited(_access.cancel());
    },
    child: _wasWaiting ? _waiting(context) : _asking(context),
  );

  Widget _asking(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: texts.cloudRow,
      bottom: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            AppIcon(AppIcons.lock, color: context.colors.muted),
            Expanded(
              child: FitText(
                !widget.turnOn
                    ? texts.cloudOnlyLooks
                    : switch (_folder.path) {
                        null => texts.cloudOnlyConnects,
                        final path => texts.cloudOnlyThere(shownPath(path)),
                      },
                style: context.text.bodyMuted,
              ),
            ),
          ],
        ),
      ],
      footer: [
        AppButton.primary(
          _isConnecting ? texts.cloudConnecting : texts.cloudConnect,
          onPressed: _isConnecting ? null : () => unawaited(_connect()),
        ),
      ],
      children: [
        Semantics(
          header: true,
          child: FitText(texts.cloudAddressTitle, style: context.text.headline),
        ),
        Semantics(
          liveRegion: _isEmpty || _problem != null,
          child: AppTextField(
            label: texts.cloudAddress,
            controller: _address,
            hint: texts.cloudAddressExample,
            error: switch (_problem) {
              _ when _isEmpty => texts.cloudNoAddress,
              null => null,
              final problem => texts.whyNotSignedIn(problem),
            },
            isAddress: true,
            autofocus: !widget.again,
            textInputAction: TextInputAction.go,
            onChanged: (_) {
              // Also for the folder, which can't be this address.
              setState(() {
                _isEmpty = false;
                _problem = null;
              });
            },
            onSubmitted: (_) => unawaited(_connect()),
          ),
        ),
        // Below the button of the keyboard: whoever needs none never gets here.
        if (widget.turnOn)
          NextcloudFolderField(
            _folder,
            label: texts.cloudFolder,
            help: texts.cloudFolderHelp,
            onChanged: () => setState(() {}),
            onSubmitted: () => unawaited(_connect()),
          ),
        Text(texts.cloudHow, style: context.text.lead),
      ],
    );
  }

  Widget _waiting(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isOffline = _problem == SignInProblem.offline;
    return AppPage(
      title: texts.cloudRow,
      footer: [
        if (isOffline)
          AppButton.primary(texts.backupTryAgain, onPressed: _goOn)
        else
          AppButton.primary(
            texts.cloudOpenAgain,
            onPressed: () => unawaited(_openAgain()),
          ),
        AppButton.secondary(
          texts.commonCancel,
          onPressed: () => Navigator.pop(context),
        ),
      ],
      children: [
        if (isOffline)
          Semantics(
            liveRegion: true,
            child: AppBox(
              children: [
                WarningTitle(texts.cloudNoConnection),
                Text(texts.cloudWaitOffline, style: context.text.body),
              ],
            ),
          )
        else ...[
          Semantics(
            header: true,
            liveRegion: true,
            child: FitText(texts.cloudAllowTitle, style: context.text.headline),
          ),
          for (final (index, step) in [
            texts.cloudStepSignIn,
            texts.cloudStepGrant,
            texts.cloudStepBack,
          ].indexed)
            _Step(index + 1, step),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Text(
          '$number',
          style: context.text.choice.copyWith(color: context.colors.accent),
        ),
        Expanded(child: FitText(text, style: context.text.choice)),
      ],
    ),
  );
}

extension on AppLocalizations {
  /// What happened and what to do next.
  String whyNotSignedIn(SignInProblem problem) => switch (problem) {
    SignInProblem.notAnAddress => cloudNotAnAddress,
    SignInProblem.notSecure => cloudNotSecure,
    SignInProblem.otherLetters => cloudOtherLetters,
    SignInProblem.offline => cloudNobodyThere,
    SignInProblem.untrusted => cloudUntrusted,
    SignInProblem.noNextcloud => cloudNotANextcloud,
    SignInProblem.wrongSetUp => cloudWrongSetUp,
    SignInProblem.expired => cloudTooLate,
    SignInProblem.used || SignInProblem.cancelled => cloudStartAgain,
    SignInProblem.noBrowser => cloudNoBrowser,
    SignInProblem.notKept => backupPasswordNotKept,
    SignInProblem.failed => cloudTrouble,
  };
}
