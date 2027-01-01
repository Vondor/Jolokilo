// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The whole way with one's own Nextcloud: the app as `main` starts it, a real
/// database, real backups and a server on this computer. Only the browser and
/// the phone's secret storage are made up.
@TestOn('linux')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/app.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/database_gate.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/backup/nextcloud_page.dart';
import 'package:jolokilo/features/backup/restore_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_radio_row.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backup/support.dart';
import '../../data/support.dart';
import '../../platform/backup/fake_nextcloud.dart';
import '../../support/backup.dart';
import '../../support/cloud.dart';
import '../../support/looks.dart';
import '../../support/services.dart';

void main() {
  late Directory certificates;
  late ThrowawayCertificate certificate;
  late CloudOfTest cloud;
  late FoldersOfTest folders;
  late Directory phone;
  late AndroidLikeFactory android;
  final phones = <Directory>[];
  AppServices? services;

  Directory newPhone() {
    final phone = Directory.systemTemp.createTempSync('jolokilo');
    phones.add(phone);
    return phone;
  }

  setUpAll(() async {
    certificates = await Directory.systemTemp.createTemp('cloud-flow');
    certificate = await CloudOfTest.certificate(certificates);
  });
  tearDownAll(() => certificates.delete(recursive: true));
  setUp(() async {
    cloud = await CloudOfTest.start(certificate);
    folders = FoldersOfTest();
    android = AndroidLikeFactory();
    phone = newPhone();
  });
  tearDown(() async {
    await cloud.close();
    for (final it in phones) {
      it.deleteSync(recursive: true);
    }
    phones.clear();
  });

  Future<void> train(WidgetTester tester) => tester.runAsync(() async {
    final database = await openerFor(phone).open();
    await fill(database);
    await database.write((writer) => writer.setSetting('language', null));
    await finishWorkout(database);
    await database.close();
  });

  Future<T> beside<T>(WidgetTester tester, Future<T> Function() action) async {
    final result = action();
    var isDone = false;
    result.whenComplete(() => isDone = true).ignore();
    await waitUntil(tester, () => isDone);
    return result;
  }

  /// A path may break after each slash, with a sign that nobody sees.
  String withoutBreaks(String text) => text.replaceAll('\u200b', '');

  bool plain(WidgetTester tester, String text) => tester
      .widgetList<Text>(find.byType(Text))
      .any((it) => withoutBreaks(it.data ?? '').contains(text));

  List<String> namesIn(String folder) => [
    for (final it in cloud.server.files.keys)
      if (it.startsWith('$folder/') && !cloud.server.files[it]!.isFolder) it,
  ];

  /// One more finished workout, so a backup is made at once.
  Future<void> addWorkout(WidgetTester tester, String id) => beside(tester, () {
    final now = Moment.now();
    return services!.database.write(
      (writer) => writer.add(
        Workouts.table,
        Workout(
          id: id,
          planId: null,
          folderId: null,
          planName: 'Push',
          folderName: null,
          started: now,
          ended: now,
        ),
      ),
    );
  });

  Future<void> rest(WidgetTester tester, {int times = 20}) async {
    for (var i = 0; i < times; i++) {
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

  /// As after Android ended the app: nothing but what is stored is left.
  Future<void> start(WidgetTester tester) async {
    setPhone(tester, size: const Size(390, 1400));
    cloud.restart();
    await tester.pumpWidget(
      DatabaseGate(
        key: UniqueKey(),
        open: () async => services = await servicesIn(
          phone,
          factory: android,
          backupFolder: folders,
          nextcloud: cloud.access,
        ),
        takeCopy: ({required insteadOfDamaged}) => openerFor(
          phone,
          factory: android,
        ).takeNewestCopy(insteadOfDamaged: insteadOfDamaged),
        rescue: () async =>
            (backupsOf(phone, null, factory: android), folders, cloud.access),
        app: (services, settings) =>
            JolokiloApp(services: services, settings: settings),
      ),
    );
  }

  Future<void> quiet(WidgetTester tester) => waitUntil(
    tester,
    () => services!.backup.isRead && !services!.backup.isRunning,
  );

  Future<void> end(WidgetTester tester) async {
    await rest(tester);
    // A real phone would take its timers with it.
    cloud.access.cancel().ignore();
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

  /// Types the address and agrees in the browser.
  Future<void> connect(WidgetTester tester) async {
    await waitForText(tester, 'Where is your Nextcloud?');
    await tester.enterText(find.byType(TextField).first, CloudOfTest.host);
    await tap(tester, 'Connect');
    await waitForText(tester, 'Allow it in the browser');
    cloud.agree();
  }

  Future<void> turnOn(WidgetTester tester) async {
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Backed up');
    await quiet(tester);
  }

  /// Another phone: it knows nothing and has to ask again.
  void takeNewPhone() {
    phone = newPhone();
    folders.picked = null;
    cloud.secrets.content = null;
    cloud.server.forgetSignIn();
  }

  testWidgets('turned on, allowed, backed up; nothing goes online before '
      '"Connect"', (tester) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    expect(find.textContaining('Type the address'), findsNothing);
    await tap(tester, 'Connect');
    expect(find.textContaining('Type the address'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'my cloud');
    await tester.pump();
    expect(find.textContaining('Type the address'), findsNothing);
    await tap(tester, 'Connect');
    await waitUntil(
      tester,
      () => find.textContaining('This is not an address').evaluate().isNotEmpty,
    );
    await rest(tester);
    expect((cloud.connections, cloud.opened), (0, 0));

    await connect(tester);
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    await tester.pumpAndSettle(); // the page may still be sliding out
    expect(find.byType(NextcloudPage), findsNothing);
    expect(find.text('Nextcloud, cloud.example.org\nJolokilo'), findsOneWidget);
    expect(find.textContaining('sam@example.org'), findsOneWidget);
    await waitForText(tester, '1 backup');
    expect((cloud.names.length, cloud.opened), (1, 1));
    expect(services!.backup.place, BackupPlaceKind.nextcloud);
    await end(tester);
  });

  testWidgets('in a folder of theirs: made, shown, and moved without the '
      'browser', (tester) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    expect(find.textContaining('its own folder, “Jolokilo”'), findsOneWidget);
    final folder = find.byType(TextField).last;
    await tester.enterText(folder, r'My\\Backups');
    await tester.pump();
    expect(find.textContaining('A folder can’t have'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, CloudOfTest.host);
    await tap(tester, 'Connect');
    await rest(tester);
    expect((cloud.connections, cloud.opened), (0, 0));
    await tester.enterText(folder, ' /Backups/ ');
    await tester.pump();
    expect(find.textContaining('A folder can’t have'), findsNothing);
    expect(plain(tester, 'its own folder, “Backups/Jolokilo”'), isTrue);
    await tap(tester, 'Connect');
    await waitForText(tester, 'Allow it in the browser');
    cloud.agree();
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    expect(namesIn('Backups/Jolokilo'), hasLength(1));
    expect(plain(tester, 'cloud.example.org\nBackups/Jolokilo'), isTrue);

    await tap(tester, 'Move to another place');
    await tap(tester, 'Another folder in this Nextcloud');
    await waitForText(tester, 'Which folder in your Nextcloud?');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Backups',
    );
    await tester.enterText(find.byType(TextField), 'Backups/Phone');
    await tap(tester, 'Use this folder');
    await waitUntil(
      tester,
      () => namesIn('Backups/Phone/Jolokilo').length == 1,
    );
    await quiet(tester);
    await tester.pumpAndSettle();
    expect(plain(tester, 'Backups/Phone/Jolokilo'), isTrue);
    expect(namesIn('Backups/Jolokilo'), hasLength(1));
    expect((cloud.opened, cloud.server.isPasswordValid), (1, true));
    await end(tester);
  });

  testWidgets('the folder was renamed: said, and only the user makes a new '
      'one', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    cloud.server.rename('Jolokilo', 'Renamed');
    // Nothing was trained since: opening the page is enough to see it.
    await tap(tester, 'Backup');
    await waitForText(tester, 'The last backup didn’t work');
    await quiet(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('no longer in your Nextcloud'), findsOneWidget);
    expect(find.textContaining('can make it again'), findsOneWidget);
    expect(find.textContaining('name it “Jolokilo” again'), findsOneWidget);
    expect(find.text('Backed up'), findsNothing);
    expect(cloud.names, isEmpty);

    // Nobody can make it here, so nothing says so. With a search it would just
    // be found under its new name.
    cloud.server.canSearch = false;
    await tap(tester, 'Get a backup back');
    await waitForText(tester, 'Type the folder');
    expect(find.textContaining('no longer in your Nextcloud'), findsOneWidget);
    expect(find.textContaining('can make it again'), findsNothing);
    await tester.pumpAndSettle();
    await lookAt(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await quiet(tester);
    await tester.pumpAndSettle();
    await tap(tester, 'Pick another folder');
    await waitForText(tester, 'Which folder in your Nextcloud?');
    await tap(tester, 'Use this folder');
    await waitUntil(tester, () => cloud.names.length == 1);
    await quiet(tester);
    await tester.pumpAndSettle();
    expect(find.text('The last backup didn’t work'), findsNothing);
    expect(namesIn('Renamed'), hasLength(1));
    await end(tester);
  });

  testWidgets(
    'our folder was renamed: its new name typed is only the one around '
    'a new one',
    (tester) async {
      await train(tester);
      await start(tester);
      await turnOn(tester);
      cloud.server.rename('Jolokilo', 'Old');
      await addWorkout(tester, 'later');
      await tap(tester, 'Pick another folder');
      await waitForText(tester, 'Which folder in your Nextcloud?');
      await tester.enterText(find.byType(TextField), 'old');
      await tap(tester, 'Use this folder');
      await waitUntil(tester, () => namesIn('Old/Jolokilo').length == 1);
      await quiet(tester);
      await tester.pumpAndSettle();
      expect(plain(tester, 'cloud.example.org\nOld/Jolokilo'), isTrue);
      await waitForText(tester, '1 backup');
      expect(namesIn('Old'), hasLength(2)); // also those below it
      await end(tester);
    },
  );

  testWidgets('a folder where a file is in the way: no word of "no backup" '
      'below the last good one', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    cloud.server.files
      ..removeWhere((path, _) => path.startsWith('Jolokilo'))
      ..['Jolokilo'] = CloudFile([1], DateTime.now());
    await addWorkout(tester, 'later');
    await waitForText(tester, 'The last backup didn’t work');
    await quiet(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('The last good one'), findsOneWidget);
    expect(find.textContaining('No backup'), findsNothing);
    await end(tester);
  });

  testWidgets(
    'only the address of the server goes online, also in the folder',
    (tester) async {
      await train(tester);
      await start(tester);
      await openBackup(tester);
      await tap(tester, 'Nextcloud');
      await waitForText(tester, 'Where is your Nextcloud?');
      expect(plain(tester, 'its own folder, “Jolokilo”'), isTrue);
      expect(find.text('Folder (optional)'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).last,
        'https://cloud.example.org/apps/files/?dir=/Backups',
      );
      await tester.pump();
      expect(find.textContaining('the address of a page'), findsOneWidget);
      expect(plain(tester, 'its own folder'), isFalse);
      // Without the https it is one only if it is of the server above.
      await tester.enterText(
        find.byType(TextField).last,
        'cloud.example.org/apps/files',
      );
      await tester.pump();
      expect(find.textContaining('the address of a page'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'cloud.example.org');
      await tester.pump();
      expect(find.textContaining('the address of a page'), findsOneWidget);
      expect(
        find.text('Jolokilo connects only to this address.'),
        findsOneWidget,
      );
      await end(tester);
    },
  );

  for (final (name, fault) in <(String, Future<bool> Function(HttpRequest))>[
    ('forbidden', always(403)),
    ('not understood', always(400)),
    (
      'cut off',
      (request) async {
        await cutOff(request);
        return true;
      },
    ),
  ]) {
    testWidgets('only the search is $name: the folder that is known opens all '
        'the same', (tester) async {
      await train(tester);
      await start(tester);
      await turnOn(tester);
      await end(tester);
      cloud.server.fault = (request) async =>
          request.method == 'SEARCH' && await fault(request);
      takeNewPhone();
      await start(tester);
      await tap(tester, 'I have a backup');
      await tap(tester, 'Nextcloud');
      await connect(tester);
      await waitForText(tester, 'Use this backup');
      expect(plain(tester, 'cloud.example.org\nJolokilo'), isTrue);
      await end(tester);
    });
  }

  testWidgets('a new phone finds the folder by itself', (tester) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    await tester.enterText(find.byType(TextField).last, 'Backups');
    await connect(tester);
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    final before = await stored(tester);
    await end(tester);

    takeNewPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    // Nobody is asked for it here.
    expect(find.byType(TextField), findsOneWidget);
    await connect(tester);
    await waitForText(tester, 'Use this backup');
    expect(plain(tester, 'cloud.example.org\nBackups/Jolokilo'), isTrue);
    expect(cloud.server.files, isNot(contains('Jolokilo')));
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Everything is back');
    expect(await stored(tester), before);
    expect(plain(tester, 'Backups/Jolokilo'), isTrue);
    await tap(tester, 'Yes, turn backup on');
    await waitUntil(tester, () => namesIn('Backups/Jolokilo').length == 2);
    await quiet(tester);
    expect(cloud.names, isEmpty);
    await end(tester);
  });

  testWidgets('a new phone, and backups in two folders: the user says which, '
      'and the newest is first', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await end(tester);
    // Shortened they would look the same.
    const old = 'Things of years ago/From my last and';
    cloud.server
      ..makeFolder('$old phone/Jolokilo')
      ..files['$old phone/Jolokilo/'
          'jolokilo-2026-01-02-10.00-01234567-1.jolokilo'] = CloudFile([
        1,
        2,
        3,
      ], DateTime.now())
      ..makeFolder('$old tablet/Jolokilo')
      ..files['$old tablet/Jolokilo/'
          'jolokilo-2026-01-01-10.00-01234567-1.jolokilo'] = CloudFile([
        1,
        2,
        3,
      ], DateTime.now());
    takeNewPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Which folder?');
    expect(find.text('Use this backup'), findsNothing);
    final rows = [
      for (final it in tester.widgetList<AppRow>(find.byType(AppRow))) it.title,
    ];
    expect(rows.map(withoutBreaks), [
      'Jolokilo',
      '$old phone/Jolokilo',
      '$old tablet/Jolokilo',
    ]);
    expect(find.text('Another folder'), findsNothing);
    await tap(tester, rows.last);
    await waitForText(tester, 'Use this backup');
    expect(plain(tester, 'cloud.example.org\n$old tablet/Jolokilo'), isTrue);
    expect(find.byType(AppRadioRow), findsOneWidget);
    // The wrong one: back to all of them, and not to the browser.
    final opened = cloud.opened;
    await tap(tester, 'Another folder');
    await waitForText(tester, 'Which folder?');
    await tap(tester, rows[1]);
    await waitForText(tester, 'Use this backup');
    expect(plain(tester, '$old phone/Jolokilo'), isTrue);
    expect(cloud.opened, opened);
    await end(tester);
  });

  testWidgets('a server that can not search: the user types the folder', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await end(tester);
    cloud.server
      ..rename('Jolokilo', 'Backups')
      ..rename('Backups', 'Backups/Jolokilo')
      ..makeFolder('Backups')
      ..canSearch = false;
    takeNewPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Your Nextcloud can’t search for your backups');
    expect(plain(tester, 'not in this folder: Jolokilo.'), isTrue);
    await tap(tester, 'Type the folder');
    await waitForText(tester, 'Which folder in your Nextcloud?');
    expect(find.text('Folder'), findsOneWidget);
    expect(find.text('Folder (optional)'), findsNothing);
    await tester.enterText(find.byType(TextField), 'https://x');
    await tester.pump();
    expect(find.textContaining('Jolokilo looks here'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Nowhere');
    await tap(tester, 'Look there');
    await waitUntil(
      tester,
      () => plain(tester, 'not in this folder: Nowhere/Jolokilo.'),
    );
    await tap(tester, 'Type the folder');
    await tester.enterText(find.byType(TextField), 'Backups');
    await tap(tester, 'Look there');
    await waitForText(tester, 'Use this backup');
    expect(cloud.server.files, isNot(contains('Nowhere')));
    await end(tester);
  });

  testWidgets('a server that can not search, and newer backups in another '
      'folder: said above the list, and the other one can be typed', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    cloud.server
      ..makeFolder('Backups/Jolokilo')
      ..files['Backups/${namesIn('Jolokilo').single}'] =
          cloud.server.files[namesIn('Jolokilo').single]!;
    await end(tester);
    cloud.server.canSearch = false;
    takeNewPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Use this backup');
    expect(plain(tester, 'cloud.example.org\nJolokilo'), isTrue);
    expect(find.textContaining('only the backups in this folder'), findsOne);
    await tap(tester, 'Another folder');
    await waitForText(tester, 'Which folder in your Nextcloud?');
    await tester.enterText(find.byType(TextField), 'Backups');
    await tap(tester, 'Look there');
    await waitForText(tester, 'Use this backup');
    expect(plain(tester, 'cloud.example.org\nBackups/Jolokilo'), isTrue);

    // Also when the page is opened again.
    await tap(tester, 'Cancel');
    await tap(tester, 'I have a backup');
    await waitForText(tester, 'Use this backup');
    expect(find.textContaining('only the backups in this folder'), findsOne);
    expect(find.text('Another folder'), findsOneWidget);
    // By now it can: the app finds out as soon as somebody asks.
    cloud.server.canSearch = true;
    await tap(tester, 'Another folder');
    await waitForText(tester, 'Which folder?');
    await tap(tester, 'Jolokilo');
    await waitForText(tester, 'Use this backup');
    expect(
      find.textContaining('only the backups in this folder'),
      findsNothing,
    );
    await end(tester);
  });

  testWidgets('"Another folder", and the only one there is stays the only one: '
      'typed or not, and the page opens once', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    Future<void> tapTwice() async {
      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Another folder'),
      );
      button.onPressed!();
      button.onPressed!();
      await waitForText(tester, 'Which folder in your Nextcloud?');
      await tester.pumpAndSettle();
      expect(
        find.text('Which folder in your Nextcloud?', skipOffstage: false),
        findsOneWidget,
      );
      await lookAt(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await waitForText(tester, 'Use this backup');
    }

    await tap(tester, 'Get a backup back');
    await waitForText(tester, 'Use this backup');
    await tapTwice();
    expect(find.text('Another folder'), findsOneWidget);
    cloud.server.canSearch = false;
    await tapTwice();
    // The page knows by now that it can't search.
    await tapTwice();
    expect(find.text('Another folder'), findsOneWidget);
    await end(tester);
  });

  testWidgets('backups found in a folder of another name: the page says in '
      'which folder the backup goes on, and it does', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await end(tester);
    cloud.server.rename('Jolokilo', 'Archive');
    final before = namesIn('Archive');
    takeNewPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Use this backup');
    expect(plain(tester, 'cloud.example.org\nArchive'), isTrue);
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Everything is back');
    expect(plain(tester, 'Archive/Jolokilo'), isTrue);
    await tap(tester, 'Yes, turn backup on');
    await waitUntil(tester, () => namesIn('Archive/Jolokilo').length == 1);
    await quiet(tester);
    expect(services!.backup.failure, isNull);
    expect(namesIn('Archive'), containsAll(before));
    await end(tester);
  });

  testWidgets('a field, a keyboard for addresses, and no corrections', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.keyboardType, TextInputType.url);
    expect((field.autocorrect, field.enableSuggestions), (false, false));
    await end(tester);
  });

  for (final (name, leave) in [
    (
      'Cancel',
      (WidgetTester tester) async {
        await tap(tester, 'Cancel');
      },
    ),
    (
      'back',
      (WidgetTester tester) async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      },
    ),
  ]) {
    testWidgets('$name while it waits: off, also if the yes comes later', (
      tester,
    ) async {
      await train(tester);
      await start(tester);
      await openBackup(tester);
      await tap(tester, 'Nextcloud');
      await waitForText(tester, 'Where is your Nextcloud?');
      await tester.enterText(find.byType(TextField).first, CloudOfTest.host);
      await tap(tester, 'Connect');
      await waitForText(tester, 'Open the browser again');
      await tap(tester, 'Open the browser again');
      expect(cloud.opened, 2);
      await leave(tester);
      await waitForText(tester, 'Your own cloud');
      cloud.agree();
      await rest(tester, times: 60);
      expect((cloud.access.isWaiting, cloud.access.isSignedIn), (false, false));
      expect((services!.backup.isOn, cloud.names.length), (false, 0));
      await end(tester);
    });
  }

  testWidgets('Android ends the app behind the browser: after the yes it is '
      'on by itself', (tester) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    await tester.enterText(find.byType(TextField).first, CloudOfTest.host);
    await tap(tester, 'Connect');
    await waitForText(tester, 'Allow it in the browser');
    final kept = cloud.secrets.content;
    await end(tester);
    cloud.secrets.content = kept;

    await start(tester);
    await openBackup(tester);
    await waitForText(tester, 'Waiting for your yes in the browser');
    // Whoever taps it is where they were.
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Allow it in the browser');
    cloud.agree();
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    expect(cloud.names, hasLength(1));
    await end(tester);
  });

  testWidgets('the sign-in ran out while the app was away: the page for the '
      'address says so', (tester) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    await tester.enterText(find.byType(TextField).first, CloudOfTest.host);
    await tap(tester, 'Connect');
    await waitForText(tester, 'Allow it in the browser');
    final kept =
        jsonDecode(utf8.decode(cloud.secrets.content!)) as Map<String, Object?>;
    await end(tester);
    final pending = kept['pending']! as Map<String, Object?>;
    pending['started_utc_ms'] =
        (pending['started_utc_ms']! as int) -
        const Duration(minutes: 30).inMilliseconds;
    cloud.secrets.content = utf8.encode(jsonEncode(kept));

    await start(tester);
    await openBackup(tester);
    await waitUntil(tester, () => !cloud.access.isWaiting);
    await waitForText(tester, 'Your own cloud');
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    expect(find.textContaining('That took too long'), findsOneWidget);
    await end(tester);
  });

  testWidgets('the yes comes while the page for getting a backup back is open '
      'again: the list, and no second question for the address', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await end(tester);
    takeNewPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    await tester.enterText(find.byType(TextField).first, CloudOfTest.host);
    await tap(tester, 'Connect');
    await waitForText(tester, 'Allow it in the browser');
    final kept = cloud.secrets.content;
    await end(tester);
    cloud.secrets.content = kept;

    await start(tester);
    await tap(tester, 'I have a backup');
    await waitForText(tester, 'Where are your backups?');
    // Here it is no matter that the folder is lost with the phone.
    expect(find.text('On the phone or its memory card'), findsOneWidget);
    expect(find.text('Doesn’t help if the phone is lost'), findsNothing);
    cloud.agree();
    await waitForText(tester, 'Use this backup');
    expect(find.text('Nextcloud, cloud.example.org\nJolokilo'), findsOneWidget);
    expect((cloud.opened, services!.backup.isOn), (2, false));
    await end(tester);
  });

  testWidgets('no connection while it waits: said, and it goes on', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    await tester.enterText(find.byType(TextField).first, CloudOfTest.host);
    await tap(tester, 'Connect');
    await waitForText(tester, 'Allow it in the browser');
    // Just after the yes: until then nothing would ever be said.
    cloud
      ..server.fault = ((request) async {
        if (!request.uri.path.contains('/ocs/')) return false;
        await cutOff(request);
        return true;
      })
      ..agree();
    await waitForText(tester, 'No connection');
    expect(cloud.access.isWaiting, isTrue);
    cloud.comeBack();
    await tap(tester, 'Try again');
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    expect(cloud.opened, 1);
    await end(tester);
  });

  testWidgets('a phone without a browser says so', (tester) async {
    cloud.hasBrowser = false;
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'Nextcloud');
    await waitForText(tester, 'Where is your Nextcloud?');
    await tester.enterText(find.byType(TextField).first, CloudOfTest.host);
    await tap(tester, 'Connect');
    await waitUntil(
      tester,
      () => find.textContaining('Install a browser').evaluate().isNotEmpty,
    );
    expect(find.text('Connect'), findsOneWidget);
    await end(tester);
  });

  testWidgets('a new phone: sign in, pick one, everything is back, and it goes '
      'on there; only the picked one is fetched', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final before = await stored(tester);
    await addWorkout(tester, 'later');
    await waitUntil(tester, () => cloud.names.length == 2);
    await quiet(tester);
    await end(tester);

    takeNewPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await waitForText(tester, 'Where are your backups?');
    cloud.server.bytesFetched = 0;
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Use this backup');
    expect(find.byType(AppRadioRow), findsNWidgets(2));
    expect(cloud.server.bytesFetched, 0);
    await lookAt(tester);
    await tester.tap(find.byType(AppRadioRow).last);
    await tester.pumpAndSettle();
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Everything is back');
    expect(await stored(tester), before);
    final sizes = [
      for (final it in cloud.names)
        cloud.server.files['Jolokilo/$it']!.bytes!.length,
    ];
    expect(sizes, contains(cloud.server.bytesFetched));
    expect(services!.backup.isOn, isFalse);
    expect(find.textContaining('Nextcloud, cloud.example.org'), findsOneWidget);
    await tap(tester, 'Yes, turn backup on');
    await waitUntil(tester, () => cloud.names.length == 3);
    await quiet(tester);
    expect(
      (services!.backup.isOn, services!.backup.place),
      (true, BackupPlaceKind.nextcloud),
    );
    expect(services!.backup.failure, isNull);
    await end(tester);
  });

  testWidgets('"Not now" on the new phone gives the sign-in back', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await end(tester);
    takeNewPhone();
    await start(tester);
    await tap(tester, 'I have a backup');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Everything is back');
    await tap(tester, 'Not now');
    await waitUntil(tester, () => !cloud.server.isPasswordValid);
    expect((cloud.access.isSignedIn, services!.backup.isOn), (false, false));
    expect(cloud.names, hasLength(1));
    await end(tester);
  });

  testWidgets('from a Nextcloud while the backups go into a folder: they still '
      'do, and the app is signed out again', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final before = await stored(tester);
    await end(tester);

    takeNewPhone();
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'A folder on this phone');
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    await addWorkout(tester, 'other');
    await quiet(tester);
    await tap(tester, 'Get a backup back');
    await tap(tester, 'Pick another place');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Nextcloud, cloud.example.org\nJolokilo');
    await tap(tester, 'Use this backup');
    await tap(tester, 'Yes, replace everything');
    await waitForText(tester, 'Everything is back');
    expect(await stored(tester), before);
    await tap(tester, 'Done');
    await waitUntil(tester, () => !cloud.server.isPasswordValid);
    expect(cloud.access.isSignedIn, isFalse);
    expect(
      (services!.backup.isOn, services!.backup.place),
      (true, BackupPlaceKind.folder),
    );
    await quiet(tester);
    await end(tester);
  });

  testWidgets('a look into another folder while the backups go into one: they '
      'still go there', (tester) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'A folder on this phone');
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    folders
      ..folders['Card'] = MemoryPlace()
      ..next = 'Card';
    await tap(tester, 'Get a backup back');
    await tap(tester, 'Pick another place');
    await tap(tester, 'A folder on this phone');
    await waitForText(tester, 'No backup here: Folder “Card”');
    expect((folders.picked, folders.visit.picked), ('Gym copies', 'Card'));
    await rest(tester);
    await lookAt(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await waitUntil(tester, () => folders.visit.picked == null);
    expect(find.textContaining('Gym copies'), findsWidgets);
    await addWorkout(tester, 'other');
    await quiet(tester);
    await waitUntil(tester, () => folders.first.files.length == 2);
    await quiet(tester);
    expect(folders.folders['Card']!.files, isEmpty);
    await end(tester);
  });

  testWidgets('a look into a folder while the backups go to a Nextcloud: they '
      'still do, and the folder is given back', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await tap(tester, 'Get a backup back');
    await tap(tester, 'Pick another place');
    await tap(tester, 'A folder on this phone');
    await waitUntil(tester, () => folders.visit.picked != null);
    // Not "Pick another place": the list from before has that, too.
    await waitForText(tester, 'No backup here: Folder “Gym copies”');
    expect(find.text('Use this backup'), findsNothing);
    expect(
      (services!.backup.isOn, services!.backup.place),
      (true, BackupPlaceKind.nextcloud),
    );
    await rest(tester);
    await lookAt(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await waitUntil(tester, () => folders.visit.picked == null);
    await addWorkout(tester, 'other');
    await quiet(tester);
    await waitUntil(tester, () => cloud.names.length == 2);
    await quiet(tester);
    expect(folders.first.files, isEmpty);
    expect(cloud.access.isSignedIn, isTrue);
    await end(tester);
  });

  testWidgets('the one that was picked is damaged: nothing changes, and the '
      'list says so from then on', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final before = await stored(tester);
    final name = cloud.names.single;
    final file = cloud.server.files['Jolokilo/$name']!;
    file.bytes![file.bytes!.length - 30] ^= 1;
    await tap(tester, 'Get a backup back');
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'This backup is damaged. Take another one.');
    await tap(tester, 'Done');
    await waitForText(tester, 'Damaged, can’t be used');
    expect(find.text('Use this backup'), findsNothing);
    expect(await stored(tester), before);
    await quiet(tester);

    // After signing in again it can be another file with that name.
    file.bytes![file.bytes!.length - 30] ^= 1;
    cloud.server.forgetSignIn();
    await tap(tester, 'Pick another place');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Use this backup');
    expect(find.text('Damaged, can’t be used'), findsNothing);
    await quiet(tester);
    await end(tester);
  });

  testWidgets('the password was taken back: one tap leads to the browser, '
      'without typing', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    cloud.server.forgetSignIn();
    await addWorkout(tester, 'later');
    await waitForText(tester, 'The last backup didn’t work');
    await quiet(tester);
    await tap(tester, 'Sign in again');
    await waitForText(tester, 'Allow it in the browser');
    expect(cloud.opened, 2);
    cloud.agree();
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    expect(cloud.names, hasLength(2));
    await end(tester);
  });

  testWidgets('turned off: the files stay, and the server takes the password '
      'back; if it can’t, the page says what to do', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    await tap(tester, 'Turn backup off');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn backup off').last);
    await waitUntil(tester, () => !cloud.server.isPasswordValid);
    await waitForText(tester, 'Your own cloud');
    await rest(tester);
    expect(find.text('Remove Jolokilo from your Nextcloud'), findsNothing);
    expect((cloud.names.length, cloud.secrets.content), (1, null));

    cloud.server.forgetSignIn();
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    cloud.goAway();
    await tap(tester, 'Turn backup off');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn backup off').last);
    await waitForText(tester, 'Remove Jolokilo from your Nextcloud');
    expect(find.text(CloudOfTest.host), findsOneWidget);
    await end(tester);

    // It is there until somebody has read it, and never tells them to remove
    // the entry that works.
    cloud
      ..comeBack()
      ..server.forgetSignIn();
    await start(tester);
    await openBackup(tester);
    await waitForText(tester, 'Remove Jolokilo from your Nextcloud');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    await waitForText(tester, 'Remove the old sign-in');
    expect(find.text('Remove Jolokilo from your Nextcloud'), findsNothing);
    expect(find.textContaining('Is there one too many?'), findsOneWidget);
    await tap(tester, 'Done');
    await waitUntil(
      tester,
      () => find.text('Remove the old sign-in').evaluate().isEmpty,
    );
    await end(tester);
    await start(tester);
    await openBackup(tester);
    await waitForText(tester, 'Backed up');
    expect(find.text('Remove the old sign-in'), findsNothing);
    await quiet(tester);
    await end(tester);
  });

  testWidgets('moved from the folder to the Nextcloud and back', (
    tester,
  ) async {
    await train(tester);
    await start(tester);
    await openBackup(tester);
    await tap(tester, 'A folder on this phone');
    await waitForText(tester, 'Backed up');
    await quiet(tester);
    await tap(tester, 'Move to another place');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await waitUntil(tester, () => cloud.names.length == 1);
    await quiet(tester);
    expect(services!.backup.place, BackupPlaceKind.nextcloud);
    await tap(tester, 'Move to another place');
    await tap(tester, 'A folder on this phone');
    await waitUntil(
      tester,
      () => services!.backup.place == BackupPlaceKind.folder,
    );
    await quiet(tester);
    await waitUntil(tester, () => !cloud.server.isPasswordValid);
    expect((services!.backup.isOn, cloud.names.length), (true, 1));
    await end(tester);
  });

  testWidgets('the database can’t be opened: from the Nextcloud, where the app '
      'is signed in already', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final before = await stored(tester);
    await end(tester);
    final database = openerFor(phone).files.database;
    database.openSync(mode: FileMode.append)
      ..setPositionSync(100)
      ..writeFromSync(List.filled(9000, 0xAB))
      ..closeSync();

    await start(tester);
    await waitForText(tester, 'Your training can’t be opened');
    await tap(tester, 'Get a backup back');
    await waitForText(tester, 'Nextcloud, cloud.example.org\nJolokilo');
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Use this backup?');
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Everything is back');
    expect(await stored(tester), before);
    await tap(tester, 'Yes, turn backup on');
    await waitUntil(tester, () => cloud.names.length == 2);
    await quiet(tester);
    expect(services!.backup.place, BackupPlaceKind.nextcloud);
    expect(cloud.opened, 1);
    await end(tester);
  });

  testWidgets('the database can’t be opened and nothing is known: signed in '
      'there', (tester) async {
    await train(tester);
    await start(tester);
    await turnOn(tester);
    final before = await stored(tester);
    await end(tester);
    takeNewPhone();
    await train(tester);
    openerFor(phone).files.database.openSync(mode: FileMode.append)
      ..setPositionSync(100)
      ..writeFromSync(List.filled(9000, 0xAB))
      ..closeSync();
    await start(tester);
    await tap(tester, 'Get a backup back');
    await tap(tester, 'Nextcloud');
    await connect(tester);
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Use this backup?');
    await tap(tester, 'Use this backup');
    await waitForText(tester, 'Everything is back');
    await tester.pumpAndSettle(); // the page may still be sliding out
    expect(find.byType(RestorePage), findsNothing);
    expect(await stored(tester), before);
    await tap(tester, 'Not now');
    await waitUntil(tester, () => !cloud.server.isPasswordValid);
    await end(tester);
  });
}
