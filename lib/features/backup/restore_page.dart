// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/database_gate.dart';
import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/backup/backups.dart';
import '../../data/home/home_queries.dart';
import '../../domain/model/moment.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/backup/backup_folder.dart';
import '../../platform/backup/backup_place.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_radio_row.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/tap_guard.dart';
import 'backup_password_page.dart';
import 'backup_texts.dart';
import 'backup_warning.dart';
import 'pick_folder.dart';

/// Picture 6.4: the backups in the folder and the copies on the phone, and
/// taking one of them. Also the first page of a new phone leads here, and the
/// page that says that the database can't be opened.
class RestorePage extends StatefulWidget {
  const RestorePage({super.key}) : _backups = null, _folder = null;

  /// Without the services of the app, because there is no database.
  const RestorePage.rescue(
    Backups this._backups,
    BackupFolder this._folder, {
    super.key,
  });

  final Backups? _backups;
  final BackupFolder? _folder;

  @override
  State<RestorePage> createState() => _RestorePageState();
}

extension on FoundBackup {
  bool get canBeUsed =>
      state == BackupState.good || state == BackupState.locked;
}

/// Something that can be taken.
typedef _Choice = ({FoundBackup? backup, EarlierState? earlier});

class _RestorePageState extends State<RestorePage> {
  /// Null while the database can't be opened.
  late final AppServices? _services = widget._backups == null
      ? context.services
      : null;
  late final Backups? _backups = widget._backups ?? _services!.backup.backups;

  /// The user picked another folder here, only to look.
  var _hasPicked = false;
  BackupFolder get _folder =>
      widget._folder ??
      (_hasPicked ? _services!.backup.folderToLook : _services!.backup.folder);

  bool get _isRescue => _services == null;

  var _isLoading = true;
  var _loads = 0;

  /// Nothing was ever stored on this phone, so nothing can be replaced.
  var _isEmptyPhone = false;

  /// The workout that has to be finished first.
  String? _runningWorkout;
  String? _name;
  PlaceProblem? _problem;
  var _found = <FoundBackup>[];
  var _earlier = <EarlierState>[];

  /// The backups of this phone, if any of them is in the list.
  String? _ownSeries;

  /// Some are not of this phone, or nobody knows any more which ones are: that
  /// is so after a backup was taken, until the next one is made.
  var _marksOthers = false;

  _Choice? _chosen;
  var _showsAll = false;
  var _isChecking = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    if (_hasPicked) unawaited(_services!.backup.endVisit());
    super.dispose();
  }

  Future<void> _load() async {
    final load = ++_loads;
    setState(() {
      _isLoading = true;
      _problem = null;
    });
    var isEmptyPhone = false;
    String? running;
    String? name;
    PlaceProblem? problem;
    var found = <FoundBackup>[];
    var earlier = <EarlierState>[];
    String? ownSeries;
    try {
      if (_services case final services?) {
        isEmptyPhone = await isFirstStart(services.database);
        running = await _running(services);
      }
      if (running == null && _backups != null) {
        earlier = await _backups.earlierStates();
        name = await _folder.name();
        if (name != null) found = await _backups.list(_folder);
        ownSeries = await _backups.ownSeries();
      }
    } on PlaceException catch (error, trace) {
      reportToConsole(error, trace);
      problem = error.problem;
    } catch (error, trace) {
      reportToConsole(error, trace);
      problem = PlaceProblem.failed;
    }
    if (!mounted || load != _loads) return;
    TapGuard.of(context)?.changed();
    final good = found.where((it) => it.canBeUsed);
    final own = good.where((it) => it.series == ownSeries).firstOrNull;
    setState(() {
      _isLoading = false;
      _isEmptyPhone = isEmptyPhone;
      _runningWorkout = running;
      _name = name;
      _problem = problem;
      _found = found;
      _earlier = earlier;
      _showsAll = false;
      _ownSeries = own?.series;
      _marksOthers = switch (ownSeries) {
        // A new phone has none, and without a database nobody can say it.
        null =>
          !_isRescue &&
              !isEmptyPhone &&
              {for (final it in good) it.series}.length > 1,
        _ => good.any((it) => it.series != ownSeries),
      };
      // Never by itself one of another phone if there is one of this.
      _chosen = switch (own ?? good.firstOrNull) {
        null => null,
        final newest => (backup: newest, earlier: null),
      };
    });
  }

  /// One without any set is on no page, and nothing is lost with it.
  static Future<String?> _running(AppServices services) async {
    final view = await services.workouts.running();
    if (view == null) return null;
    if (!view.isEmpty) return view.workout.id;
    await services.workouts.finish(view.workout.id);
    return null;
  }

  Future<void> _pick() async {
    if (_services != null) {
      final isPicked = await pickBackupFolder(context);
      if (!isPicked || !mounted) return;
      _hasPicked = true;
      return await _load();
    }
    FolderChoice choice;
    try {
      choice = await _folder.choose();
    } on PlaceException catch (error, trace) {
      reportToConsole(error, trace);
      choice = FolderChoice.failed;
    }
    if (mounted && isFolderChosen(context, choice)) await _load();
  }

  Future<void> _use(_Choice choice) async {
    if (_isChecking) return;
    setState(() => _isChecking = true);
    final backups = _backups!;
    try {
      final ReadyRestore? ready;
      ({int plans, int workouts, int weights})? here;
      try {
        ready = switch (choice) {
          (earlier: final earlier?, backup: _) => await backups.prepareEarlier(
            earlier,
          ),
          (:final backup, earlier: _) => await _prepare(backup!.name),
        };
        if (ready == null) return;
        if (!_isRescue) here = await backups.contentHere();
      } on RestoreProblem catch (error, trace) {
        reportToConsole(error, trace);
        if (!mounted) return;
        if (error.kind == RestoreProblemKind.workoutRunning) {
          return await _load();
        }
        return await _say(error.kind);
      }
      if (!mounted) return await backups.discard(ready);
      if (!_isEmptyPhone && !await _ask(ready, here)) {
        return await backups.discard(ready);
      }
      if (!mounted) return await backups.discard(ready);
      // From here on this page is gone.
      await DatabaseGate.restore(
        context,
        backups,
        ready,
        isFromFolder: choice.backup != null,
        isVisit: _hasPicked && !_isRescue && _services!.backup.isOn,
      );
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  /// Null if a password is needed and the user does not give it.
  Future<ReadyRestore?> _prepare(String name) async {
    final backups = _backups!;
    try {
      return await backups.prepare(_folder, name);
    } on RestoreProblem catch (error) {
      if (error.kind != RestoreProblemKind.passwordNeeded) rethrow;
    }
    if (!mounted) return null;
    return await openWithPassword(
      context,
      open: (typed) async => await backups.prepare(
        _folder,
        name,
        password: await backups.preparePassword(typed),
      ),
      discard: backups.discard,
    );
  }

  Future<bool> _ask(
    ReadyRestore ready,
    ({int plans, int workouts, int weights})? here,
  ) {
    final texts = AppLocalizations.of(context);
    return askFirst(
      context,
      title: _isRescue ? texts.backupUseTitle : texts.backupReplaceTitle,
      text: [
        if (here != null)
          texts.backupReplaceHere(
            texts.backupHolds(here.workouts, here.plans, here.weights),
          ),
        texts.backupReplaceBy(
          exactTime(context, ready.made),
          texts.backupHolds(ready.workouts, ready.plans, ready.weights),
        ),
        texts.backupReplaceNewer,
        if (_isRescue) texts.backupKeepsDamaged else texts.backupKeepsCopy,
      ].join('\n\n'),
      yes: _isRescue ? texts.backupUse : texts.backupReplaceYes,
      no: _isRescue ? null : texts.backupReplaceNo,
      danger: !_isRescue,
    );
  }

  Future<void> _say(RestoreProblemKind problem) async {
    final texts = AppLocalizations.of(context);
    await showAppSheet<void>(
      context,
      title: texts.backupNotUsed,
      children: (context) => [
        Text(texts.whyNotBack(problem), style: context.text.body),
        Text(texts.backupNothingChanged, style: context.text.body),
        AppButton.primary(
          texts.commonDone,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
    if (mounted) await _load();
  }

  Future<void> _goToWorkout() async {
    await AppRoute.workout.open<void>(context, argument: _runningWorkout);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final name = _name;
    if (_isLoading) {
      return AppPage(
        title: texts.backupGetBack,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(texts.backupLooking, style: context.text.lead),
          ),
        ],
      );
    }
    if (_runningWorkout != null) {
      return AppPage(
        title: texts.backupGetBack,
        footer: [
          AppButton.primary(texts.backupToWorkout, onPressed: _goToWorkout),
        ],
        children: [
          AppBox(
            children: [
              WarningTitle(texts.backupWorkoutRunsTitle),
              Text(texts.backupWorkoutRuns, style: context.text.body),
            ],
          ),
        ],
      );
    }
    final problem = _problem;
    final chosen = _chosen;
    return AppPage(
      title: texts.backupGetBack,
      bottom: [
        if (chosen != null && !_isEmptyPhone && !_isRescue)
          AppBox(
            children: [
              WarningTitle(texts.backupReplaces),
              Text(texts.backupReplacesText, style: context.text.body),
            ],
          ),
      ],
      footer: [
        if (chosen != null)
          AppButton.primary(
            _isChecking ? texts.backupChecking : texts.backupUse,
            onPressed: _isChecking ? null : () => unawaited(_use(chosen)),
          )
        else if (problem != null && problem != PlaceProblem.gone)
          AppButton.primary(texts.backupTryAgain, onPressed: _load),
        if (chosen == null)
          if (problem != null && problem != PlaceProblem.gone)
            AppButton.secondary(texts.backupPickOther, onPressed: _pick)
          else
            AppButton.primary(
              problem == PlaceProblem.gone
                  ? texts.backupPickAgain
                  : name == null
                  ? texts.backupPick
                  : texts.backupPickOther,
              onPressed: _pick,
            )
        else
          AppButton.secondary(
            texts.commonCancel,
            onPressed: _isChecking ? null : () => Navigator.pop(context),
          ),
      ],
      children: [
        if (problem != null)
          AppBox(
            children: [
              WarningTitle(texts.backupNoListTitle),
              Text(texts.whyNoList(problem, name), style: context.text.body),
            ],
          )
        else if (name == null) ...[
          FitText(texts.backupPickTitle, style: context.text.headline),
          Text(texts.backupPickText, style: context.text.lead),
          Text(texts.backupPickNewPhone, style: context.text.lead),
        ] else if (_found.isEmpty)
          AppBox(
            children: [
              Semantics(
                header: true,
                child: FitText(
                  texts.backupEmptyTitle(texts.folderNamed(name)),
                  style: context.text.boxTitle,
                ),
              ),
              Text(texts.backupEmptyText, style: context.text.body),
            ],
          )
        else ...[
          FitText(texts.folderNamed(name), style: context.text.bodyMuted),
          _list(context, texts),
        ],
        // A folder picked only for this can be the wrong one.
        if (chosen != null)
          AppButton.quiet(
            name == null ? texts.backupPick : texts.backupPickOther,
            accent: true,
            onPressed: _isChecking ? null : _pick,
          ),
        if (_earlier.isNotEmpty) ..._copies(context, texts),
      ],
    );
  }

  Widget _list(BuildContext context, AppLocalizations texts) {
    // Up to the third that can be used.
    var good = 0;
    final few = 1 + _found.indexWhere((it) => it.canBeUsed && ++good == 3);
    final shown = _showsAll || few == 0
        ? _found.length
        : min(max(few, _firstOwn + 1), _found.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final backup in _found.take(shown)) _row(context, texts, backup),
        if (shown < _found.length)
          AppButton.quiet(
            texts.backupShowAll(_found.length),
            accent: true,
            onPressed: () => setState(() => _showsAll = true),
          ),
      ],
    );
  }

  /// The one that is chosen at first is never hidden. -1 without.
  int get _firstOwn => _ownSeries == null
      ? -1
      : _found.indexWhere((it) => it.canBeUsed && it.series == _ownSeries);

  Widget _row(BuildContext context, AppLocalizations texts, FoundBackup it) {
    final now = _services?.now() ?? Moment.now();
    return AppRadioRow(
      title: it.made == null
          ? it.name
          : backupTime(context, it.made!, now: now),
      sub: switch (it.state) {
        BackupState.good || BackupState.locked => [
          texts.backupHolds(it.workouts!, it.plans!),
          if (_marksOthers && it.series != _ownSeries)
            texts.backupFromElsewhere,
          if (it.state == BackupState.locked) texts.backupRowLocked,
        ].join('\n'),
        BackupState.newer => texts.backupIsNewer,
        BackupState.damaged => texts.backupRowDamaged,
        null => texts.backupRowNotRead,
      },
      chosen: _chosen?.backup == it,
      canBeUsed: it.canBeUsed,
      onTap: !it.canBeUsed || _isChecking
          ? null
          : () => setState(() => _chosen = (backup: it, earlier: null)),
    );
  }

  /// The way back to what was there before.
  List<Widget> _copies(BuildContext context, AppLocalizations texts) {
    final now = _services?.now() ?? Moment.now();
    return [
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Semantics(
          header: true,
          child: FitText(
            texts.backupCopiesTitle,
            style: context.text.sectionTitle,
          ),
        ),
      ),
      Text(texts.backupCopiesText, style: context.text.bodyMuted),
      Column(
        children: [
          for (final it in _earlier)
            AppRadioRow(
              title: backupTime(context, Moment.here(it.made), now: now),
              sub: it.plans == null
                  ? texts.backupRowDamaged
                  : texts.backupHolds(it.workouts!, it.plans!, it.weights!),
              chosen: _chosen?.earlier == it,
              canBeUsed: it.plans != null,
              onTap: it.plans == null || _isChecking
                  ? null
                  : () => setState(() => _chosen = (backup: null, earlier: it)),
            ),
        ],
      ),
    ];
  }
}

/// While the backup takes its place, which can take a few seconds.
class RestoringPage extends StatelessWidget {
  const RestoringPage({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      back: false,
      spread: true,
      children: [
        Semantics(
          liveRegion: true,
          child: Column(
            spacing: AppSizes.gap,
            children: [
              FitText(
                texts.backupRestoring,
                textAlign: TextAlign.center,
                style: context.text.headline,
              ),
              FitText(
                texts.backupRestoringText,
                textAlign: TextAlign.center,
                style: context.text.lead,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
