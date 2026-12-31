// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_messages.dart';

/// "Get a plan from a file": opens Android's window. What the user picks there
/// comes to `OpenKeeper`, as if it was opened in another app.
Future<void> getPlanFromFile(BuildContext context) async {
  final app = Navigator.of(context).context;
  final files = context.services.sharedFiles;
  var isOpen = false;
  try {
    isOpen = await files.pick();
  } catch (error, trace) {
    reportToConsole(error, trace);
  }
  if (!isOpen && app.mounted) {
    showNotice(app, AppLocalizations.of(app).shareNoWindow);
  }
}
