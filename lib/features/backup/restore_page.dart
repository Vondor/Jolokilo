// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/backup_job.dart';
import '../../app/database_gate.dart';
import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/backup/backups.dart';
import '../../data/home/home_queries.dart';
import '../../domain/model/moment.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/backup/backup_folder.dart';
import '../../platform/backup/backup_place.dart';
import '../../platform/backup/nextcloud_access.dart';
import '../../platform/backup/nextcloud_search.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_radio_row.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/tap_guard.dart';
import 'backup_password_page.dart';
import 'backup_texts.dart';
import 'backup_warning.dart';
import 'nextcloud_folder_page.dart';
import 'nextcloud_page.dart';
import 'pick_folder.dart';
import 'pick_place.dart';

/// Picture 6.4: the backups in the folder or the Nextcloud and the copies on the phone, and
/// taking one of them. Also the first page of a new phone leads here, and the
/// page that says that the database can't be opened.
class RestorePage extends StatefulWidget {
  const RestorePage({super.key})
    : _backups = null,
      _folder = null,
      _nextcloud = null;

  /// Without the services of the app, because there is no database.
  const RestorePage.rescue(
    Backups this._backups,
    BackupFolder this._folder,
    NextcloudAccess this._nextcloud, {
    super.key,
  });

  final Backups? _backups;
  final BackupFolder? _folder;
  final NextcloudAccess? _nextcloud;

  @override
  State<RestorePage> createState() => _RestorePageState();
}

extension on FoundBackup {
  bool get canBeUsed =>
      state == null && isUnread ||
      state == BackupState.good ||
      state == BackupState.locked;
}

/// The backups in the folder of the Nextcloud, or the folders to pick from.
typedef _InNextcloud = ({
  List<FoundBackup> found,
  List<FoundFolder> folders,
  bool noSearch,
  bool isOnlyOne,
});

/// Something that can be taken.
typedef _Choice = ({FoundBackup? backup, EarlierState? earlier});

class _RestorePageState extends State<RestorePage> {
  /// Null while the database can't be opened.
  late final AppServices? _services = widget._backups == null
      ? context.services
      : null;
  late final Backups? _backups = widget._backups ?? _services!.backup.backups;
  BackupFolder get _folder =>
      widget._folder ??
      (_pickedKind == BackupPlaceKind.folder
          ? _services!.backup.folderToLook
          : _services!.backup.folder);

  late final NextcloudAccess _nextcloud =
      widget._nextcloud ?? _services!.backup.nextcloud;

  bool get _isRescue => _services == null;

  /// Where the list is from. It need not be where the backups go: with a folder
  /// for them, one can still come from a Nextcloud.
  var _kind = BackupPlaceKind.folder;

  /// Picked on this page.
  BackupPlaceKind? _pickedKind;

  /// Whether there is anywhere to look.
  var _hasPlace = false;

  /// What [Backups.prepare] found in files of a Nextcloud, where the list tells
  /// only their names.
  final _checked = <String, BackupState>{};

  /// The sign-ins this page knows, see [DistantPlace.mark]. Null until it has
  /// looked: from then on it hears of a new one.
  Set<String>? _signIns;

  /// The page for the address is open: what comes of it is its answer.
  var _isSigningIn = false;

  /// Just signed in, perhaps to look for others than those that are known.
  var _isNewSignIn = false;

  /// The user typed the folder: what is there counts, and nothing is searched.
  var _isTyped = false;

  /// The app itself changes the folder of the Nextcloud: no new sign-in.
  var _isSettingFolder = false;

  /// There are backups in several folders of the Nextcloud: the user has to say
  /// which one. The one with the newest first.
  var _folders = <FoundFolder>[];

  /// The Nextcloud has just said that there are backups in no other folder.
  var _isOnlyOne = false;

  /// The Nextcloud can't search, so nobody knows whether there are any, or any
  /// others. That can be from an earlier visit of this page.
  var _noSearch = false;

  /// It was this page that tried it. Until the next sign-in it does not again.
  var _hasTriedSearch = false;

  /// The user wants another folder than the only one that was found.
  var _wantsOther = false;

  bool get _isCloud => _kind == BackupPlaceKind.nextcloud;
  BackupPlace get _place => _isCloud ? _nextcloud.place : _folder;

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
    _nextcloud.removeListener(_hear);
    // What was picked only for this page, while the backups go elsewhere.
    if (_services case final services?) unawaited(services.backup.endVisit());
    super.dispose();
  }

  /// The yes for a sign-in that began earlier can come while this page is open.
  void _hear() {
    final mark = _nextcloud.place.mark;
    if (!mounted || _isSigningIn || _isChecking || mark.isEmpty) return;
    if (!_signIns!.add(mark) || _isSettingFolder) return;
    _checked.clear();
    _isNewSignIn = true;
    _isTyped = _hasTriedSearch = _wantsOther = false;
    _pickedKind = BackupPlaceKind.nextcloud;
    unawaited(_load());
  }

  Future<BackupPlaceKind> _kindNow() async {
    if (_pickedKind case final picked?) return picked;
    if (_services case final services?) return services.backup.place;
    return _nextcloud.isSignedIn && await _folder.name() == null
        ? BackupPlaceKind.nextcloud
        : BackupPlaceKind.folder;
  }

  Future<List<FoundBackup>> _look(BackupPlaceKind kind) async => [
    if (kind == BackupPlaceKind.folder)
      ...await _backups!.list(_folder)
    else
      for (final it in await _backups!.glance(_nextcloud.place))
        if (_checked[it.name] case final state?)
          FoundBackup(
            name: it.name,
            bytes: it.bytes,
            state: state,
            made: it.made,
            series: it.series,
          )
        else
          it,
  ];

  /// The backups in the Nextcloud. On a new phone nobody has to know in which
  /// folder they are: the app looks for it. If there are several with backups,
  /// those are the answer.
  Future<_InNextcloud> _lookInNextcloud() async {
    var found = <FoundBackup>[];
    PlaceException? missing;
    if (_isTyped || _nextcloud.knowsPlaceFolder && !_isNewSignIn) {
      try {
        found = await _look(BackupPlaceKind.nextcloud);
      } on PlaceException catch (error) {
        if (error.problem != PlaceProblem.missing) rethrow;
        missing = error;
      }
      if (found.isNotEmpty || _isTyped && missing == null) {
        return (
          found: found,
          folders: const <FoundFolder>[],
          noSearch: _nextcloud.hasSearchFailed,
          isOnlyOne: false,
        );
      }
    }
    var folders = <FoundFolder>[];
    var noSearch = false;
    try {
      folders = [
        for (final it in await _nextcloud.findFolders())
          if (it.names.any((name) => Backups.timeOf(name) != null)) it,
      ]..sort((a, b) => _newestIn(b).compareTo(_newestIn(a)));
    } on PlaceException catch (error, trace) {
      // Whatever it is, the folder that is known may open all the same. If not,
      // that says what is wrong.
      reportToConsole(error, trace);
      noSearch = _hasTriedSearch = true;
    }
    if (folders.length > 1) {
      return (
        found: found,
        folders: folders,
        noSearch: false,
        isOnlyOne: false,
      );
    }
    if (folders case [final only]) {
      await _lookInto(only.path);
    } else if (missing != null) {
      throw missing;
    }
    return (
      // Also if none was found: it says so if the app may not see any files.
      found: await _look(BackupPlaceKind.nextcloud),
      folders: const <FoundFolder>[],
      noSearch: noSearch,
      isOnlyOne: !noSearch,
    );
  }

  /// By the names of the files. Every folder here has one with a time.
  static int _newestIn(FoundFolder folder) => [
    for (final name in folder.names)
      ?Backups.timeOf(name)?.utc.millisecondsSinceEpoch,
  ].reduce(max);

  Future<void> _lookInto(String folder) async {
    _isSettingFolder = true;
    try {
      await _nextcloud.lookInto(folder);
    } finally {
      _isSettingFolder = false;
    }
  }

  Future<void> _pickNextcloudFolder(FoundFolder folder) async {
    await _lookInto(folder.path);
    _isTyped = true;
    if (mounted) await _load();
  }

  /// To the folders there are, and if the app knows of no other one, to the page
  /// where the user types it.
  Future<void> _pickAgain() async {
    // Two taps in one frame would come back here twice.
    if (_wantsOther && _isLoading) return;
    _wantsOther = true;
    if (!_hasTriedSearch) {
      final before = _nextcloud.placeFolder;
      _isNewSignIn = true;
      _isTyped = false;
      _checked.clear();
      await _load();
      if (!mounted || _problem != null || _folders.isNotEmpty) return;
      if (_nextcloud.placeFolder != before) return;
    }
    await _typeFolder();
  }

  Future<void> _typeFolder() async {
    // Two taps in one frame: that page is open already.
    if (_isSettingFolder) return;
    _isSettingFolder = true;
    final isTyped = await typeNextcloudFolder(context, _nextcloud);
    _isSettingFolder = false;
    if (!isTyped || !mounted) return;
    _checked.clear();
    _isTyped = true;
    await _load();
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
    var kind = _kind;
    var hasPlace = false;
    PlaceProblem? problem;
    var found = <FoundBackup>[];
    var folders = <FoundFolder>[];
    var noSearch = false;
    var isOnlyOne = false;
    var earlier = <EarlierState>[];
    String? ownSeries;
    try {
      if (_services case final services?) {
        isEmptyPhone = await isFirstStart(services.database);
        running = await _running(services);
      }
      if (running == null && _backups != null) {
        earlier = await _backups.earlierStates();
        await _nextcloud.read();
        if (!mounted) return;
        if (_signIns == null) _nextcloud.addListener(_hear);
        (_signIns ??= {}).addAll([
          _nextcloud.place.mark,
          _nextcloud.backupPlace.mark,
        ]);
        kind = await _kindNow();
        if (kind == BackupPlaceKind.folder) {
          name = await _folder.name();
          hasPlace = name != null;
        } else {
          // Without a sign-in the place says that it is gone.
          hasPlace = true;
        }
        if (kind == BackupPlaceKind.nextcloud) {
          (:found, :folders, :noSearch, :isOnlyOne) = await _lookInNextcloud();
        } else if (hasPlace) {
          found = await _look(kind);
        }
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
    bool isOwn(FoundBackup it) => _isOf(ownSeries, it);
    final own = good.where(isOwn).firstOrNull;
    setState(() {
      _isLoading = false;
      _isEmptyPhone = isEmptyPhone;
      _runningWorkout = running;
      _name = name;
      _kind = kind;
      _hasPlace = hasPlace;
      _problem = problem;
      _found = found;
      _folders = folders;
      _noSearch = noSearch;
      _isOnlyOne = isOnlyOne;
      if (problem == null) _isNewSignIn = false;
      _earlier = earlier;
      _showsAll = false;
      _ownSeries = own == null ? null : ownSeries;
      _marksOthers = switch (ownSeries) {
        // A new phone has none, and without a database nobody can say it.
        null =>
          !_isRescue &&
              !isEmptyPhone &&
              {for (final it in good) it.series}.length > 1,
        _ => !good.every(isOwn),
      };
      // Never by itself one of another phone if there is one of this.
      _chosen = switch (folders.isEmpty ? own ?? good.firstOrNull : null) {
        null => null,
        final newest => (backup: newest, earlier: null),
      };
    });
  }

  /// The name of a file has only the beginning of its series.
  static bool _isOf(String? series, FoundBackup it) =>
      series != null && it.series != null && series.startsWith(it.series!);

  /// One without any set is on no page, and nothing is lost with it.
  static Future<String?> _running(AppServices services) async {
    final view = await services.workouts.running();
    if (view == null) return null;
    if (!view.isEmpty) return view.workout.id;
    await services.workouts.finish(view.workout.id);
    return null;
  }

  /// Asks for the place first.
  Future<void> _pickOther() async {
    final kind = await askForPlace(
      context,
      title: AppLocalizations.of(context).backupPickTitle,
      toGetBack: true,
    );
    if (kind != null && mounted) await _pick(kind);
  }

  Future<void> _pick(BackupPlaceKind kind) async => switch (kind) {
    BackupPlaceKind.folder => _pickFolder(),
    BackupPlaceKind.nextcloud => _signIn(),
  };

  /// A backup that is on stays where it is.
  Future<void> _signIn({bool again = false}) async {
    _isSigningIn = true;
    final isIn = await signInToNextcloud(
      context,
      turnOn: false,
      again: again,
      rescue: widget._nextcloud,
    );
    _isSigningIn = false;
    if (!isIn) return;
    _checked.clear();
    // The same place again is where it was.
    _isNewSignIn = !again;
    _isTyped = _hasTriedSearch = _wantsOther = false;
    // Nobody could tell which of them the backup was from.
    if (_isRescue) await _forgetFolder();
    _pickedKind = BackupPlaceKind.nextcloud;
    if (mounted) await _load();
  }

  Future<void> _forgetFolder() async {
    try {
      await _folder.forget();
    } on PlaceException catch (error, trace) {
      reportToConsole(error, trace);
    }
  }

  Future<void> _pickFolder() async {
    if (_services != null) {
      if (await pickBackupFolder(context) && mounted) {
        _checked.clear();
        _pickedKind = BackupPlaceKind.folder;
        await _load();
      }
      return;
    }
    FolderChoice choice;
    try {
      choice = await _folder.choose();
    } on PlaceException catch (error, trace) {
      reportToConsole(error, trace);
      choice = FolderChoice.failed;
    }
    if (!mounted || !isFolderChosen(context, choice)) return;
    unawaited(_nextcloud.leave());
    _checked.clear();
    _pickedKind = BackupPlaceKind.folder;
    await _load();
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
        if (choice.backup case FoundBackup(:final name, isUnread: true)) {
          if (error.kind case RestoreProblemKind.damaged) {
            _checked[name] = BackupState.damaged;
          } else if (error.kind case RestoreProblemKind.newer) {
            _checked[name] = BackupState.newer;
          }
        }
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
        place: _kind,
        // The backup that is on does not go there.
        isVisit:
            (_pickedKind != null || _isCloud && _nextcloud.isVisiting) &&
            (_services?.backup.isOn ?? false),
      );
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  /// Null if a password is needed and the user does not give it.
  Future<ReadyRestore?> _prepare(String name) async {
    final backups = _backups!;
    try {
      return await backups.prepare(_place, name);
    } on RestoreProblem catch (error) {
      if (error.kind != RestoreProblemKind.passwordNeeded) rethrow;
    }
    if (!mounted) return null;
    return await openWithPassword(
      context,
      open: (typed) async => await backups.prepare(
        _place,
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
        FitText(
          texts.whyNotBack(problem, _kind, folder: _nextcloud.placeFolder),
          style: context.text.body,
        ),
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
    final place = _isCloud
        ? texts.nextcloudNamed(_nextcloud.placeServer, _nextcloud.placeFolder)
        : texts.folderNamed(_name);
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
        else if (problem == PlaceProblem.gone)
          AppButton.primary(
            _isCloud ? texts.cloudSignInAgain : texts.backupPickToLook,
            onPressed: () =>
                unawaited(_isCloud ? _signIn(again: true) : _pickFolder()),
          )
        else if (_isCloud &&
            (problem == PlaceProblem.missing ||
                problem == PlaceProblem.noFolder ||
                problem == null && _found.isEmpty && _folders.isEmpty))
          AppButton.primary(
            texts.cloudFolderType,
            onPressed: () => unawaited(_typeFolder()),
          )
        else if (problem != null)
          AppButton.primary(texts.backupTryAgain, onPressed: _load),
        if (chosen == null) ...[
          if (_hasPlace)
            AppButton.secondary(texts.backupPickOther, onPressed: _pickOther),
        ] else
          AppButton.secondary(
            texts.commonCancel,
            onPressed: _isChecking ? null : () => Navigator.pop(context),
          ),
      ],
      children: [
        if (problem != null)
          AppBox(
            children: [
              WarningTitle(
                _isCloud ? texts.cloudNoListTitle : texts.backupNoListTitle,
              ),
              FitText(
                texts.whyNoList(
                  problem,
                  _kind,
                  folder: _isCloud ? _nextcloud.placeFolder : _name,
                ),
                style: context.text.body,
              ),
            ],
          )
        else if (!_hasPlace) ...[
          FitText(texts.backupPickTitle, style: context.text.headline),
          PlaceRows(toGetBack: true, onPick: (kind) => unawaited(_pick(kind))),
          Text(texts.backupPickText, style: context.text.bodyMuted),
        ] else if (_folders.isNotEmpty) ...[
          Semantics(
            header: true,
            child: FitText(
              texts.cloudFoldersTitle,
              style: context.text.headline,
            ),
          ),
          Text(texts.cloudFoldersText, style: context.text.lead),
          _folderRows(context, texts),
        ] else if (_found.isEmpty) ...[
          if (_isCloud) FitText(place, style: context.text.bodyMuted),
          AppBox(
            children: [
              Semantics(
                header: true,
                child: FitText(
                  !_isCloud
                      ? texts.backupEmptyTitle(place)
                      : _noSearch
                      ? texts.cloudNoSearchTitle
                      : _isTyped
                      ? texts.backupEmptyTitle(
                          shownPath(_nextcloud.placeFolder),
                        )
                      : texts.cloudEmptyTitle,
                  style: context.text.boxTitle,
                ),
              ),
              // Of a folder that was typed the title says it all.
              if (!_isCloud || _noSearch || !_isTyped)
                Text(
                  !_isCloud
                      ? texts.backupEmptyText
                      : _noSearch
                      ? texts.cloudNoSearchText(
                          shownPath(_nextcloud.placeFolder),
                        )
                      : texts.cloudEmptyText,
                  style: context.text.body,
                ),
            ],
          ),
        ] else ...[
          FitText(place, style: context.text.bodyMuted),
          if (_isCloud && _noSearch)
            Text(texts.cloudOnlyHere, style: context.text.body),
          _list(context, texts),
        ],
        if (_isCloud &&
            problem == null &&
            _found.isNotEmpty &&
            (!_isOnlyOne || _wantsOther))
          AppButton.quiet(
            texts.cloudFolderOther,
            accent: true,
            onPressed: _isChecking ? null : () => unawaited(_pickAgain()),
          ),
        // A place picked only for this can be the wrong one.
        if (chosen != null && _hasPlace)
          AppButton.quiet(
            texts.backupPickOther,
            accent: true,
            onPressed: _isChecking ? null : _pickOther,
          ),
        if (_earlier.isNotEmpty) ..._copies(context, texts),
      ],
    );
  }

  Widget _folderRows(BuildContext context, AppLocalizations texts) {
    final now = _services?.now() ?? Moment.now();
    return Column(
      children: [
        for (final (index, folder) in _folders.indexed)
          AppRow(
            title: shownPath(folder.path),
            sub: [
              texts.cloudFolderNewest(
                backupTime(
                  context,
                  Moment(
                    DateTime.fromMillisecondsSinceEpoch(
                      _newestIn(folder),
                      isUtc: true,
                    ),
                    offsetMinutes: 0,
                  ),
                  now: now,
                ),
              ),
              texts.backupCount(folder.names.length),
            ].join('\n'),
            icon: AppIcons.folder,
            height: 78,
            last: index == _folders.length - 1,
            onTap: () => unawaited(_pickNextcloudFolder(folder)),
          ),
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
      : _found.indexWhere((it) => it.canBeUsed && _isOf(_ownSeries, it));

  Widget _row(BuildContext context, AppLocalizations texts, FoundBackup it) {
    final now = _services?.now() ?? Moment.now();
    return AppRadioRow(
      title: it.made == null
          ? it.name
          : backupTime(context, it.made!, now: now),
      sub: switch (it.state) {
        BackupState.good || BackupState.locked => [
          texts.backupHolds(it.workouts!, it.plans!),
          if (_marksOthers && !_isOf(_ownSeries, it)) texts.backupFromElsewhere,
          if (it.state == BackupState.locked) texts.backupRowLocked,
        ].join('\n'),
        BackupState.newer => texts.backupIsNewer,
        BackupState.damaged => texts.backupRowDamaged,
        null when it.isUnread => [
          _size(texts, it.bytes),
          if (_marksOthers && !_isOf(_ownSeries, it)) texts.backupFromElsewhere,
        ].join('\n'),
        null => texts.backupRowNotRead,
      },
      chosen: _chosen?.backup == it,
      canBeUsed: it.canBeUsed,
      onTap: !it.canBeUsed || _isChecking
          ? null
          : () => setState(() => _chosen = (backup: it, earlier: null)),
    );
  }

  /// "1.2 MB", and never nothing.
  String _size(AppLocalizations texts, int bytes) => texts.cloudSize(
    Formats.of(context).decimal(max(1, (bytes / 100000).round()), decimals: 1),
  );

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
