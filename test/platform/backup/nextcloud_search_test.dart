// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:jolokilo/platform/backup/nextcloud_search.dart';
import 'package:jolokilo/platform/backup/nextcloud_sign_in.dart';

import 'fake_nextcloud.dart';

void main() {
  late Directory folder;
  late ThrowawayCertificate certificate;
  late FakeNextcloud cloud;

  setUpAll(() async {
    folder = await Directory.systemTemp.createTemp('nextcloud-search');
    certificate = await ThrowawayCertificate.make(folder);
  });
  tearDownAll(() => folder.delete(recursive: true));
  setUp(() async {
    cloud = await FakeNextcloud.start(certificate, root: '/nextcloud');
  });
  tearDown(() => cloud.close());

  Future<List<FoundFolder>> find() => findNextcloudFolders(
    NextcloudAccount(
      server: Uri.parse(cloud.address),
      loginName: FakeNextcloud.loginName,
      userId: cloud.user,
      appPassword: FakeNextcloud.password,
    ),
    newClient: certificate.client,
  );

  String nameOf(int number) =>
      'jolokilo-2026-12-29-18.05-1a2b3c4d-$number.jolokilo';

  void put(String folder, int number, DateTime when) {
    cloud
      ..makeFolder(folder)
      ..files['$folder/${nameOf(number)}'] = CloudFile([number], when);
  }

  Matcher fails(PlaceProblem problem) => throwsA(
    isA<PlaceException>()
        .having((it) => it.problem, 'problem', problem)
        .having((it) => '$it', 'text', isNot(contains('sam'))),
  );

  test('finds every folder with backups, the newest first', () async {
    put('Jolokilo', 1, DateTime.utc(2026, 10));
    put('Größe 50% #1/😀 a+b/Jolokilo', 2, DateTime.utc(2026, 12));
    put('Größe 50% #1/😀 a+b/Jolokilo', 3, DateTime.utc(2026, 11));
    // Whatever it is called.
    put('Old phone', 4, DateTime.utc(2026, 9));
    final found = await find();
    expect(found.map((it) => it.path), [
      'Größe 50% #1/😀 a+b/Jolokilo',
      'Jolokilo',
      'Old phone',
    ]);
    expect(found.first.names, unorderedEquals([nameOf(2), nameOf(3)]));
    expect(found.first.changed, DateTime.utc(2026, 12));
    // One question, and no file was fetched.
    expect(cloud.log, ['SEARCH /nextcloud/remote.php/dav/']);
    expect(cloud.bytesFetched, 0);
  });

  test('only backups of the app count', () async {
    final now = DateTime.now();
    cloud
      ..makeFolder('Jolokilo')
      ..files['my.jolokilo.txt'] = CloudFile([1], now)
      ..files['Jolokilo/holiday.jpg'] = CloudFile([1], now);
    expect(await find(), isEmpty);
    // Right at the top.
    cloud.files[nameOf(1)] = CloudFile([1], now);
    expect((await find()).map((it) => it.path), isNot(contains('Jolokilo')));
  });

  test(
    'a server without a search is told apart from one with nothing',
    () async {
      cloud.canSearch = false;
      await expectLater(find(), fails(PlaceProblem.failed));
      cloud.isPasswordValid = false;
      await expectLater(find(), fails(PlaceProblem.gone));
      cloud.fault = (request) async {
        await cutOff(request);
        return true;
      };
      await expectLater(find(), fails(PlaceProblem.offline));
    },
  );

  test(
    'an answer that leads out of the user\'s files does not count',
    () async {
      put('Jolokilo', 1, DateTime.utc(2026));
      final right = cloud.multistatus(['Jolokilo/${nameOf(1)}']);
      for (final wrong in [
        right.replaceAll('/files/', '/other/'),
        right.replaceAll('Jolokilo/', '../'),
        '<html>Please sign in</html>',
      ]) {
        cloud.fault = always(207, body: wrong);
        try {
          expect(await find(), isEmpty);
        } on PlaceException catch (error) {
          expect(error.problem, PlaceProblem.failed);
        }
      }
    },
  );
}
