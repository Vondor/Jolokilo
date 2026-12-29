// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import '../features/workout/rest/rest_keeper.dart';
import 'routes.dart';
import 'services.dart';
import 'settings.dart';
import 'tabs_page.dart';
import 'theme.dart';

/// The whole app. Language and look follow the phone until the user chooses.
class JolokiloApp extends StatelessWidget {
  const JolokiloApp({
    required this.services,
    required this.settings,
    super.key,
  });

  final AppServices services;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) => ServicesScope(
    services: services,
    child: SettingsScope(
      settings: settings,
      child: Builder(
        builder: (context) => MaterialApp(
          title: 'Jolokilo',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: context.settings.look.mode,
          // Nothing in between: half light, half dark can't be read.
          themeAnimationStyle: AnimationStyle.noAnimation,
          locale: context.settings.language.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const RestKeeper(child: TabsPage()),
          onGenerateRoute: AppRoute.generate,
        ),
      ),
    ),
  );
}
