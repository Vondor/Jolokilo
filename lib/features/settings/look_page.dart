// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/settings.dart';
import '../../l10n/generated/app_localizations.dart';
import 'choice_page.dart';

/// Light or dark. Has no picture of its own; it is built like 7.3.
class LookPage extends StatelessWidget {
  const LookPage({super.key});

  static String name(AppLook look, AppLocalizations texts) => switch (look) {
    AppLook.phone => texts.settingsSameAsPhone,
    AppLook.light => texts.settingsLookLight,
    AppLook.dark => texts.settingsLookDark,
  };

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return ChoicePage(
      title: texts.settingsLook,
      choices: {for (final look in AppLook.values) look: name(look, texts)},
      chosen: context.settings.look,
      save: context.settings.setLook,
    );
  }
}
