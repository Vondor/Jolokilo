// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/backup/key_store.dart';
import '../../platform/backup/nextcloud_access.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/fit_text.dart';
import 'backup_texts.dart';
import 'nextcloud_folder_field.dart';

/// Lets the user say into which folder of the same Nextcloud the backup goes
/// from now on. True if they did.
Future<bool> moveInNextcloud(BuildContext context) =>
    _open(context, const NextcloudFolderPage());

/// Lets the user say in which folder of the Nextcloud their backups are, if the
/// app could not find them. True if they did.
Future<bool> typeNextcloudFolder(
  BuildContext context,
  NextcloudAccess access,
) => _open(context, NextcloudFolderPage(lookWith: access));

Future<bool> _open(BuildContext context, Widget page) async =>
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => page),
    ) ??
    false;

/// The folder in a Nextcloud where the app is signed in already, so nobody has
/// to go to the browser for it.
class NextcloudFolderPage extends StatefulWidget {
  const NextcloudFolderPage({this.lookWith, super.key});

  /// Only to get a backup back from there. Null to move the backup.
  final NextcloudAccess? lookWith;

  @override
  State<NextcloudFolderPage> createState() => _NextcloudFolderPageState();
}

class _NextcloudFolderPageState extends State<NextcloudFolderPage> {
  late final NextcloudAccess _access =
      widget.lookWith ?? context.services.backup.nextcloud;
  late final bool _looks = widget.lookWith != null;
  late final _typed = FolderTyped(
    _looks ? _access.placeFolder : _access.folder,
    server: () => _looks ? _access.placeServer : _access.server,
  );
  var _isBusy = false;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _use() async {
    final path = _typed.path;
    if (path == null || _isBusy) return;
    setState(() => _isBusy = true);
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      if (_looks) {
        await _access.lookInto(path, isTyped: true);
      } else {
        final backup = context.services.backup;
        // It goes there already, and nothing is wrong with it.
        if (path != _access.folder || backup.needsFolderThere) {
          await backup.useFolderThere(path);
        }
      }
      if (mounted) Navigator.pop(context, true);
    } on KeyStoreProblem catch (error, trace) {
      reportToConsole(error, trace);
      if (!mounted) return;
      setState(() => _isBusy = false);
      showNotice(context, AppLocalizations.of(context).backupPasswordNotKept);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final path = _typed.path;
    final server = _looks ? _access.placeServer : _access.server;
    return AppPage(
      title: texts.cloudRow,
      footer: [
        AppButton.primary(
          _looks ? texts.cloudFolderLook : texts.cloudFolderUse,
          onPressed: _isBusy ? null : () => unawaited(_use()),
        ),
      ],
      children: [
        Semantics(
          header: true,
          child: FitText(texts.cloudFolderTitle, style: context.text.headline),
        ),
        if (server != null) FitText(server, style: context.text.bodyMuted),
        NextcloudFolderField(
          _typed,
          label: texts.cloudFolderOnly,
          help: _looks ? texts.cloudFolderHelpLook : texts.cloudFolderHelp,
          autofocus: true,
          onChanged: () => setState(() {}),
          onSubmitted: () => unawaited(_use()),
        ),
        if (path != null)
          FitText(
            _looks
                ? texts.cloudFolderLooks(shownPath(path))
                : texts.cloudFolderGoes(shownPath(path)),
            style: context.text.body,
          ),
        Text(
          _looks ? texts.cloudFolderLooksNamed : texts.cloudFolderStays,
          style: context.text.bodyMuted,
        ),
      ],
    );
  }
}
