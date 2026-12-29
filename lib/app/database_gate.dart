// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/database_problem.dart';
import '../l10n/generated/app_localizations.dart';
import '../widgets/app_button.dart';
import '../widgets/app_page.dart';
import '../widgets/fit_text.dart';
import 'database_settings_store.dart';
import 'settings.dart';
import 'theme.dart';

/// Opens the database and reads the settings before the app starts, and says
/// what to do if that fails. Until then language and look are those of the
/// phone, because what the user chose is in the database.
class DatabaseGate extends StatefulWidget {
  const DatabaseGate({required this.open, required this.app, super.key});

  /// Throws a [DatabaseProblem] when it can't.
  final Future<JolokiloDatabase> Function() open;

  final Widget Function(JolokiloDatabase database, AppSettings settings) app;

  @override
  State<DatabaseGate> createState() => _DatabaseGateState();
}

class _DatabaseGateState extends State<DatabaseGate> {
  JolokiloDatabase? _database;
  AppSettings? _settings;
  DatabaseProblemKind? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final database = await widget.open();
      final settings = await _settingsIn(database);
      if (mounted) {
        setState(() {
          _database = database;
          _settings = settings;
        });
      } else {
        await database.close();
      }
    } on DatabaseProblem catch (problem) {
      // Only the kind, no data. The emulator check looks for this line.
      debugPrint('$problem');
      if (mounted) setState(() => _problem = problem.kind);
    }
  }

  Future<AppSettings> _settingsIn(JolokiloDatabase database) async {
    try {
      return await AppSettings.load(DatabaseSettingsStore(database));
    } catch (error) {
      await database.close();
      throw DatabaseProblem(DatabaseProblemKind.damaged, error);
    }
  }

  void _tryAgain() {
    setState(() => _problem = null);
    unawaited(_open());
  }

  @override
  void dispose() {
    unawaited(_database?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch ((_database, _settings)) {
    (final database?, final settings?) => widget.app(database, settings),
    _ => MaterialApp(
      title: 'Jolokilo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Empty while opening: the launch screen goes on without a flash.
      home: switch (_problem) {
        null => const Scaffold(),
        final problem => DatabaseProblemPage(problem, onTryAgain: _tryAgain),
      },
    ),
  };
}

/// What happened, that nothing is lost, and what to do now.
class DatabaseProblemPage extends StatelessWidget {
  const DatabaseProblemPage(this.kind, {required this.onTryAgain, super.key});

  final DatabaseProblemKind kind;
  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (title, text) = switch (kind) {
      DatabaseProblemKind.newer => (
        texts.databaseNewerTitle,
        texts.databaseNewerText,
      ),
      DatabaseProblemKind.phoneFull => (
        texts.databasePhoneFullTitle,
        texts.databasePhoneFullText,
      ),
      DatabaseProblemKind.copyFailed => (
        texts.databaseCopyFailedTitle,
        texts.databaseCopyFailedText,
      ),
      DatabaseProblemKind.updateFailed => (
        texts.databaseUpdateFailedTitle,
        texts.databaseUpdateFailedText,
      ),
      // openAppFirst is only for parts beside the app and never gets here.
      DatabaseProblemKind.damaged || DatabaseProblemKind.openAppFirst => (
        texts.databaseDamagedTitle,
        texts.databaseDamagedText,
      ),
    };
    return AppPage(
      back: false,
      padding: const EdgeInsets.fromLTRB(AppSizes.page, 40, AppSizes.page, 16),
      footer: [
        AppButton.primary(texts.databaseTryAgain, onPressed: onTryAgain),
      ],
      children: [
        Semantics(
          header: true,
          child: FitText(title, style: context.text.headline),
        ),
        Text(text, style: context.text.lead),
      ],
    );
  }
}
