// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/platform/backup/nextcloud_folder.dart';
import 'package:jolokilo/platform/backup/nextcloud_sign_in.dart';

import '../../data/backup/support.dart';
import '../../data/support.dart';
import 'fake_nextcloud.dart';

/// From the sign-in to a restored backup, with the real backups.
void main() {
  late Directory folder;
  late Directory certificates;
  late FakeNextcloud cloud;
  late ThrowawayCertificate certificate;
  late JolokiloDatabase database;
  late Backups backups;
  var clock = berlin('2026-12-29T18:05:00');

  setUp(() async {
    problems.clear();
    clock = berlin('2026-12-29T18:05:00');
    folder = await Directory.systemTemp.createTemp('nextcloud-backups');
    certificates = await Directory.systemTemp.createTemp('nextcloud-backups');
    certificate = await ThrowawayCertificate.make(certificates);
    cloud = await FakeNextcloud.start(certificate);
    database = await openerFor(folder).open();
    backups = backupsOf(folder, database, now: () => clock);
  });
  tearDown(() async {
    await database.close();
    await cloud.close();
    await folder.delete(recursive: true);
    await certificates.delete(recursive: true);
  });

  test('backups go there, ten stay, and one comes back', () async {
    final signIn = NextcloudSignIn(newClient: certificate.client);
    final pending = await signIn.start(cloud.address);
    cloud.hasAgreed = true;
    final account = await signIn.finish(pending);
    final place = NextcloudFolder(account, newClient: certificate.client);

    await fill(database);
    await finishWorkout(database);
    final before = await training(database);
    for (var i = 0; i < 12; i++) {
      clock = berlin('2026-12-${10 + i}T18:05:00');
      final run = await backups.backUp(place, placeName: 'cloud');
      expect(run.failure, isNull, reason: '$problems');
    }
    expect(problems, isEmpty);
    final found = await backups.list(place);
    expect(found, hasLength(10));
    expect(found.map((it) => it.state).toSet(), {BackupState.good});
    expect(cloud.files, hasLength(11));

    final name = (await place.list()).last.name;
    await backups.restore(await backups.prepare(place, name));
    database = await openerFor(folder).open();
    expect(await training(database), before);
  });

  test('a password that was taken back and a full server are told', () async {
    final place = NextcloudFolder(
      NextcloudAccount(
        server: Uri.parse(cloud.address),
        loginName: FakeNextcloud.loginName,
        userId: cloud.user,
        appPassword: FakeNextcloud.password,
      ),
      newClient: certificate.client,
    );
    cloud.fault = (request) async =>
        request.method == 'PUT' && await always(507)(request);
    final full = await backups.backUp(place, placeName: 'cloud');
    expect(full.failure, BackupFailure.placeFull.stored);
    cloud.isPasswordValid = false;
    final gone = await backups.backUp(place, placeName: 'cloud');
    expect(gone.failure, BackupFailure.placeGone.stored);
    await cloud.close();
    final offline = await backups.backUp(place, placeName: 'cloud');
    expect(offline.failure, BackupFailure.placeOffline.stored);
  });
}
