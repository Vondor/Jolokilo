// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What a list can say about files that are far away, without fetching them.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';

import '../support.dart';
import 'support.dart';

final class _Far implements DistantPlace {
  final near = MemoryPlace();

  @override
  Duration longest(int bytes) => const Duration(minutes: 1);
  @override
  String get mark => '';
  @override
  Future<List<PlacedFile>> list() => near.list();
  @override
  Future<void> write(String name, File from) => near.write(name, from);
  @override
  Future<void> read(String name, File to) => near.read(name, to);
  @override
  Future<void> delete(String name) => near.delete(name);
}

void main() {
  late Directory folder;
  late _Far far;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    far = _Far();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  void put(String name, int bytes) => far.near.files[name] = Uint8List(bytes);

  test('the name of a real backup says its time and its database', () async {
    final time = Moment(DateTime.utc(2026, 12, 29, 17, 5), offsetMinutes: 60);
    final database = await openerFor(folder).open();
    addTearDown(database.close);
    final backups = backupsOf(folder, database, now: () => time);
    await backups.backUp(far, placeName: 'nextcloud');
    far.near.log.clear();

    final found = (await backups.glance(far)).single;
    expect(
      found.made,
      Moment(DateTime.utc(2026, 12, 29, 18, 5), offsetMinutes: 0),
    );
    expect((await backups.ownSeries())!.startsWith(found.series!), isTrue);
    expect((found.isUnread, found.state), (true, null));
    expect(found.bytes, far.near.files[found.name]!.length);
    expect(far.near.log, ['list']);
  });

  test('the newest first; without a time in its name at the end, and nothing '
      'that is not ours', () async {
    put('jolokilo-2026-12-27-11.20-01234567-8.jolokilo', 8);
    put('jolokilo-2026-12-29-18.42-01234567-9.jolokilo', 9);
    put('jolokilo-2026-12-29-18.42-01234567-10.jolokilo', 10);
    // There is no such day, and no such time.
    put('jolokilo-2026-02-30-18.42-01234567-11.jolokilo', 11);
    put('jolokilo-2026-12-29-24.00-01234567-12.jolokilo', 12);
    put('jolokilo-old.jolokilo', 1);
    put('holiday.jpg', 5);
    final found = await backupsOf(folder, null).glance(far);
    expect([for (final it in found) it.bytes], [10, 9, 8, 12, 11, 1]);
    expect(
      [for (final it in found) it.made == null],
      [for (var i = 0; i < 3; i++) false, for (var i = 0; i < 3; i++) true],
    );
    expect(far.near.log, ['list']);
  });

  test('a place that refuses says why', () async {
    far.near.before = (_, _) => throw const PlaceException(PlaceProblem.gone);
    await expectLater(
      backupsOf(folder, null).glance(far),
      throwsA(
        isA<PlaceException>().having(
          (it) => it.problem,
          'problem',
          PlaceProblem.gone,
        ),
      ),
    );
  });
}
