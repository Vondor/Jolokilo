// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The whole way with the real parts: the app as `main` starts it, a database
/// on a phone that deletes damaged files, real backups. Only Android's window
/// and its folders are made up.
@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/app.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/database_gate.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/backup/restore_page.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:jolokilo/platform/backup/nextcloud_access.dart';
import 'package:jolokilo/widgets/app_radio_row.dart';
import 'package:jolokilo/widgets/tap_guard.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backup/support.dart';
import '../../data/support.dart';
import '../../support/backup.dart';
import '../../support/cloud.dart';
import '../../support/looks.dart';
import '../../support/services.dart';

void main() {
  late FoldersOfTest folders;
  late NextcloudAccess nextcloud;
  late Directory phone;
  late AndroidLikeFactory android;
  final phones = <Directory>[];
  AppServices? services;

  Directory newPhone() {
    final phone = Directory.systemTemp.createTempSync('jolokilo');
    phones.add(phone);
    return phone;
  }

  setUp(() {
    folders = FoldersOfTest();
    nextcloud = NextcloudAccess(store: MemoryKeyStore());
    android = AndroidLikeFactory();
    phone = newPhone();
  });
  tearDown(() {
    for (final it in phones) {
      it.deleteSync(recursive: true);
    }
    phones.clear();
  });

  File database() => openerFor(phone).files.database;

  /// Puts training on the phone without the app.
  Future<void> train(WidgetTester tester, {bool finished = true}) =>
      tester.runAsync(() async {
        final database = await openerFor(phone).open();
        await fill(database);
        await database.write((writer) => writer.setSetting('language', null));
        if (finished) await finishWorkout(database);
        await database.close();
      });

  /// Something with the open database. Not with `runAsync`: if the app is in
  /// the middle of writing, which it does in the made-up time of the test, each
  /// would wait for the other for ever.
  Future<T> beside<T>(WidgetTester tester, Future<T> Function() action) async {
    final result = action();
    var isDone = false;
    result.whenComplete(() => isDone = true).ignore();
    await waitUntil(tester, () => isDone);
    return result;
  }

  Future<void> change(WidgetTester tester, String folder) => beside(
    tester,
    () => services!.database.write(
      (writer) => writer.add(
        Folders.table,
        Folder(id: folder, name: folder, position: 7),
      ),
    ),
  );

  /// Lets the app end what it does with the database. Otherwise it would wait
  /// for the made-up time and the test for the app.
  Future<void> rest(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 1));
    }
  }

  Future<String> stored(WidgetTester tester) async {
    await rest(tester);
    return beside(tester, () => training(services!.database));
  }

  Future<void> start(WidgetTester tester) async {
    setPhone(tester, size: const Size(390, 1400));
    await tester.pumpWidget(
      DatabaseGate(
        key: UniqueKey(),
        open: () async => services = await servicesIn(
          phone,
          factory: android,
          backupFolder: folders,
          nextcloud: nextcloud,
        ),
        takeCopy: ({required insteadOfDamaged}) => openerFor(
          phone,
          factory: android,
        ).takeNewestCopy(insteadOfDamaged: insteadOfDamaged),
        rescue: () async =>
            (backupsOf(phone, null, factory: android), folders, nextcloud),
        app: (services, settings) =>
            JolokiloApp(services: services, settings: settings),
      ),
    );
  }

  Future<void> quiet(WidgetTester tester) => waitUntil(
    tester,
    () => services!.backup.isRead && !services!.backup.isRunning,
  );

  /// The user swipes the app away.
  Future<void> end(WidgetTester tester) async {
    await rest(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await waitForText(tester, text);
    await lookAt(tester);
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> openBackup(WidgetTester tester) async {
    await waitUntil(tester, () => find.byType(TabsPage).evaluate().isNotEmpty);
    await tap(tester, 'More');
    await tap(tester, 'Backup');
  }

  Future<void> turnOn(WidgetTester tester) async {
    await openBackup(tester);
    await tap(tester, 'A folder on this phone');
    await waitForText(tester, 'Backed up');
    await quiet(tester);
  }

  /// Until the list is there: the button for the chosen one.
  Future<void> openList(WidgetTester tester) async {
    await tap(tester, 'Get a backup back');
    await waitForText(tester, 'Use this backup');
  }

  Finder rows() => find.byType(AppRadioRow);

  testWidgets('a new phone: install, pick the backup, everything is back, and '
      'it goes on backing up if wanted', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final before = await stored(tester);
    expect(folders.first.files, hasLength(1));
    await end(tester);

    // The other phone: no plan, no right to any folder.
    phone = newPhone();
    folders.picked = null;
    await start(tester);
    await tap(tester, 'I have a backup');
    await waitForText(tester, 'Where are your backups?');
    await tap(tester, 'A folder on this phone');
    await waitForText(tester, 'Use this backup');
    // Nothing can be lost here, so nothing is asked.
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Everything is back');
    expect(find.byType(TabsPage), findsOneWidget);
    expect(await stored(tester), before);
    expect(services!.backup.isOn, isFalse);
    await tap(tester, 'Yes, turn backup on');
    await waitUntil(tester, () => folders.first.files.length == 2);
    await quiet(tester);
    expect(services!.backup.isOn, isTrue);
    expect(services!.backup.failure, isNull);
    await end(tester);
  });

  Future<void> type(WidgetTester tester, List<String> texts) async {
    for (final (index, text) in texts.indexed) {
      final field = find.byType(TextField).at(index);
      await tester.ensureVisible(field);
      await tester.enterText(field, text);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('a password: set, asked for on a new phone, and kept there', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final before = await stored(tester);
    expect(find.text('Off'), findsOneWidget);
    await tap(tester, 'Password for the backup');
    expect(find.text('Forgotten means gone'), findsOneWidget);
    await type(tester, ['three green lamps', 'three green lamp']);
    await tap(tester, 'Set password');
    await waitForText(
      tester,
      'This is not the same as above. Turn on “Show password” to compare.',
    );
    expect(services!.backup.password, BackupPasswordState.off);
    // Both are hidden until the user wants to see them.
    bool hidden() =>
        tester.widget<TextField>(find.byType(TextField).first).obscureText;
    expect(hidden(), isTrue);
    await tap(tester, 'Show password');
    expect(hidden(), isFalse);
    await type(tester, ['three green lamps', ' three green lamps']);
    await tap(tester, 'Set password');
    // Back on the page of the backup.
    await waitForText(tester, 'On');
    await waitUntil(tester, () => folders.first.files.length == 2);
    await quiet(tester);
    expect(find.text('Backed up'), findsOneWidget);
    expect(find.textContaining('have no password'), findsNothing);
    await end(tester);

    phone = newPhone();
    folders.picked = null;
    await start(tester);
    await tap(tester, 'I have a backup');
    await waitForText(tester, 'Where are your backups?');
    await tap(tester, 'A folder on this phone');
    await waitForText(tester, 'Use this backup');
    expect(find.textContaining('Needs its password'), findsOneWidget);
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'This backup has a password');
    await type(tester, ['three red lamps']);
    await tap(tester, 'Open');
    await waitUntil(
      tester,
      () => find.textContaining('It doesn’t open').evaluate().isNotEmpty,
    );
    await type(tester, ['three green lamps']);
    expect(find.textContaining('It doesn’t open'), findsNothing);
    await tap(tester, 'Open');
    await waitForText(tester, 'Everything is back');
    expect(
      find.textContaining('New backups get your password'),
      findsOneWidget,
    );
    expect(await stored(tester), before);
    await tap(tester, 'Yes, turn backup on');
    await waitUntil(tester, () => folders.first.files.length == 3);
    await quiet(tester);
    expect(services!.backup.password, BackupPasswordState.on);
    final newest = folders.first.files.values.last;
    expect(String.fromCharCodes(newest.take(600)), contains('"salt"'));
    await end(tester);
  });

  /// The size of the smallest phones, with the keyboard open.
  void small(WidgetTester tester, {required double textScale}) {
    final ratio = tester.view.devicePixelRatio;
    tester.view.physicalSize = const Size(320, 568) * ratio;
    tester.view.viewInsets = FakeViewPadding(bottom: 280 * ratio);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    });
  }

  testWidgets('a phone that backs up without a password gets a locked one '
      'back: it says so and offers the password', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await beside(
      tester,
      () => services!.backup.setPassword('three green lamps'),
    );
    await waitUntil(tester, () => folders.first.files.length == 2);
    await quiet(tester);
    await end(tester);

    bool isNewestLocked() =>
        String.fromCharCodes(folders.first.files.values.last.take(600))
            .contains('"salt"');

    Future<void> getBack() async {
      await openList(tester);
      final row = find.textContaining('Needs its password');
      await tester.ensureVisible(row.first);
      await lookAt(tester);
      await tester.tap(row.first);
      await tester.pumpAndSettle();
      await tap(tester, 'Use this backup');
      await waitForText(tester, 'This backup has a password');
      await type(tester, ['three green lamps']);
      await tap(tester, 'Open');
      await tap(tester, 'Yes, replace everything');
      await waitForText(tester, 'Everything is back');
      expect(
        find.textContaining('new backups on this phone have none'),
        findsOneWidget,
      );
    }

    phone = newPhone();
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await getBack();
    await tap(tester, 'Go on without a password');
    await quiet(tester);
    await beside(tester, () => services!.backup.backUp());
    await quiet(tester);
    expect(services!.backup.password, BackupPasswordState.off);
    expect(isNewestLocked(), isFalse);

    await openBackup(tester);
    await getBack();
    final files = folders.first.files.length;
    await tap(tester, 'Use its password from now on');
    await waitForText(
      tester,
      'New backups get your password. You can change it on the “Backup” page.',
    );
    await waitUntil(tester, () => folders.first.files.length == files + 1);
    await quiet(tester);
    expect(services!.backup.password, BackupPasswordState.on);
    expect(isNewestLocked(), isTrue);
    await end(tester);
  });

  testWidgets('back while the password is being set: not before it is clear '
      'how that went', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await tap(tester, 'Password for the backup');
    await type(tester, ['three green lamps', 'three green lamps']);
    await lookAt(tester);
    await tester.tap(find.text('Set password'));
    await tester.pump();
    expect(find.text('One moment …'), findsOneWidget);
    await tester.binding.handlePopRoute();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Forgotten means gone'), findsOneWidget);
    await waitForText(tester, 'On');
    await waitUntil(tester, () => folders.first.files.length == 2);
    await quiet(tester);
    await end(tester);
  });

  testWidgets('with files of both kinds, the page says so', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await beside(
      tester,
      () => services!.backup.setPassword('three green lamps'),
    );
    await waitUntil(tester, () => folders.first.files.length == 2);
    await quiet(tester);
    await tap(tester, 'Password for the backup');
    expect(find.textContaining('or without one'), findsOneWidget);
    await tap(tester, 'Remove password');
    expect(find.textContaining('or without one'), findsNWidgets(2));

    // Removed: one of the files is still locked, and no page may deny it.
    await tap(tester, 'Remove password');
    await waitForText(tester, 'Off');
    await waitUntil(tester, () => folders.first.files.length == 3);
    await quiet(tester);
    expect(find.textContaining('New backups have no password'), findsOneWidget);
    await tap(tester, 'Password for the backup');
    expect(
      find.textContaining('Those you have stay as they are.'),
      findsOneWidget,
    );
    expect(find.textContaining('without a password'), findsOneWidget);
    await end(tester);
  });

  for (final textScale in [1.0, 2.0]) {
    testWidgets('the keyboard leaves the password of a backup in sight, text '
        'at $textScale', (tester) async {
      await train(tester);
      await start(tester);
      await turnOn(tester);
      await beside(
        tester,
        () => services!.backup.setPassword('three green lamps'),
      );
      await waitUntil(tester, () => folders.first.files.length == 2);
      await quiet(tester);
      await end(tester);
      phone = newPhone();
      await start(tester);
      await tap(tester, 'I have a backup');
      await tap(tester, 'Use this backup');
      await waitForText(tester, 'This backup has a password');
      small(tester, textScale: textScale);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'three red lamps');
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byType(EditableText));
      expect(field.top, greaterThanOrEqualTo(0));
      expect(field.bottom, lessThanOrEqualTo(568 - 280));
      // And the button can be reached.
      await tester.ensureVisible(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Open')).bottom,
        lessThanOrEqualTo(568 - 280),
      );
      await end(tester);
    });
  }

  testWidgets('giving up on the password changes nothing', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await beside(
      tester,
      () => services!.backup.setPassword('three green lamps'),
    );
    await waitUntil(tester, () => folders.first.files.length == 2);
    await quiet(tester);
    await end(tester);

    phone = newPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'This backup has a password');
    await tap(tester, 'Cancel');
    await waitForText(tester, 'Use this backup');
    expect(find.byType(RestorePage), findsOneWidget);
    // Even while it is being checked.
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'This backup has a password');
    await type(tester, ['three green lamps']);
    await lookAt(tester);
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    await rest(tester);
    await waitForText(tester, 'Use this backup');
    expect(find.text('Everything is back'), findsNothing);
    final work = Directory('${phone.path}/backup');
    await waitUntil(
      tester,
      () => !work.existsSync() || work.listSync().isEmpty,
      reason: 'the opened database is deleted',
    );
    await end(tester);
  });

  testWidgets('the key is gone: the first page says so at once, and entering '
      'the password helps', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await beside(
      tester,
      () => services!.backup.setPassword('three green lamps'),
    );
    await waitUntil(tester, () => folders.first.files.length == 2);
    await quiet(tester);
    await end(tester);

    FolderKeyStore(phone).lose();
    await start(tester);
    await waitForText(tester, 'No backups without your password');
    expect(folders.first.files, hasLength(2));
    await tap(tester, 'Enter password again');
    await type(tester, ['three green lamps', 'three green lamps']);
    await tap(tester, 'Set password');
    await waitUntil(tester, () => folders.first.files.length == 3);
    await quiet(tester);
    await tester.pumpAndSettle();
    expect(find.byType(TabsPage), findsOneWidget);
    expect(find.text('No backups without your password'), findsNothing);
    // And the one from before still opens, with what was typed then.
    await openBackup(tester);
    await openList(tester);
    expect(find.textContaining('Needs its password'), findsOneWidget);
    await end(tester);
  });

  testWidgets('"Not now" on the new phone gives the folder back', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await end(tester);
    phone = newPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Use this backup');
    await tap(tester, 'Not now');
    await waitUntil(tester, () => folders.picked == null);
    expect((services!.backup.isOn, folders.picked), (false, null));
    expect(folders.first.files, hasLength(1));
    await end(tester);
  });

  testWidgets('replacing asks first: no changes nothing, yes replaces, and '
      'there is a way back', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final backedUp = await stored(tester);
    await change(tester, 'later');
    final later = await stored(tester);
    expect(later, isNot(backedUp));

    await openList(tester);
    expect(find.text('Copies on this phone'), findsNothing);
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Replace everything in the app?');
    await tap(tester, 'No, leave it as it is');
    await waitForText(tester, 'Use this backup');
    expect(await stored(tester), later);

    await tap(tester, 'Use this backup');
    await tap(tester, 'Yes, replace everything');
    await waitForText(tester, 'Everything is back');
    // The backup is on already, so nothing is asked.
    expect(find.text('Yes, turn backup on'), findsNothing);
    await tap(tester, 'Done');
    await quiet(tester);
    expect(await stored(tester), backedUp);
    expect(services!.backup.isOn, isTrue);
    expect(folders.first.files, hasLength(1), reason: 'nothing is new');

    // The way back.
    await openBackup(tester);
    await openList(tester);
    expect(find.text('Copies on this phone'), findsOneWidget);
    expect(rows(), findsNWidgets(2));
    await lookAt(tester);
    await tester.tap(rows().last);
    await tester.pumpAndSettle();
    await tap(tester, 'Use this backup');
    await tap(tester, 'Yes, replace everything');
    await waitForText(tester, 'Everything is back');
    expect(await stored(tester), later);
    await tap(tester, 'Done');
    await quiet(tester);
    await end(tester);
  });

  testWidgets('a phone with nothing but a body weight: the question says so', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await end(tester);
    phone = newPhone();
    await tester.runAsync(() async {
      final database = await openerFor(phone).open();
      await BodyStore(database).addWeight(
        80000,
        when: Moment(DateTime.utc(2026, 12, 1), offsetMinutes: 0),
      );
      await database.close();
    });
    await start(tester);
    await openBackup(tester);
    await openList(tester);
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Replace everything in the app?');
    expect(
      find.textContaining('No workouts, 0 plans, 1 body weight entry.'),
      findsOneWidget,
    );
    await tap(tester, 'No, leave it as it is');
    await end(tester);
  });

  testWidgets('two phones in one folder: the newest of this phone is chosen, '
      'and the others say that they are not', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await end(tester);
    final other = phone;
    phone = newPhone();
    await train(tester);
    await start(tester);
    await turnOn(tester);
    expect(folders.first.files, hasLength(2));
    await end(tester);
    // The first phone, whose backup is the older one.
    phone = other;
    await start(tester);
    await quiet(tester);
    await openBackup(tester);
    await openList(tester);
    final all = tester.widgetList<AppRadioRow>(rows()).toList();
    expect([for (final it in all) it.chosen], [false, true]);
    expect(all.first.sub, contains('From another phone'));
    expect(all.last.sub, isNot(contains('From another phone')));

    // Once it is taken this phone has none of its own yet, so whichever is
    // chosen at first says that too.
    await tap(tester, 'Use this backup');
    await tap(tester, 'Yes, replace everything');
    await waitForText(tester, 'Everything is back');
    await tap(tester, 'Done');
    await quiet(tester);
    expect(folders.first.files, hasLength(2));
    await openBackup(tester);
    await openList(tester);
    final after = tester.widgetList<AppRadioRow>(rows()).take(2).toList();
    expect([for (final it in after) it.chosen], [true, false]);
    for (final it in after) {
      expect(it.sub, contains('From another phone, or from before'));
    }
    await end(tester);
  });

  testWidgets('a quick second tap never replaces anything', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await change(tester, 'later');
    final later = await stored(tester);
    await openList(tester);
    await lookAt(tester);
    final use = tester.getCenter(find.text('Use this backup'));
    await tester.tapAt(use);
    for (var i = 0; i < 300; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      // A finger that goes on tapping all over the lower half.
      await tester.tapAt(use);
      await tester.tapAt(use - Offset(0, 70.0 * (i % 5)));
      await tester.pump(const Duration(milliseconds: 1));
      if (find.text('Replace everything in the app?').evaluate().isNotEmpty) {
        break;
      }
    }
    expect(find.text('Replace everything in the app?'), findsOneWidget);
    await tester.tap(find.text('Yes, replace everything'), warnIfMissed: false);
    await tester.pump(TapGuard.everywhere ~/ 2);
    expect(find.text('Replace everything in the app?'), findsOneWidget);
    expect(await stored(tester), later);
    await tap(tester, 'No, leave it as it is');
    // Twice "yes" is one yes.
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Yes, replace everything');
    await lookAt(tester);
    final yes = tester.getCenter(find.text('Yes, replace everything'));
    await tester.tapAt(yes);
    await tester.tapAt(yes);
    await waitForText(tester, 'Everything is back');
    await tap(tester, 'Done');
    await quiet(tester);
    await end(tester);
  });

  testWidgets('not while a workout runs, and says why', (tester) async {
    await train(tester, finished: false);
    folders.picked = 'Gym copies';
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Get a backup back');
    await waitForText(tester, 'Finish your workout first');
    expect(find.text('Use this backup'), findsNothing);
    await end(tester);
  });

  testWidgets('a workout that starts behind the question is not lost', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await openList(tester);
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Yes, replace everything');
    // By the notification, say.
    await rest(tester);
    await beside(
      tester,
      () => services!.database.write(
        (writer) => writer.change(Workouts.table, 'w2', [Workouts.ended(null)]),
      ),
    );
    final before = await stored(tester);
    await tap(tester, 'Yes, replace everything');
    await waitForText(tester, 'The backup was not used');
    expect(await stored(tester), before);
    await tap(tester, 'Done');
    expect(find.byType(TabsPage), findsOneWidget);
    await end(tester);
  });

  testWidgets('a backup that is damaged or gone since the list was made', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final before = await stored(tester);
    await openList(tester);
    final name = folders.first.files.keys.single;
    folders.first.files[name] = folders.first.files[name]!.sublist(0, 900);
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'This backup is damaged. Take another one.');
    await tap(tester, 'Done');
    await waitForText(tester, 'Damaged, can’t be used');
    expect(find.text('Use this backup'), findsNothing);
    expect(await stored(tester), before);
    await end(tester);
  });

  testWidgets('the folder is gone: said, picked again, there', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    folders.isThere = false;
    await tap(tester, 'Back up now');
    await waitForText(tester, 'The last backup didn’t work');
    await tap(tester, 'Get a backup back');
    await waitForText(tester, 'Can’t look into the folder');
    // Not the same words as on the page of the backup, which moves it there.
    expect(find.text('Pick the folder again'), findsNothing);
    await tap(tester, 'Pick the folder');
    await waitForText(tester, 'Use this backup');
    await quiet(tester);
    // That was only to look: the backup does not move from there.
    expect(services!.backup.failure, BackupFailure.placeGone);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await waitUntil(tester, () => folders.visit.picked == null);
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, 'Pick the folder again');
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    expect(services!.backup.failure, isNull);
    await end(tester);
  });

  group('a damaged database', () {
    /// From the second page on: the file still says that it is a database.
    void damage() {
      final access = database().openSync(mode: FileMode.append)
        ..setPositionSync(100)
        ..writeFromSync(List.filled(9000, 0xAB));
      access.closeSync();
    }

    List<File> kept() => [
      ...Directory('${phone.path}/damaged').listSync().whereType<File>(),
    ];

    testWidgets('a backup from the folder takes its place, without cleared '
        'app data', (tester) async {
      await train(tester);
      await start(tester);
      await turnOn(tester);
      final before = await stored(tester);
      await end(tester);
      damage();
      final damaged = database().readAsBytesSync();

      await start(tester);
      await waitForText(tester, 'Your training can’t be opened');
      expect(find.text('Use this copy'), findsNothing);
      await openList(tester);
      await tap(tester, 'Use this backup');
      await waitForText(tester, 'Use this backup?');
      await tap(tester, 'Cancel');
      expect(database().readAsBytesSync(), damaged);
      await tap(tester, 'Use this backup');
      await waitForText(tester, 'Use this backup?');
      await tap(tester, 'Use this backup');
      await waitForText(tester, 'Everything is back');
      expect(await stored(tester), before);
      expect(kept().single.readAsBytesSync(), damaged);
      // Whether the backup was on could not be read, so it is asked.
      await tap(tester, 'Yes, turn backup on');
      await waitUntil(tester, () => folders.first.files.length == 2);
      await quiet(tester);
      await end(tester);
    });

    testWidgets('the copy beside it: with its date, and only after a yes', (
      tester,
    ) async {
      await train(tester);
      await tester.runAsync(() => openerFor(phone).files.makeCopy(1));
      damage();
      final damaged = database().readAsBytesSync();
      await start(tester);
      await waitForText(tester, 'Use this copy');
      expect(
        find.textContaining('There is still a good copy from'),
        findsOneWidget,
      );
      await tap(tester, 'Use this copy');
      await waitForText(tester, 'Use the copy?');
      await tap(tester, 'Cancel');
      expect(database().readAsBytesSync(), damaged);
      await tap(tester, 'Use this copy');
      await waitForText(tester, 'Use the copy?');
      await tap(tester, 'Use this copy');
      await waitUntil(
        tester,
        () => find.byType(TabsPage).evaluate().isNotEmpty,
      );
      expect(kept().single.readAsBytesSync(), damaged);
      await quiet(tester);
      await end(tester);
    });

    testWidgets('one of the copies on the phone: the backup is not off '
        'without a word, also after the app was closed', (tester) async {
      await train(tester);
      await start(tester);
      await turnOn(tester);
      await change(tester, 'later');
      await openList(tester);
      await tap(tester, 'Use this backup');
      await tap(tester, 'Yes, replace everything');
      await tap(tester, 'Done');
      await quiet(tester);
      await end(tester);
      damage();

      await start(tester);
      await openList(tester);
      await tester.tap(rows().last);
      await tester.pumpAndSettle();
      await tap(tester, 'Use this backup');
      await waitForText(tester, 'Use this backup?');
      await tap(tester, 'Use this backup');
      await waitForText(tester, 'Everything is back');
      expect(find.text('Yes, turn backup on'), findsOneWidget);
      // Swiped away instead of answered: asked again.
      await end(tester);
      await start(tester);
      await waitForText(tester, 'The backup is off right now');
      await lookAt(tester);
      // Tapped beside it: the page still says it.
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      expect(services!.backup.asks, isTrue);
      await openBackup(tester);
      expect(find.text('The backup is off right now'), findsOneWidget);
      await tap(tester, 'Yes, turn backup on');
      await waitForText(tester, 'Backed up');
      await quiet(tester);
      expect((services!.backup.isOn, services!.backup.asks), (true, false));
      expect(folders.first.files, hasLength(2));
      await end(tester);
    });

    testWidgets('"Not now" after that ends it; without a folder nothing is '
        'asked', (tester) async {
      for (final hasFolder in [true, false]) {
        phone = newPhone();
        folders.picked = hasFolder ? 'Gym copies' : null;
        await train(tester);
        await tester.runAsync(() => openerFor(phone).files.makeCopy(1));
        damage();
        await start(tester);
        await tap(tester, 'Use this copy');
        await waitForText(tester, 'Use the copy?');
        await tap(tester, 'Use this copy');
        if (hasFolder) await tap(tester, 'Not now');
        await waitUntil(
          tester,
          () =>
              find.byType(TabsPage).evaluate().isNotEmpty &&
              folders.picked == null,
        );
        await quiet(tester);
        expect(find.text('The backup is off right now'), findsNothing);
        expect((services!.backup.asks, folders.picked), (false, null));
        // That the places are left is stored at the end.
        for (var i = 0; ; i++) {
          final stored = await beside(
            tester,
            () => services!.database.read.setting(BackupJob.setting),
          );
          if (stored == null) break;
          expect((stored as Map)['on'], isFalse);
          expect(i, lessThan(1000));
        }
        await quiet(tester);
        await end(tester);
      }
    });

    testWidgets('no backup there, and one that can’t be read now', (
      tester,
    ) async {
      await train(tester);
      damage();
      await start(tester);
      await tap(tester, 'Get a backup back');
      await tap(tester, 'A folder on this phone');
      await waitForText(tester, 'No backup here: Folder “Gym copies”');
      folders.first.before = (_, _) =>
          throw const PlaceException(PlaceProblem.failed);
      await tap(tester, 'Pick another place');
      await tap(tester, 'A folder on this phone');
      await waitForText(tester, 'Can’t look into the folder');
      folders.first.before = null;
      await tap(tester, 'Try again');
      await waitForText(tester, 'No backup here: Folder “Gym copies”');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(RestorePage), findsNothing);
      expect(find.text('Your training can’t be opened'), findsOneWidget);
      await end(tester);
    });

    testWidgets('found while the app is open: said at once', (tester) async {
      await train(tester);
      await start(tester);
      await turnOn(tester);
      damage();
      await tap(tester, 'Back up now');
      await waitForText(tester, 'The file with your training is damaged');
      expect(services!.backup.failure, BackupFailure.databaseDamaged);
      expect(android.deleted, isNot(contains(database().path)));
      await end(tester);
      expect(database().existsSync(), isTrue);
    });
  });

  testWidgets('a workout is finished at once, however long the folder takes, '
      'and closing the app right after loses nothing', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    folders.first.silent = 'write';
    await rest(tester);
    await beside(
      tester,
      () => services!.database.write((writer) async {
        await writer.change(Workouts.table, 'w2', [Workouts.ended(null)]);
      }),
    );
    final time = Stopwatch()..start();
    await beside(tester, () => finishWorkout(services!.database));
    expect(time.elapsedMilliseconds, lessThan(2000));
    expect(services!.backup.isOn, isTrue);
    expect(find.byType(RestorePage), findsNothing);
    expect(BackupJob.patience.inDays, 7);
    await end(tester);
  });
}
