// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'start_page.dart';
import 'theme.dart';

/// The whole app. Language and light or dark follow the phone.
class JolokiloApp extends StatelessWidget {
  const JolokiloApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Jolokilo',
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const StartPage(),
  );
}
