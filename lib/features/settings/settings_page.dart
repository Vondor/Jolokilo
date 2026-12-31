// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/settings.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../domain/progress/careful.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/version/app_version.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../ai/ai_texts.dart';
import '../progress/pain_page.dart';
import 'language_page.dart';
import 'look_page.dart';

/// Picture 7.2. A step adds its row when the function works, in the order of
/// the picture.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  /// Null until Android has answered, and for good if it can't say. The row is
  /// the last one, so nothing moves when it comes.
  String? _version;

  @override
  void initState() {
    super.initState();
    _readVersion().ignore();
  }

  Future<void> _readVersion() async {
    final version = await const AppVersion().name();
    if (mounted) setState(() => _version = version);
  }

  static Future<void> _save(BuildContext context, Future<void> saved) async {
    try {
      await saved;
    } on Exception {
      if (!context.mounted) return;
      showNotice(context, AppLocalizations.of(context).settingsNotSaved);
    }
  }

  /// [regions] is null while they are read.
  static Widget _carefulRow(BuildContext context, List<BodyRegion>? regions) {
    final texts = AppLocalizations.of(context);
    return AppRow(
      title: texts.carefulSetting,
      sub: switch (regions) {
        null || [] => texts.carefulNothing,
        _ => texts.regionNames(regions),
      },
      onTap: () => AppRoute.pain.open<void>(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final settings = context.settings;
    final version = _version;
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
        Stored(
          read: (services) => services.careful.regions(),
          onError: (context) => _carefulRow(context, null),
          builder: _carefulRow,
        ),
        AppRow(
          title: texts.aiSettings,
          sub: aiState(settings, texts),
          onTap: () => AppRoute.ai.open<void>(context),
          last: version == null,
        ),
        if (version != null)
          // Read out as one: the word and the number.
          MergeSemantics(
            child: AppRow(
              title: texts.settingsVersion,
              sub: version,
              last: true,
            ),
          ),
      ],
    );
  }
}
