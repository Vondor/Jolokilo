// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/settings.dart';
import '../../l10n/generated/app_localizations.dart';
import 'choice_page.dart';

/// Picture 7.3.
class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  /// A language is written in itself, so that everyone finds their own.
  static String name(AppLanguage language, AppLocalizations texts) =>
      switch (language) {
        AppLanguage.phone => texts.settingsSameAsPhone,
        AppLanguage.german => 'Deutsch',
        AppLanguage.english => 'English',
        AppLanguage.polish => 'Polski',
      };

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return ChoicePage(
      title: texts.settingsLanguage,
      choices: {
        for (final language in AppLanguage.values)
          language: name(language, texts),
      },
      chosen: context.settings.language,
      save: context.settings.setLanguage,
      note: texts.settingsLanguageNote,
    );
  }
}
