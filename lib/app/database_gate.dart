// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/database_problem.dart';
import '../l10n/generated/app_localizations.dart';
import 'theme.dart';

/// Opens the database before the app, and says what to do if that fails.
class DatabaseGate extends StatefulWidget {
  const DatabaseGate({required this.open, required this.app, super.key});

  /// Throws a [DatabaseProblem] when it can't.
  final Future<JolokiloDatabase> Function() open;

  final Widget Function(JolokiloDatabase database) app;

  @override
  State<DatabaseGate> createState() => _DatabaseGateState();
}

class _DatabaseGateState extends State<DatabaseGate> {
  JolokiloDatabase? _database;
  DatabaseProblemKind? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final database = await widget.open();
      if (mounted) {
        setState(() => _database = database);
      } else {
        await database.close();
      }
    } on DatabaseProblem catch (problem) {
      // Only the kind, no data. The emulator check looks for this line.
      debugPrint('$problem');
      if (mounted) setState(() => _problem = problem.kind);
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
  Widget build(BuildContext context) => switch (_database) {
    final database? => widget.app(database),
    null => MaterialApp(
      title: 'Jolokilo',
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
    final styles = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: styles.headlineSmall),
                ),
                const SizedBox(height: 16),
                Text(text, style: styles.bodyLarge),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: onTryAgain,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  child: Text(texts.databaseTryAgain),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
