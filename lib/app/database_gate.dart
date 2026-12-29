// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqlite_api.dart' show DatabaseException;

import '../data/bin/bin_store.dart';
import '../data/database_problem.dart';
import '../data/patience.dart';
import '../l10n/formats.dart';
import '../l10n/generated/app_localizations.dart';
import '../widgets/app_button.dart';
import '../widgets/app_page.dart';
import '../widgets/fit_text.dart';
import 'database_settings_store.dart';
import 'services.dart';
import 'settings.dart';
import 'stored.dart';
import 'theme.dart';

/// Opens the database and reads the settings before the app starts, and says
/// what to do if that fails. Until then language and look are those of the
/// phone, because what the user chose is in the database.
class DatabaseGate extends StatefulWidget {
  const DatabaseGate({
    required this.open,
    required this.app,
    this.takeCopy,
    super.key,
  });

  /// Throws a [DatabaseProblem] when it can't.
  final Future<AppServices> Function() open;

  /// Puts the newest copy in the place of a missing database; [open] comes
  /// right after. Throws a [DatabaseProblem] too.
  final Future<void> Function()? takeCopy;

  final Widget Function(AppServices services, AppSettings settings) app;

  @override
  State<DatabaseGate> createState() => _DatabaseGateState();
}

class _DatabaseGateState extends State<DatabaseGate> {
  AppServices? _services;
  AppSettings? _settings;
  DatabaseProblem? _problem;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Android can keep the app for days, and then it never starts anew.
    _lifecycle = AppLifecycleListener(onResume: _lookAtBin);
    unawaited(_open());
  }

  /// Erases what has been in the bin for its four weeks. The app does not wait
  /// for it, and if it fails, the next start tries again.
  Future<void> _lookAtBin() async {
    final services = _services;
    if (services == null) return;
    try {
      await BinStore(services.database, now: services.now).look();
    } catch (error, trace) {
      reportToConsole(error, trace);
    }
  }

  Future<void> _open({bool fromCopy = false}) async {
    try {
      if (fromCopy) await widget.takeCopy!();
      final services = await widget.open();
      final settings = await _settingsIn(services);
      if (mounted) {
        setState(() {
          _services = services;
          _settings = settings;
        });
        unawaited(_lookAtBin());
      } else {
        await services.database.close();
      }
    } on DatabaseProblem catch (problem) {
      // Only the kind, no data. The emulator check looks for this line.
      debugPrint('$problem');
      if (mounted) setState(() => _problem = problem);
    }
  }

  Future<AppSettings> _settingsIn(AppServices services) async {
    final database = services.database;
    try {
      return await AppSettings.load(DatabaseSettingsStore(database));
    } catch (error) {
      await database.close();
      throw DatabaseProblem(
        error is DatabaseException && isBusy(error)
            ? DatabaseProblemKind.busy
            : DatabaseProblemKind.damaged,
        error,
      );
    }
  }

  void _tryAgain({bool fromCopy = false}) {
    setState(() => _problem = null);
    unawaited(_open(fromCopy: fromCopy));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_services?.database.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch ((_services, _settings)) {
    (final services?, final settings?) => widget.app(services, settings),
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
        final problem => DatabaseProblemPage(
          problem.kind,
          copyMade: problem.copyMade,
          onTryAgain: _tryAgain,
          onTakeCopy: () => _tryAgain(fromCopy: true),
        ),
      },
    ),
  };
}

/// What happened, that nothing is lost, and what to do now.
class DatabaseProblemPage extends StatelessWidget {
  const DatabaseProblemPage(
    this.kind, {
    required this.onTryAgain,
    this.copyMade,
    this.onTakeCopy,
    super.key,
  });

  final DatabaseProblemKind kind;
  final VoidCallback onTryAgain;

  /// Both only for [DatabaseProblemKind.missing].
  final DateTime? copyMade;
  final VoidCallback? onTakeCopy;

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
      DatabaseProblemKind.missing => (
        texts.databaseMissingTitle,
        texts.databaseMissingText(
          Formats.of(context).dayAndYear(copyMade ?? DateTime.now()),
        ),
      ),
      DatabaseProblemKind.busy => (
        texts.databaseBusyTitle,
        texts.databaseBusyText,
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
        if (kind == DatabaseProblemKind.missing) ...[
          AppButton.primary(texts.databaseTakeCopy, onPressed: onTakeCopy),
          AppButton.secondary(texts.databaseTryAgain, onPressed: onTryAgain),
        ] else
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
