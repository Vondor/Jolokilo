// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// How the pages look when the backup goes to one's own Nextcloud. It is a
/// real server on this computer, see `support/cloud.dart`.
@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/features/backup/backup_page.dart';
import 'package:jolokilo/features/backup/nextcloud_folder_page.dart';
import 'package:jolokilo/features/backup/nextcloud_page.dart';
import 'package:jolokilo/features/backup/restore_page.dart';
import 'package:jolokilo/widgets/app_radio_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../platform/backup/fake_nextcloud.dart';
import '../../support/looks.dart';
import '../../support/services.dart';
import 'samples.dart';

void main() {
  late Directory certificates;
  late ThrowawayCertificate certificate;
  late CloudOfTest cloud;
  late FoldersOfTest folders;

  setUpAll(() async {
    certificates = await Directory.systemTemp.createTemp('cloud-looks');
    certificate = await CloudOfTest.certificate(certificates);
  });
  tearDownAll(() => certificates.delete(recursive: true));
  setUp(() async {
    cloud = await CloudOfTest.start(certificate);
    folders = FoldersOfTest();
  });
  tearDown(() => cloud.close());

  Future<AppServices> empty(WidgetTester tester) => openServices(
    tester,
    backupFolder: folders,
    nextcloud: cloud.access,
    now: () => at(29, 19, 0),
  );
  Future<AppServices> used(WidgetTester tester) async => (await openSplit(
    tester,
    backupFolder: folders,
    nextcloud: cloud.access,
  )).$1;

  Future<AppServices> on(
    WidgetTester tester, {
    List<(Moment, String?)>? runs,
    bool upToDate = true,
    Moment? waitingSince,
  }) => openWithBackup(
    tester,
    folders,
    cloud: cloud,
    runs: runs ?? [(at(29, 17, 42), null)],
    upToDate: upToDate,
    waitingSince: waitingSince,
  );

  void count(int files) {
    for (var i = 0; i < files; i++) {
      cloud.put(at(29 - i, 17, 42), files - i, '01234567', broken);
    }
  }

  // The address and the browser.

  Widget address() => const NextcloudPage(turnOn: true);

  looks('cloud_address', page: address, services: empty, prepare: known);

  looks(
    'cloud_address_wrong',
    page: address,
    services: empty,
    prepare: (tester) async {
      await known(tester);
      await tester.enterText(find.byType(TextField).first, 'my cloud');
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await waitForText(tester, texts(tester, NextcloudPage).cloudNotAnAddress);
    },
  );

  looks(
    'cloud_address_empty',
    page: address,
    services: empty,
    prepare: (tester) async {
      await known(tester);
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await waitForText(tester, texts(tester, NextcloudPage).cloudNoAddress);
    },
  );

  for (final (name, folder) in [
    // Too long for one line, also in the line below.
    ('folder', 'Family Example/Backups of our phones'),
    ('folder_wrong', r'Backups\Phone'),
  ]) {
    looks(
      'cloud_address_$name',
      page: address,
      services: empty,
      prepare: (tester) async {
        await known(tester);
        await tester.enterText(find.byType(TextField).last, folder);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
      },
    );
  }

  /// Begun before the app and outside the made-up time, so that no timer is
  /// left for the test.
  Future<AppServices> waiting(WidgetTester tester) async {
    await tester.runAsync(() async {
      cloud.access.signIn(CloudOfTest.host, turnOn: true).ignore();
      while (cloud.opened == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    return empty(tester);
  }

  looks('cloud_waiting', page: address, services: waiting, prepare: known);

  looks(
    'backup_cloud_waiting',
    page: BackupPage.new,
    services: waiting,
    prepare: (tester) async {
      await waitForText(tester, texts(tester, BackupPage).cloudRowWaiting);
      await known(tester);
    },
  );

  // The backup goes there.

  looks(
    'backup_cloud',
    page: BackupPage.new,
    services: (tester) {
      count(10);
      return on(tester);
    },
    prepare: (tester) async {
      await waitUntil(tester, () => job(tester).count == 10);
      await done(tester);
    },
  );

  looks(
    'backup_cloud_offline',
    page: BackupPage.new,
    services: (tester) {
      cloud.goAway();
      return on(tester, upToDate: false);
    },
    prepare: (tester) async {
      await waitUntil(tester, () => job(tester).isOffline);
      await done(tester);
    },
  );

  looks(
    'backup_cloud_gone',
    page: BackupPage.new,
    services: (tester) {
      cloud.server.isPasswordValid = false;
      return on(tester, upToDate: false);
    },
    prepare: (tester) async {
      await waitUntil(
        tester,
        () => job(tester).failure == BackupFailure.placeGone,
      );
      await done(tester);
    },
  );

  for (final (name, failure) in [
    ('full', BackupFailure.placeFull),
    ('refused', BackupFailure.placeRefused),
  ]) {
    looks(
      'backup_cloud_$name',
      page: BackupPage.new,
      services: (tester) {
        count(10);
        return on(
          tester,
          runs: [(at(27, 11, 20), null), (at(29, 17, 42), failure.stored)],
        );
      },
      prepare: (tester) async {
        await waitUntil(tester, () => job(tester).count == 10);
        await done(tester);
      },
    );
  }

  looks(
    'backup_cloud_turn_off',
    page: BackupPage.new,
    services: on,
    prepare: (tester) async {
      await waitUntil(tester, () => job(tester).count == 0);
      await done(tester);
      await lookAt(tester);
      await reach(tester, texts(tester, BackupPage).backupTurnOff, BackupPage);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
    },
  );

  looks(
    'backup_cloud_remains',
    page: BackupPage.new,
    services: (tester) {
      cloud.goAway();
      return on(tester);
    },
    prepare: (tester) async {
      await done(tester);
      job(tester).turnOff().ignore();
      await waitForText(tester, texts(tester, BackupPage).cloudRemainsTitle);
      await done(tester);
    },
  );

  looks(
    'backup_cloud_remains_in_use',
    page: BackupPage.new,
    services: (tester) {
      count(10);
      cloud.signIn(remains: [CloudOfTest.host]);
      return on(tester);
    },
    prepare: (tester) async {
      await waitUntil(tester, () => job(tester).count == 10);
      await done(tester);
    },
  );

  looks(
    'backup_cloud_signed_in',
    page: BackupPage.new,
    services: (tester) {
      cloud.signIn();
      return used(tester);
    },
    prepare: done,
  );

  looks(
    'backup_cloud_move',
    page: BackupPage.new,
    services: on,
    prepare: (tester) async {
      await waitUntil(tester, () => job(tester).count == 0);
      await done(tester);
      await lookAt(tester);
      await reach(tester, texts(tester, BackupPage).backupMove, BackupPage);
      await tester.pumpAndSettle();
      expect(find.text(texts(tester, BackupPage).backupWhere), findsOneWidget);
    },
  );

  looks(
    'home_no_backup_cloud',
    services: (tester) {
      cloud.server.isPasswordValid = false;
      return on(
        tester,
        runs: [(at(20, 18, 42), null)],
        upToDate: false,
        waitingSince: at(21, 18, 0),
      );
    },
    prepare: done,
  );

  // The folder there.

  looks(
    'cloud_folder',
    page: NextcloudFolderPage.new,
    services: (tester) {
      cloud.signIn(folder: 'Backups/Jolokilo');
      return on(tester);
    },
    prepare: known,
  );

  for (final (name, failure) in [
    ('missing', BackupFailure.placeMissing),
    ('no_folder', BackupFailure.placeNoFolder),
    ('read_only', BackupFailure.placeReadOnly),
  ]) {
    looks(
      'backup_cloud_$name',
      page: BackupPage.new,
      services: (tester) {
        cloud.signIn(
          folder: 'Family Example/Backups of our phones/Jolokilo',
          isKnown: name == 'missing',
        );
        if (name == 'no_folder') {
          cloud.server.files['Family Example'] = CloudFile([1], DateTime.now());
        }
        return on(
          tester,
          runs: [(at(27, 11, 20), null), (at(29, 17, 42), failure.stored)],
        );
      },
      prepare: (tester) async {
        if (name == 'read_only') {
          await waitUntil(tester, () => job(tester).count == 0);
        }
        await done(tester);
      },
    );
  }

  // Getting one back.

  Future<void> listed(WidgetTester tester) =>
      waitUntil(tester, () => find.byType(AppRadioRow).evaluate().isNotEmpty);
  Future<void> loaded(WidgetTester tester) => waitUntil(
    tester,
    () =>
        find.text(texts(tester, RestorePage).backupLooking).evaluate().isEmpty,
  );

  looks(
    'restore_cloud',
    page: RestorePage.new,
    services: (tester) async {
      await tester.runAsync(() => putFiles(folders, ten, cloud: cloud));
      return on(tester);
    },
    prepare: listed,
  );

  looks(
    'restore_cloud_new_phone',
    page: RestorePage.new,
    services: (tester) async {
      await tester.runAsync(() => putFiles(folders, ten, cloud: cloud));
      cloud.signIn();
      return empty(tester);
    },
    prepare: listed,
  );

  looks(
    'restore_cloud_empty',
    page: RestorePage.new,
    services: (tester) {
      cloud.signIn();
      return empty(tester);
    },
    prepare: loaded,
  );

  looks(
    'restore_cloud_offline',
    page: RestorePage.new,
    services: (tester) {
      cloud
        ..signIn()
        ..goAway();
      return empty(tester);
    },
    prepare: loaded,
  );

  looks(
    'restore_cloud_damaged',
    page: RestorePage.new,
    services: (tester) {
      cloud.signIn();
      count(3);
      return empty(tester);
    },
    prepare: (tester) async {
      await listed(tester);
      await lookAt(tester);
      await reach(tester, texts(tester, RestorePage).backupUse, RestorePage);
      await waitForText(tester, texts(tester, RestorePage).backupNotUsed);
    },
  );

  for (final (name, family) in [
    ('', 'Family Example/Backups of our'),
    ('_long', 'FamilyExampleSharedFiles/BackupsOfAllOurDevicesAndOur'),
  ]) {
    looks(
      'restore_cloud_folders$name',
      page: RestorePage.new,
      services: (tester) {
        cloud.signIn();
        for (final (folder, day, files) in [
          ('Jolokilo', 12, 3),
          ('$family${name.isEmpty ? ' phones' : 'Phones'}/Jolokilo', 29, 10),
          ('$family${name.isEmpty ? ' tablets' : 'Tablets'}/Jolokilo', 3, 1),
        ]) {
          cloud.server.makeFolder(folder);
          for (var i = 0; i < files; i++) {
            final file =
                'jolokilo-2026-12-${'$day'.padLeft(2, '0')}-17.42-'
                '01234567-${i + 1}.jolokilo';
            cloud.server.files['$folder/$file'] = CloudFile(
              broken,
              DateTime.utc(2026, 12, day, 17, 42, i),
            );
          }
        }
        return empty(tester);
      },
      prepare: loaded,
    );
  }

  looks(
    'restore_cloud_only_here',
    page: RestorePage.new,
    services: (tester) {
      cloud.signIn();
      count(3);
      cloud.server.canSearch = false;
      return empty(tester);
    },
    prepare: listed,
  );

  looks(
    'restore_cloud_no_search',
    page: RestorePage.new,
    services: (tester) {
      cloud
        ..signIn()
        ..server.canSearch = false;
      return empty(tester);
    },
    prepare: loaded,
  );

  looks(
    'cloud_folder_look',
    page: () => NextcloudFolderPage(lookWith: cloud.access),
    services: (tester) {
      cloud.signIn();
      return empty(tester);
    },
    prepare: known,
  );

  // What the app asks when it opens again with what was there.
  looks(
    'restored_cloud',
    services: (tester) async {
      cloud.signIn();
      return (await used(tester))
        ..restoreNote = RestoreNote(
          made: at(12, 18, 42),
          plans: 17,
          workouts: 412,
          isFromFolder: true,
          place: BackupPlaceKind.nextcloud,
        );
    },
    prepare: (tester) async {
      await waitForText(tester, onHome(tester).backupBackTitle);
      await known(tester);
    },
  );
}
