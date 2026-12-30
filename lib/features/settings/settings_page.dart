// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/settings.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../ai/ai_texts.dart';
import 'language_page.dart';
import 'look_page.dart';

/// Picture 7.2. A step adds its row when the function works, in the order of
/// the picture.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static Future<void> _save(BuildContext context, Future<void> saved) async {
    try {
      await saved;
    } on Exception {
      if (!context.mounted) return;
      showNotice(context, AppLocalizations.of(context).settingsNotSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final settings = context.settings;
    return AppPage(
      title: texts.settingsTitle,
      gap: 0,
      children: [
        AppRow(
          title: texts.settingsLanguage,
          sub: LanguagePage.name(settings.language, texts),
          onTap: () => AppRoute.language.open<void>(context),
        ),
        AppRow(
          title: texts.settingsLook,
          sub: LookPage.name(settings.look, texts),
          value: Text(texts.settingsLookChoices, style: context.text.value),
          onTap: () => AppRoute.look.open<void>(context),
        ),
        AppSwitchRow(
          title: texts.restStartsByItself,
          on: settings.restStarts,
          onChanged: (on) => _save(context, settings.setRestStarts(on)),
        ),
        AppSwitchRow(
          title: texts.restVibrates,
          on: settings.restVibrates,
          onChanged: (on) => _save(context, settings.setRestVibrates(on)),
        ),
        AppRow(
          title: texts.aiSettings,
          sub: aiState(settings, texts),
          onTap: () => AppRoute.ai.open<void>(context),
          last: true,
        ),
      ],
    );
  }
}
