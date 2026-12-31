// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../features/backup/backup_keeper.dart';
import '../features/home/start_page.dart';
import '../features/share/open_keeper.dart';
import '../features/workout/rest/rest_keeper.dart';
import '../l10n/generated/app_localizations.dart';
import '../widgets/app_messages.dart';
import '../widgets/tap_guard.dart';
import 'routes.dart';
import 'services.dart';
import 'settings.dart';
import 'theme.dart';

/// The whole app. Language and look follow the phone until the user chooses.
class JolokiloApp extends StatefulWidget {
  const JolokiloApp({
    required this.services,
    required this.settings,
    super.key,
  });

  final AppServices services;
  final AppSettings settings;

  @override
  State<JolokiloApp> createState() => _JolokiloAppState();
}

class _JolokiloAppState extends State<JolokiloApp> {
  final _taps = TapGuard();
  final _undo = UndoGuard();

  @override
  void dispose() {
    _taps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ServicesScope(
    services: widget.services,
    child: SettingsScope(
      settings: widget.settings,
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
          home: const RestKeeper(
            child: BackupKeeper(child: OpenKeeper(child: StartPage())),
          ),
          onGenerateRoute: AppRoute.generate,
          navigatorObservers: [_taps, _undo],
          builder: (_, pages) => TapGuardArea(guard: _taps, child: pages),
        ),
      ),
    ),
  );
}
