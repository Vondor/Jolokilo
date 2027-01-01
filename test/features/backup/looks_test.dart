// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/backup/backup_lock.dart' show KeyRecipe;
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/features/backup/backup_page.dart';
import 'package:jolokilo/features/backup/backup_password_page.dart';
import 'package:jolokilo/features/backup/restore_page.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:jolokilo/widgets/app_radio_row.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backup/support.dart' show cheap;
import '../../support/looks.dart';
import '../../support/services.dart';
import '../workout/samples.dart';
import 'samples.dart';

void main() {
  late FoldersOfTest folders;
  setUp(() => folders = FoldersOfTest());

  /// Once more on a phone that is only 320 wide.
  void looks(
    String name, {
    required Future<AppServices> Function(WidgetTester tester) services,
    Widget Function()? page,
    Future<void> Function(WidgetTester tester)? prepare,
  }) {
    testLooks(name, page: page, services: services, prepare: prepare);
    for (final language in languages) {
      testWidgets('$name: 320 wide with the largest text, $language', (
        tester,
      ) async {
        setPhone(
          tester,
          size: const Size(320, 568),
          language: language,
          textScale: 2,
        );
        await startApp(tester, services: await services(tester));
        if (page != null) await openPage(tester, page());
        await prepare?.call(tester);
        await lookAt(tester);
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
      });
    }
  }

  Future<AppServices> empty(WidgetTester tester) =>
      openServices(tester, backupFolder: folders, now: () => at(29, 19, 0));
  Future<AppServices> used(WidgetTester tester) async =>
      (await openSplit(tester, backupFolder: folders)).$1;

  BackupJob job(WidgetTester tester) =>
      tester.widget<ServicesScope>(find.byType(ServicesScope)).services.backup;

  /// Until the app knows how things are, and is done with every look into the
  /// database. One that is left half done would keep the test from closing it.
  Future<void> known(WidgetTester tester) async {
    await waitUntil(tester, () => job(tester).isRead);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 1));
    }
  }

  /// The same, once the backup that started by itself is done.
  Future<void> done(WidgetTester tester) async {
    await waitUntil(tester, () => job(tester).isRead && !job(tester).isRunning);
    await known(tester);
  }

  Future<void> count(int files) async {
    for (var i = 0; i < files; i++) {
      folders.first.files['jolokilo-$i.jolokilo'] = broken;
    }
  }

  /// Scrolls to it and taps it.
  Future<void> reach(WidgetTester tester, String text, Type page) async {
    await tester.scrollUntilVisible(
      find.text(text),
      100,
      scrollable: find
          .descendant(of: find.byType(page), matching: find.byType(Scrollable))
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
  }

  AppLocalizations texts(WidgetTester tester, Type page) =>
      AppLocalizations.of(tester.element(find.byType(page)));

  AppLocalizations onHome(WidgetTester tester) => AppLocalizations.of(
    tester.element(find.byType(AppTabBar, skipOffstage: false)),
  );

  // The pages for backing up.

  looks('backup_off', page: BackupPage.new, services: empty);

  looks(
    'backup_on',
    page: BackupPage.new,
    services: (tester) async {
      await count(10);
      return openWithBackup(tester, folders, runs: [(at(29, 17, 42), null)]);
    },
    prepare: (tester) async {
      await waitUntil(tester, () => job(tester).count == 10);
      await done(tester);
    },
  );

  looks(
    'backup_locked',
    page: BackupPage.new,
    services: (tester) async {
      await count(10);
      return openWithBackup(
        tester,
        folders,
        runs: [(at(29, 17, 42), null)],
        password: BackupPasswordState.on,
      );
    },
    prepare: (tester) async {
      await waitUntil(tester, () => job(tester).count == 10);
      await done(tester);
    },
  );

  Future<AppServices> withoutKey(WidgetTester tester) => openWithBackup(
    tester,
    folders,
    runs: [(at(28, 18, 42), null)],
    password: BackupPasswordState.gone,
  );

  looks(
    'backup_password_gone',
    page: BackupPage.new,
    services: withoutKey,
    prepare: done,
  );

  looks('home_password_gone', services: withoutKey, prepare: done);

  // The page for the password.

  looks('backup_password', page: BackupPasswordPage.new, services: empty);

  looks(
    'backup_password_change',
    page: BackupPasswordPage.new,
    services: (tester) => openWithBackup(
      tester,
      folders,
      runs: [(at(29, 17, 42), null)],
      password: BackupPasswordState.on,
    ),
    prepare: done,
  );

  looks(
    'backup_password_again',
    page: BackupPasswordPage.new,
    services: withoutKey,
    prepare: done,
  );

  looks(
    'backup_password_short',
    page: BackupPasswordPage.new,
    services: empty,
    prepare: (tester) async {
      await lookAt(tester);
      final its = texts(tester, BackupPasswordPage);
      await tester.enterText(find.byType(TextField).first, 'short');
      await reach(tester, its.backupPasswordShow, BackupPasswordPage);
      await tester.pumpAndSettle();
      await reach(tester, its.backupPasswordSet, BackupPasswordPage);
      await tester.pumpAndSettle();
      expect(find.text(its.backupPasswordShort(10)), findsOneWidget);
    },
  );

  looks(
    'backup_password_remove',
    page: BackupPasswordPage.new,
    services: (tester) => openWithBackup(
      tester,
      folders,
      runs: [(at(29, 17, 42), null)],
      password: BackupPasswordState.on,
    ),
    prepare: (tester) async {
      await done(tester);
      await lookAt(tester);
      final its = texts(tester, BackupPasswordPage);
      await reach(tester, its.backupPasswordRemove, BackupPasswordPage);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
    },
  );

  looks(
    'backup_not_all',
    page: BackupPage.new,
    services: (tester) => openWithBackup(
      tester,
      folders,
      runs: [(at(29, 18, 42), null)],
      covers: 'newest',
    ),
    prepare: done,
  );

  // An older state took the place of a lost one: at the start, and then on the
  // page.
  Future<void> ask(AppServices services) => services.database.write(
    (writer) => writer.setSetting(BackupJob.setting, {'ask': true}),
  );

  looks(
    'home_backup_asks',
    services: (tester) async {
      folders.picked = 'Gym copies';
      final services = await used(tester);
      await ask(services);
      return services;
    },
    prepare: (tester) async {
      await waitForText(tester, onHome(tester).backupAskTitle);
      await done(tester);
    },
  );

  looks(
    'backup_asks',
    page: BackupPage.new,
    services: used,
    prepare: (tester) async {
      await done(tester);
      folders.picked = 'Gym copies';
      final services = tester
          .widget<ServicesScope>(find.byType(ServicesScope))
          .services;
      await tester.runAsync(() => ask(services));
      await waitUntil(tester, () => services.backup.asks);
      await done(tester);
    },
  );

  looks(
    'backup_running',
    page: BackupPage.new,
    services: (tester) async {
      folders.first.silent = 'write';
      final services = await openWithBackup(tester, folders, upToDate: false);
      // Started before the app: outside the made-up time the limit for an
      // answer is no timer that the test would wait for.
      await tester.runAsync(() async {
        services.backup.backUp().ignore();
        while (!folders.first.log.contains('write')) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      return services;
    },
    prepare: known,
  );

  looks(
    'backup_gone',
    page: BackupPage.new,
    services: (tester) {
      folders.isThere = false;
      return openWithBackup(
        tester,
        folders,
        runs: [(at(27, 11, 20), null)],
        upToDate: false,
      );
    },
    prepare: done,
  );

  looks(
    'backup_full',
    page: BackupPage.new,
    services: (tester) => openWithBackup(
      tester,
      folders,
      runs: [(at(29, 17, 42), BackupFailure.placeFull.stored)],
    ),
    prepare: done,
  );

  looks(
    'backup_cut_off',
    page: BackupPage.new,
    services: (tester) => openWithBackup(tester, folders),
    prepare: done,
  );

  looks(
    'backup_turn_off',
    page: BackupPage.new,
    services: (tester) =>
        openWithBackup(tester, folders, runs: [(at(29, 17, 42), null)]),
    prepare: (tester) async {
      await done(tester);
      // The page has just learned that the backup is on.
      await lookAt(tester);
      await reach(tester, texts(tester, BackupPage).backupTurnOff, BackupPage);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
    },
  );

  looks(
    'more_backed_up',
    services: (tester) =>
        openWithBackup(tester, folders, runs: [(at(29, 17, 42), null)]),
    prepare: (tester) async {
      await done(tester);
      await tester.tap(
        find
            .descendant(
              of: find.byType(AppTabBar),
              matching: find.byType(InkWell),
            )
            .at(3),
      );
    },
  );

  looks(
    'home_no_backup',
    services: (tester) {
      folders.isThere = false;
      return openWithBackup(
        tester,
        folders,
        runs: [(at(20, 18, 42), null)],
        upToDate: false,
        waitingSince: at(21, 18, 0),
      );
    },
    prepare: done,
  );

  looks(
    'home_no_backup_full',
    services: (tester) {
      folders.first.before = (step, _) {
        if (step == 'write') throw const PlaceException(PlaceProblem.full);
      };
      return openWithBackup(
        tester,
        folders,
        runs: [(at(20, 18, 42), null)],
        upToDate: false,
        waitingSince: at(21, 18, 0),
      );
    },
    prepare: done,
  );

  // Getting one back.

  Future<void> listed(WidgetTester tester) =>
      waitUntil(tester, () => find.byType(AppRadioRow).evaluate().isNotEmpty);

  Future<void> loaded(WidgetTester tester) => waitUntil(
    tester,
    () =>
        find.text(texts(tester, RestorePage).backupLooking).evaluate().isEmpty,
  );

  looks(
    'restore',
    page: RestorePage.new,
    services: (tester) async {
      await tester.runAsync(() => putFiles(folders, ten));
      return openWithBackup(tester, folders, runs: [(at(29, 18, 42), null)]);
    },
    prepare: listed,
  );

  Future<AppServices> lockedOnes(WidgetTester tester) async {
    folders.picked = 'Gym copies';
    await tester.runAsync(() => putFiles(folders, ten, locked: true));
    return empty(tester);
  }

  looks(
    'restore_locked',
    page: RestorePage.new,
    services: lockedOnes,
    prepare: listed,
  );

  looks(
    'restore_password_wrong',
    page: RestorePage.new,
    services: lockedOnes,
    prepare: (tester) async {
      await listed(tester);
      await lookAt(tester);
      final its = texts(tester, RestorePage);
      await reach(tester, its.backupUse, RestorePage);
      await waitForText(tester, its.backupPasswordAsk);
      await tester.pumpAndSettle();
      await lookAt(tester);
      await tester.enterText(find.byType(TextField), 'something else');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await waitForText(tester, its.backupPasswordWrong);
    },
  );

  looks(
    'restore_two_phones',
    page: RestorePage.new,
    services: (tester) async {
      final own = 'a' * 32;
      await tester.runAsync(() async {
        await putFiles(folders, ten);
        await putFiles(folders, [(at(23, 9, 5), 30, 4)], series: own);
      });
      final services = await openWithBackup(
        tester,
        folders,
        runs: [(at(23, 9, 5), null)],
      );
      await services.database.write(
        (writer) => writer.setSetting(Backups.seriesSetting, {
          'series': own,
          'last_number': 1,
        }),
      );
      return services;
    },
    prepare: listed,
  );

  looks(
    'restore_new_phone',
    page: RestorePage.new,
    services: (tester) async {
      folders.picked = 'Gym copies';
      await tester.runAsync(() => putFiles(folders, ten));
      return empty(tester);
    },
    prepare: listed,
  );

  looks(
    'restore_pick',
    page: RestorePage.new,
    services: empty,
    prepare: loaded,
  );

  looks(
    'restore_nothing_there',
    page: RestorePage.new,
    services: (tester) {
      folders.picked = 'Gym copies';
      return used(tester);
    },
    prepare: loaded,
  );

  looks(
    'restore_folder_gone',
    page: RestorePage.new,
    services: (tester) {
      folders
        ..picked = 'Gym copies'
        ..isThere = false;
      return used(tester);
    },
    prepare: loaded,
  );

  looks(
    'restore_no_answer',
    page: RestorePage.new,
    services: (tester) {
      folders.picked = 'Gym copies';
      folders.first.before = (_, _) =>
          throw const PlaceException(PlaceProblem.failed);
      return used(tester);
    },
    prepare: loaded,
  );

  looks(
    'restore_none_good',
    page: RestorePage.new,
    services: (tester) async {
      folders.picked = 'Gym copies';
      await tester.runAsync(
        () => putFiles(folders, [(at(28, 9, 5), 30, 4)], layout: 9999),
      );
      folders.first.files['jolokilo-2026-12-20.jolokilo'] = broken;
      return used(tester);
    },
    prepare: listed,
  );

  looks(
    'restore_workout_runs',
    page: RestorePage.new,
    services: (tester) async {
      final services = await used(tester);
      await startPlan(services, 'legs');
      await services.workouts.next(0, kilos(40, 10));
      await services.workouts.next(0, kilos(100, 8));
      return services;
    },
    prepare: loaded,
  );

  looks(
    'restore_copies',
    page: RestorePage.new,
    services: (tester) async {
      final services = await used(tester);
      await tester.runAsync(() async {
        final list = await services.database.read.sql('PRAGMA database_list');
        final database = File(list.first.columns['file']! as String);
        final copies = Directory(
          '${database.parent.path}/copies-before-restore',
        )..createSync();
        for (final (index, day) in [12, 28].indexed) {
          final copy = File('${copies.path}/00000${index + 1}-version-1.db');
          if (index == 0) {
            copy.writeAsBytesSync(broken);
          } else {
            await services.database.read.sql("VACUUM INTO '${copy.path}'");
          }
          copy.setLastModifiedSync(DateTime(2026, 12, day, 18, 5));
        }
      });
      return services;
    },
    prepare: listed,
  );

  looks(
    'restore_question',
    page: RestorePage.new,
    services: (tester) async {
      folders.picked = 'Gym copies';
      final services = await used(tester);
      await tester.runAsync(
        () => services.backup.backups!.backUp(folders, placeName: 'folder'),
      );
      return services;
    },
    prepare: (tester) async {
      await listed(tester);
      await lookAt(tester);
      await reach(tester, texts(tester, RestorePage).backupUse, RestorePage);
      await waitUntil(tester, () => find.byType(Dialog).evaluate().isNotEmpty);
    },
  );

  looks('restoring', page: RestoringPage.new, services: empty);

  // What the app says when it opens again.

  Future<AppServices> after(
    WidgetTester tester, {
    RestoreProblemKind? problem,
    BackupKey? unusedKey,
    AppServices? services,
  }) async {
    folders.picked = 'Gym copies';
    return (services ?? await used(tester))
      ..restoreNote = RestoreNote(
        made: at(12, 18, 42),
        plans: 17,
        workouts: 412,
        isFromFolder: true,
        problem: problem,
        unusedKey: unusedKey,
      );
  }

  looks(
    'restored',
    services: after,
    prepare: (tester) async {
      await waitForText(tester, onHome(tester).backupBackTitle);
      await known(tester);
    },
  );
  looks(
    'restored_open',
    services: (tester) async => after(
      tester,
      unusedKey: await tester.runAsync(
        () => BackupKey.derive('three green lamps', KeyRecipe.fresh(cheap)),
      ),
      services: await openWithBackup(
        tester,
        folders,
        runs: [(at(29, 17, 42), null)],
      ),
    ),
    prepare: (tester) async {
      await waitForText(tester, onHome(tester).backupBackOpen);
      await known(tester);
    },
  );
  looks(
    'not_restored',
    services: (tester) => after(tester, problem: RestoreProblemKind.phoneFull),
    prepare: (tester) async {
      await waitForText(tester, onHome(tester).backupNotUsed);
      await known(tester);
    },
  );
}
