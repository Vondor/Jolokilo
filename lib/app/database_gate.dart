// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqlite_api.dart' show DatabaseException;

import '../data/backup/backups.dart';
import '../data/bin/bin_store.dart';
import '../data/database_problem.dart';
import '../data/patience.dart';
import '../features/backup/backup_texts.dart';
import '../features/backup/restore_page.dart';
import '../domain/model/moment.dart';
import '../l10n/generated/app_localizations.dart';
import '../platform/backup/backup_folder.dart';
import '../platform/backup/nextcloud_access.dart';
import '../widgets/app_button.dart';
import '../widgets/app_messages.dart';
import '../widgets/app_page.dart';
import '../widgets/fit_text.dart';
import '../widgets/tap_guard.dart';
import 'backup_job.dart';
import 'database_settings_store.dart';
import 'services.dart';
import 'settings.dart';
import 'stored.dart';
import 'theme.dart';

/// What the page for a database that can't be opened needs to get a backup
/// back: [Backups] without a database.
typedef Rescue = Future<(Backups, BackupFolder, NextcloudAccess)> Function();

/// Opens the database and reads the settings before the app starts, and says
/// what to do if that fails. It also puts a backup in its place, because then
/// no page may use the old one any more. Until then language and look are those of the
/// phone, because what the user chose is in the database.
class DatabaseGate extends StatefulWidget {
  const DatabaseGate({
    required this.open,
    required this.app,
    this.takeCopy,
    this.rescue,
    super.key,
  });

  /// Closes the app, puts [ready] in the place of everything on the phone and
  /// opens the app again, which then says how it went.
  static Future<void> restore(
    BuildContext context,
    Backups backups,
    ReadyRestore ready, {
    required bool isFromFolder,
    BackupPlaceKind place = BackupPlaceKind.folder,
    bool isVisit = false,
  }) => context.findAncestorStateOfType<_DatabaseGateState>()!._restore(
    backups,
    ready,
    isFromFolder: isFromFolder,
    place: place,
    isVisit: isVisit,
  );

  /// Throws a [DatabaseProblem] when it can't.
  final Future<AppServices> Function() open;

  /// Puts the newest copy in the place of a missing or damaged database;
  /// [open] comes right after. Throws a [DatabaseProblem] too.
  final Future<void> Function({required bool insteadOfDamaged})? takeCopy;

  final Rescue? rescue;

  final Widget Function(AppServices services, AppSettings settings) app;

  @override
  State<DatabaseGate> createState() => _DatabaseGateState();
}

class _DatabaseGateState extends State<DatabaseGate> {
  AppServices? _services;
  AppSettings? _settings;
  DatabaseProblem? _problem;

  /// How the last try to get a backup back went, for the problem page.
  RestoreNote? _note;
  var _isRestoring = false;

  /// Those of the app before a backup took its place.
  AppSettings? _before;

  /// For the pages before the app is there.
  final _taps = TapGuard();
  final _pages = GlobalKey<NavigatorState>();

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

  Future<void> _open({DatabaseProblemKind? copyFor}) async {
    try {
      if (copyFor != null) {
        await widget.takeCopy!(
          insteadOfDamaged: copyFor == DatabaseProblemKind.damaged,
        );
      }
      final services = await widget.open();
      final settings = await _settingsIn(services);
      if (mounted) {
        services.restoreNote = _note;
        setState(() {
          _services = services;
          _settings = settings;
          _isRestoring = false;
          _note = null;
        });
        unawaited(_lookAtBin());
      } else {
        await services.database.close();
      }
    } on DatabaseProblem catch (problem) {
      // Only the kind, no data. The emulator check looks for this line.
      debugPrint('$problem');
      if (mounted) {
        setState(() {
          _problem = problem;
          _isRestoring = false;
        });
      }
    }
  }

  Future<void> _restore(
    Backups backups,
    ReadyRestore ready, {
    required bool isFromFolder,
    required BackupPlaceKind place,
    required bool isVisit,
  }) async {
    if (_isRestoring) return;
    setState(() {
      _isRestoring = true;
      _before = _settings ?? _before;
      _services = null;
      _settings = null;
      _problem = null;
    });
    // The page for getting a backup back lies on the problem page.
    _pages.currentState?.popUntil((route) => route.isFirst);
    // Until no page is left that could use the old database.
    await WidgetsBinding.instance.endOfFrame;
    RestoreProblemKind? problem;
    BackupKey? unusedKey;
    try {
      unusedKey = await backups.restore(ready);
    } on RestoreProblem catch (error, trace) {
      reportToConsole(error, trace);
      problem = error.kind;
    }
    _note = RestoreNote(
      made: ready.made,
      plans: ready.plans,
      workouts: ready.workouts,
      weights: ready.weights,
      isFromFolder: isFromFolder,
      place: place,
      isVisit: isVisit,
      problem: problem,
      unusedKey: unusedKey,
    );
    await _open();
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

  void _tryAgain({DatabaseProblemKind? copyFor}) {
    setState(() {
      _problem = null;
      _note = null;
    });
    unawaited(_open(copyFor: copyFor));
  }

  /// A damaged file is still there, so nobody should replace it by accident.
  Future<void> _takeCopy(BuildContext context, DatabaseProblem problem) async {
    if (problem.kind == DatabaseProblemKind.damaged) {
      final texts = AppLocalizations.of(context);
      final yes = await askFirst(
        context,
        title: texts.databaseTakeCopyTitle,
        text: texts.databaseTakeCopyText(
          exactTime(context, Moment.here(problem.copyMade!)),
        ),
        yes: texts.databaseTakeCopy,
      );
      if (!yes || !mounted) return;
    }
    _tryAgain(copyFor: problem.kind);
  }

  Future<void> _rescue(BuildContext context) async {
    final navigator = Navigator.of(context);
    final (backups, folder, nextcloud) = await widget.rescue!();
    if (!navigator.mounted) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => RestorePage.rescue(backups, folder, nextcloud),
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _taps.dispose();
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
      themeMode: _before?.look.mode,
      locale: _before?.language.locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Empty while opening: the launch screen goes on without a flash.
      navigatorKey: _pages,
      navigatorObservers: [_taps],
      builder: (_, pages) => TapGuardArea(guard: _taps, child: pages!),
      home: switch (_problem) {
        null when _isRestoring => const RestoringPage(),
        null => const Scaffold(),
        final problem => Builder(
          builder: (context) => DatabaseProblemPage(
            problem.kind,
            copyMade: problem.copyMade,
            note: _note,
            onTryAgain: _tryAgain,
            onTakeCopy: widget.takeCopy == null
                ? null
                : () => unawaited(_takeCopy(context, problem)),
            onRescue: widget.rescue == null
                ? null
                : () => unawaited(_rescue(context)),
          ),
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
    this.onRescue,
    this.note,
    super.key,
  });

  final DatabaseProblemKind kind;
  final VoidCallback onTryAgain;

  /// Both for a database that is missing or damaged, if there is a copy.
  final DateTime? copyMade;
  final VoidCallback? onTakeCopy;

  /// Gets a backup from elsewhere instead, for the same two.
  final VoidCallback? onRescue;

  /// Says why getting a backup back did not work.
  final RestoreNote? note;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final copyMade = this.copyMade;
    final copyTime = copyMade == null
        ? ''
        : exactTime(context, Moment.here(copyMade));
    final canReplace =
        kind == DatabaseProblemKind.damaged ||
        kind == DatabaseProblemKind.missing;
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
        texts.databaseMissingText(copyTime),
      ),
      DatabaseProblemKind.busy => (
        texts.databaseBusyTitle,
        texts.databaseBusyText,
      ),
      // openAppFirst is only for parts beside the app and never gets here.
      DatabaseProblemKind.damaged || DatabaseProblemKind.openAppFirst => (
        texts.databaseDamagedTitle,
        copyMade == null
            ? texts.databaseDamagedText
            : '${texts.databaseDamagedText}\n\n'
                  '${texts.databaseDamagedCopyText(copyTime)}',
      ),
    };
    return AppPage(
      back: false,
      padding: const EdgeInsets.fromLTRB(AppSizes.page, 40, AppSizes.page, 16),
      footer: [
        // First what changes nothing. A file that is gone does not come back.
        if (kind != DatabaseProblemKind.missing)
          AppButton.primary(texts.databaseTryAgain, onPressed: onTryAgain),
        if (canReplace && copyMade != null && onTakeCopy != null)
          if (kind == DatabaseProblemKind.missing)
            AppButton.primary(texts.databaseTakeCopy, onPressed: onTakeCopy)
          else
            AppButton.secondary(texts.databaseTakeCopy, onPressed: onTakeCopy),
        if (canReplace && onRescue != null)
          AppButton.secondary(texts.backupGetBack, onPressed: onRescue),
        if (kind == DatabaseProblemKind.missing)
          AppButton.quiet(texts.databaseTryAgain, onPressed: onTryAgain),
      ],
      children: [
        Semantics(
          header: true,
          child: FitText(title, style: context.text.headline),
        ),
        if (note?.problem case final problem?)
          Semantics(
            liveRegion: true,
            child: Text(
              '${texts.backupNotUsed}. ${texts.whyNotBack(problem, note!.place)}',
              style: context.text.body.copyWith(color: context.colors.warning),
            ),
          ),
        Text(text, style: context.text.lead),
      ],
    );
  }
}
