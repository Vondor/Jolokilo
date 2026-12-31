// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// A backup file is input nobody can trust: whatever is in it, the app says no
/// and has what it had.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backup_file.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support.dart';
import 'support.dart';

void main() {
  late Directory root;
  late Directory folder;
  late JolokiloDatabase database;
  late MemoryPlace place;
  late Backups backups;
  late String before;
  late Uint8List good;

  /// The database of a good backup, and a file to play with.
  late Uint8List inside;
  late File file;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('jolokilo');
    folder = Directory('${root.path}/app')..createSync();
    file = File('${root.path}/played.db');
    database = await openerFor(folder, factory: AndroidLikeFactory()).open();
    await fill(database);
    await finishWorkout(database);
    place = MemoryPlace();
    backups = backupsOf(folder, database, factory: AndroidLikeFactory());
    final run = await backups.backUp(place, placeName: 'folder');
    expect(run.failure, isNull, reason: '$problems');
    good = place.files.values.single;
    final backup = File('${root.path}/backup')..writeAsBytesSync(good);
    await checkBackupFile(backup, newestLayout: 1, databaseInto: file);
    inside = file.readAsBytesSync();
    before = await contents(database);
  });
  tearDown(() async {
    await database.close();
    root.deleteSync(recursive: true);
  });

  /// [bytes] in a file with the right form and a checksum that fits.
  Future<Uint8List> wrapped(
    Uint8List bytes, {
    int layout = 1,
    String protection = 'none',
  }) async {
    final from = File('${root.path}/from')..writeAsBytesSync(bytes);
    final to = File('${root.path}/to');
    await writeBackupFile(
      to,
      BackupHeader(
        layout: layout,
        made: berlin('2026-12-29T18:00:00'),
        series: 'a' * 32,
        number: 1,
        plans: 1,
        workouts: 1,
        databaseBytes: bytes.length,
        protection: protection,
      ),
      from,
    );
    return to.readAsBytesSync();
  }

  Future<Uint8List> changed(List<String> statements) async {
    file.writeAsBytesSync(inside);
    final it = await databaseFactoryFfi.openDatabase(file.path);
    for (final statement in statements) {
      await it.execute(statement);
    }
    await it.close();
    return wrapped(file.readAsBytesSync());
  }

  Future<void> expectRefused(
    Uint8List bytes, [
    RestoreProblemKind kind = RestoreProblemKind.damaged,
    String? reason,
  ]) async {
    place.files['bad.jolokilo'] = bytes;
    await expectLater(
      backups.prepare(place, 'bad.jolokilo'),
      throwsA(isA<RestoreProblem>().having((it) => it.kind, 'kind', kind)),
      reason: reason,
    );
    expect(await contents(database), before, reason: reason);
    expect(Directory('${folder.path}/backup').listSync(), isEmpty);
  }

  Future<BackupState?> stateOf(Uint8List bytes) async {
    place.files['bad.jolokilo'] = bytes;
    return (await backups.list(place))
        .singleWhere((it) => it.name == 'bad.jolokilo')
        .state;
  }

  test('the checksum is the usual one', () {
    // What gzip writes at its end is the same sum, made by somebody else.
    final all = good.sublist(0, good.length - 9);
    final zipped = Uint8List.fromList(gzip.encode(all));
    final sum = ByteData.sublistView(
      zipped,
      zipped.length - 8,
    ).getUint32(0, Endian.little);
    expect(
      latin1.decode(good.sublist(good.length - 9)),
      '${sum.toRadixString(16).padLeft(8, '0')}\n',
    );
  });

  test('damage that no row shows', () async {
    // The rows are read without the indexes, so only the look at all pages
    // finds a broken one.
    file.writeAsBytesSync(inside);
    final it = await databaseFactoryFfi.openDatabase(file.path);
    final index = await it.rawQuery(
      "SELECT rootpage FROM sqlite_master WHERE type = 'index' "
      "AND tbl_name = 'logged_set' LIMIT 1",
    );
    await it.close();
    final page = index.single['rootpage']! as int;
    await expectRefused(
      await wrapped(
        Uint8List.fromList(inside)
          ..fillRange((page - 1) * 4096, (page - 1) * 4096 + 64, 0xAB),
      ),
    );
  });

  test('the good one is good', () async {
    place.files['copy.jolokilo'] = await wrapped(inside);
    await backups.discard(await backups.prepare(place, 'copy.jolokilo'));
  });

  test('cut off anywhere, or with something behind it', () async {
    final random = Random(1);
    for (final length in [
      0,
      1,
      17,
      18,
      100,
      good.length - 10,
      good.length - 1,
      for (var i = 0; i < 40; i++) random.nextInt(good.length),
    ]) {
      expect(await stateOf(good.sublist(0, length)), BackupState.damaged);
    }
    expect(
      await stateOf(Uint8List.fromList([...good, 10])),
      BackupState.damaged,
    );
    await expectRefused(good.sublist(0, good.length - 1));
    await expectRefused(Uint8List(0));
  });

  test('one bit changed anywhere', () async {
    final random = Random(2);
    for (final at in [
      for (var i = 0; i < 400; i++) i,
      for (var i = 1; i < 12; i++) good.length - i,
      for (var i = 0; i < 100; i++) random.nextInt(good.length),
    ]) {
      final bytes = Uint8List.fromList(good)..[at] ^= 1 << random.nextInt(8);
      expect(await stateOf(bytes), isNot(BackupState.good), reason: '$at');
    }
    await expectRefused(Uint8List.fromList(good)..[good.length ~/ 2] ^= 1);
  });

  test('a header that lies or is nonsense', () async {
    final text = latin1.decode(good);
    final line = text.split('\n')[1];
    final json = jsonDecode(line) as Map<String, dynamic>;
    final strange = <Object?>[
      null, '', 'x', -1, 0, 1.5, 1 << 62, '1', true, <Object>[], //
      <String, Object>{},
    ];
    for (final key in json.keys) {
      for (final value in strange) {
        if (key == 'protection' && value is String) continue;
        // Right for these.
        if (['number', 'layout'].contains(key) && value == 1) continue;
        if ([
              'plans',
              'workouts',
              'made_utc_ms',
              'made_offset_min',
            ].contains(key) &&
            (value == 0 || value == -1)) {
          continue;
        }
        final bytes = latin1.encode(
          text.replaceFirst(line, jsonEncode({...json, key: value})),
        );
        expect(
          await stateOf(bytes),
          BackupState.damaged,
          reason: '$key: $value',
        );
      }
    }
    for (final other in ['', '[]', 'null', '[' * 4000, '"x"', '\xff\xfe']) {
      final bytes = latin1.encode(text.replaceFirst(line, other));
      expect(await stateOf(bytes), BackupState.damaged, reason: other);
    }
  });

  test('newer forms and passwords this app does not know', () async {
    final text = latin1.decode(good);
    final next = latin1.encode(text.replaceFirst('BACKUP 1', 'BACKUP 2'));
    expect(await stateOf(next), BackupState.newer);
    await expectRefused(next, RestoreProblemKind.newer);
    final locked = await wrapped(inside, protection: 'password-1');
    expect(await stateOf(locked), BackupState.newer);
    await expectRefused(locked, RestoreProblemKind.newer);
    final later = await wrapped(inside, layout: jolokiloLayout.version + 1);
    expect(await stateOf(later), BackupState.newer);
    await expectRefused(later, RestoreProblemKind.newer);
    // The header says the version of now, the database the next one.
    await expectRefused(
      await changed(['PRAGMA user_version = ${jolokiloLayout.version + 1}']),
      RestoreProblemKind.newer,
    );
  });

  test('a huge file is not even fetched', () async {
    final huge = _HugePlace();
    expect((await backups.list(huge)).single.state, BackupState.damaged);
    await expectLater(
      backups.prepare(huge, 'huge.jolokilo'),
      throwsA(isA<RestoreProblem>()),
    );
  });

  test('something else in the right wrapping', () async {
    final random = Random(3);
    final noise = Uint8List.fromList([
      for (var i = 0; i < 50000; i++) random.nextInt(256),
    ]);
    await expectRefused(await wrapped(noise));
    await expectRefused(await wrapped(Uint8List(1)));
    await expectRefused(await wrapped(inside.sublist(0, 4096)));
    // An empty database, and one of another app.
    await expectRefused(await changed(['PRAGMA user_version = 0']));
    await expectRefused(await changed(['PRAGMA user_version = -3']));
    await expectRefused(await changed(['PRAGMA application_id = 7']));
  });

  test('damage below the wrapping never gets in unnoticed', () async {
    // Whoever changes a file on purpose can make the checksum fit.
    final random = Random(4);
    var refused = 0;
    for (var i = 0; i < 60; i++) {
      final bytes = Uint8List.fromList(inside);
      for (var j = random.nextInt(20); j >= 0; j--) {
        bytes[random.nextInt(bytes.length)] = random.nextInt(256);
      }
      place.files['bad.jolokilo'] = await wrapped(bytes);
      try {
        await backups.discard(await backups.prepare(place, 'bad.jolokilo'));
      } on RestoreProblem {
        refused++;
      }
      expect(await contents(database), before);
    }
    expect(refused, greaterThan(10));
  }, timeout: const Timeout(Duration(minutes: 2)));

  const bad = {
    'a trigger': [
      'CREATE TRIGGER evil AFTER INSERT ON workout BEGIN DELETE FROM plan; END',
    ],
    'a view': ['CREATE VIEW evil AS SELECT 1'],
    'a view in the place of a table': [
      'DROP TABLE backup_run',
      'CREATE VIEW backup_run AS WITH RECURSIVE n (i) AS '
          '(SELECT 1 UNION ALL SELECT i + 1 FROM n) SELECT i AS id FROM n',
    ],
    'a virtual table': ['CREATE VIRTUAL TABLE evil USING fts5(text)'],
    'one table more': ['CREATE TABLE evil (id TEXT)'],
    'one table less': ['DROP TABLE backup_run'],
    'one column more': ['ALTER TABLE plan ADD COLUMN evil TEXT'],
    'one column less': [
      'DROP TABLE setting',
      'CREATE TABLE setting (key TEXT NOT NULL PRIMARY KEY)',
    ],
    'the same column, computed': [
      'DROP TABLE setting',
      "CREATE TABLE setting (key TEXT, value_json TEXT AS (upper(key)))",
    ],
    'numbers with a point': [
      'PRAGMA ignore_check_constraints = ON',
      'UPDATE logged_set SET weight_g = 82.5',
    ],
    'a set of nothing': [
      'PRAGMA foreign_keys = OFF',
      "UPDATE logged_set SET workout_exercise_id = 'nowhere' WHERE id = 's1'",
    ],
    'no name': [
      'PRAGMA ignore_check_constraints = ON',
      "UPDATE plan SET name = ''",
    ],
    'the same id twice in a looser table': [
      'DROP TABLE setting',
      'CREATE TABLE setting (key TEXT, value_json TEXT)',
      "INSERT INTO setting VALUES ('a', '1'), ('a', '2')",
    ],
    'a setting that is no JSON': ["UPDATE setting SET value_json = '{'"],
    'a choice nobody knows': ["UPDATE logged_set SET logged_from = 'moon'"],
    'a time outside of all time': [
      'UPDATE plan SET created_utc_ms = 9000000000000000000',
    ],
    'a picture for a name': ["UPDATE plan SET name = x'FFFE00'"],
  };
  for (final MapEntry(:key, :value) in bad.entries) {
    test('refused: $key', () async {
      // Whether the file still opens is SQLite's business.
      await expectRefused(await changed(value));
    });
  }

  test('rules in looser tables are neither run nor taken over', () async {
    final bytes = await changed([
      'ALTER TABLE setting RENAME TO old',
      'CREATE TABLE setting (key TEXT PRIMARY KEY DEFAULT (randomblob(9)), '
          'value_json TEXT CHECK (length(randomblob(1000000000)) > 5))',
      'PRAGMA ignore_check_constraints = ON',
      'INSERT INTO setting SELECT * FROM old',
      'DROP TABLE old',
      'CREATE INDEX evil ON plan (name)',
    ]);
    place.files['bad.jolokilo'] = bytes;
    await backups.restore(await backups.prepare(place, 'bad.jolokilo'));
    database = await openerFor(folder).open();
    final layout = await database.read.sql(
      'SELECT group_concat(sql) AS s FROM sqlite_master',
    );
    expect(layout.single.columns['s'], isNot(contains('random')));
    expect(layout.single.columns['s'], isNot(contains('evil')));
    expect(await database.read.setting('language'), 'pl');
  });
}

final class _HugePlace implements BackupPlace {
  @override
  Future<List<PlacedFile>> list() async => [
    (name: 'huge.jolokilo', bytes: 1 << 40),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => fail('Not even tried');
}
