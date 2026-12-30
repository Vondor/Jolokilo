// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/new_id.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/kilos.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support.dart';

void main() {
  late Directory folder;
  late JolokiloDatabase database;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    database = await openerFor(folder).open();
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<void> addFolder(Writer writer, String name) =>
      writer.add(Folders.table, Folder(id: newId(), name: name, position: 0));

  test('82.5, 1.25 and 0.5 kg come back unchanged', () async {
    await fill(database);
    for (final kilos in ['82.5', '1.25', '0.5']) {
      await database.write(
        (writer) => writer.change(LoggedSets.table, 's1', [
          LoggedSets.done(Effort(weightGrams: gramsFromKilos(kilos), reps: 8)),
        ]),
      );
      await database.close();
      database = await openerFor(folder).open();
      final set = await database.read.one(LoggedSets.table, 's1');
      expect(kilosFromGrams(set!.done.weightGrams!), kilos);
    }
  });

  test('a write that fails half way stores nothing and says nothing', () async {
    var events = 0;
    database.changes.listen((_) => events++);
    await expectLater(
      database.write((writer) async {
        await addFolder(writer, 'one');
        await addFolder(writer, '  ');
      }),
      throwsA(isA<DatabaseException>()),
    );
    expect(await database.read.all(Folders.table), isEmpty);
    expect(events, 0);
    await database.write((writer) => addFolder(writer, 'one'));
    await pumpEventQueue();
    expect(events, 1);
  });

  test('changing leaves other fields alone and needs a row', () async {
    await fill(database);
    await database.write(
      (writer) => writer.change(Plans.table, 'p1', [
        Plans.name('Chest day'),
        Plans.archived(utc('2026-12-29T10:00:00')),
      ]),
    );
    final before = Plans.table.columnsOf(
      sampleRecords()[Plans.table]!.first! as Plan,
    );
    final after = await database.read.one(Plans.table, 'p1');
    expect(Plans.table.columnsOf(after!), {
      ...before,
      'name': 'Chest day',
      'archived_utc_ms': utc('2026-12-29T10:00:00').millisecondsSinceEpoch,
    });
    await expectLater(
      database.write(
        (writer) => writer.change(Plans.table, 'p9', [Plans.name('x')]),
      ),
      throwsStateError,
    );
  });

  test('what is in the bin is only read when asked for', () async {
    await fill(database);
    Future<List<String>> folders(Bin bin) async => [
      for (final folder in await database.read.all(
        Folders.table,
        bin: bin,
        orderBy: 'position',
      ))
        folder.name,
    ];
    expect(await folders(Bin.without), ['Push Pull Legs']);
    expect(await folders(Bin.only), ['Holiday']);
    expect(await folders(Bin.included), ['Push Pull Legs', 'Holiday']);
    expect((await database.read.one(Folders.table, 'f2'))!.name, 'Holiday');
    expect(
      await database.read.all(Workouts.table, where: [Workouts.planId(null)]),
      hasLength(1),
    );
  });

  test('settings keep their kind', () async {
    final values = {
      'language': 'de',
      'enough_from': 10,
      'rest_by_itself': true,
      'backup_place': {'kind': 'folder', 'name': 'Äpfel "neu"'},
    };
    await database.write((writer) async {
      for (final MapEntry(:key, :value) in values.entries) {
        await writer.setSetting(key, value);
      }
      await writer.setSetting('enough_from', 12);
    });
    expect(await database.read.setting('language'), 'de');
    expect(await database.read.setting('enough_from'), 12);
    expect(await database.read.setting('rest_by_itself'), true);
    expect(await database.read.setting('backup_place'), values['backup_place']);
    expect(await database.read.setting('look'), isNull);
    await database.write((writer) => writer.setSetting('language', null));
    expect(await database.read.setting('language'), isNull);
  });

  test('ids are long, random and never the same', () {
    final ids = {for (var i = 0; i < 10000; i++) newId()};
    expect(ids, hasLength(10000));
    expect(ids, everyElement(matches(RegExp(r'^[0-9a-f]{32}$'))));
  });

  group('screen and notification at the same time', () {
    late JolokiloDatabase beside;
    setUp(() async {
      await fill(database);
      beside = await openerFor(folder).openBeside();
    });
    tearDown(() => beside.close());

    // Both connections run on one thread here, as they do on Android: a wait
    // inside SQLite would block the one that is being waited for.
    test('nothing is lost', () async {
      Future<void> logSets(JolokiloDatabase own, String name) async {
        for (var i = 0; i < 60; i++) {
          await own.write((writer) async {
            final before = await writer.all(
              Folders.table,
              where: [Folders.name(name)],
            );
            expect(before, hasLength(i));
            await addFolder(writer, name);
            // Both raise the same number, reading it first.
            final entry = await writer.one(CardioEntries.table, 'c1');
            await writer.change(CardioEntries.table, 'c1', [
              CardioEntries.durationSeconds(entry!.durationSeconds + 1),
            ]);
          });
        }
      }

      final time = Stopwatch()..start();
      await Future.wait([
        logSets(database, 'screen'),
        logSets(beside, 'notification'),
        logSets(database, 'screen, too'),
      ]);
      for (final own in [database, beside]) {
        expect(await own.read.all(Folders.table), hasLength(1 + 180));
        final entry = await own.read.one(CardioEntries.table, 'c1');
        expect(entry!.durationSeconds, 2100 + 180);
      }
      expect(time.elapsed, lessThan(const Duration(seconds: 30)));
    });

    test('a slow write is waited for', () async {
      final slow = database.write((writer) async {
        await addFolder(writer, 'slow');
        await Future<void>.delayed(const Duration(seconds: 1));
        await addFolder(writer, 'slow');
      });
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final time = Stopwatch()..start();
      await beside.write((writer) async {
        expect(
          await writer.all(Folders.table, where: [Folders.name('slow')]),
          hasLength(2),
        );
      });
      expect(time.elapsedMilliseconds, inInclusiveRange(500, 3000));
      await slow;
    });

    test('changes made beside the app are noticed', () async {
      var events = 0;
      database.changes.listen((_) => events++);
      await database.noticeOutsideChanges();
      await pumpEventQueue();
      expect(events, 0);
      await beside.write((writer) => addFolder(writer, 'new'));
      await database.noticeOutsideChanges();
      await database.noticeOutsideChanges();
      await pumpEventQueue();
      expect(events, 1);
    });

    test('questions asked together see one state', () async {
      final counts = await database.readTogether((reader) async {
        Future<int> count() async => (await reader.all(Folders.table)).length;
        final first = await count();
        final other = beside.write((writer) => addFolder(writer, 'new'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return (first, await count(), other);
      });
      expect(counts.$2, counts.$1);
      await counts.$3;
      expect(await database.read.all(Folders.table), hasLength(counts.$1 + 1));
    });

    test('questions beside the app see one state, and who writes in the app '
        'waits without an error', () async {
      // With this SQLite lets others write while somebody reads.
      await database.read.sql('PRAGMA journal_mode = WAL');
      var isRead = false;
      late Future<void> writing;
      final (first, second) = await database.readTogetherBeside((reader) async {
        Future<int> count() async => (await reader.all(Folders.table)).length;
        final first = await count();
        await beside.write((writer) => addFolder(writer, 'by another'));
        writing = database.write((writer) async {
          expect(isRead, isTrue);
          await addFolder(writer, 'by the app');
        });
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final second = await count();
        isRead = true;
        return (first, second);
      });
      expect(second, first);
      await writing;
      expect(await database.read.all(Folders.table), hasLength(first + 2));
    });

    test('questions beside the app wait for a write, and an error in one '
        'holds up nobody', () async {
      final writing = database.write((writer) async {
        await addFolder(writer, 'new');
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      final found = await Future.wait([
        for (var i = 0; i < 3; i++)
          database.readTogetherBeside(
            (reader) async => (await reader.all(Folders.table)).length,
          ),
      ]);
      await writing;
      final now = (await database.read.all(Folders.table)).length;
      expect(found, [now, now, now]);
      await expectLater(
        database.readTogetherBeside<void>((_) => throw StateError('no')),
        throwsStateError,
      );
      await expectLater(
        database.readTogetherBeside(
          (reader) => reader.sql("DELETE FROM folder WHERE name = 'new'"),
        ),
        throwsA(isA<DatabaseException>()),
      );
      await database.write((writer) => addFolder(writer, 'after'));
      expect(await database.read.all(Folders.table), hasLength(now + 1));
    });
  });

  test('a screen that ended inside a write does not block the next', () async {
    // Android ends the screen, its connection stays open in the process.
    final old = createDatabaseFactoryFfi();
    final path = openerFor(folder).files.database.path;
    final connection = await old.openDatabase(path);
    final stuck = connection.transaction((transaction) async {
      await transaction.execute("UPDATE folder SET name = 'half'");
      await Future<void>.delayed(const Duration(days: 1));
    });
    stuck.ignore();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final next = await openerFor(folder).open();
    await next.write((writer) => addFolder(writer, 'after'));
    expect(await next.read.all(Folders.table), hasLength(1));
    await next.close();
  }, timeout: const Timeout(Duration(seconds: 60)));
}
