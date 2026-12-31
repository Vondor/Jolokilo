// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The database and the backups of the first version, in the app of today, and
/// the other way round.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backup_file.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_problem.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/layout_v1.dart';
import 'package:jolokilo/data/layout_v2.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'backup/support.dart';
import 'made_up_version_3.dart';
import 'support.dart';

void main() {
  late Directory folder;
  late File file;
  late String before;

  Future<String> ofVersion1(JolokiloDatabase database) =>
      contents(database, tables: tablesOfVersion1);

  Directory newFolder() {
    final made = Directory.systemTemp.createTempSync('jolokilo');
    addTearDown(() => made.deleteSync(recursive: true));
    return made;
  }

  /// A filled database of version 1, closed.
  setUp(() async {
    folder = newFolder();
    file = openerFor(folder).files.database;
    final database = await openerFor(folder, layout: version1).open();
    await fill(database, tables: tablesOfVersion1);
    before = await ofVersion1(database);
    await database.close();
  });

  for (final (name, layout) in [
    ('the next version', jolokiloLayout),
    ('over two versions', version3),
  ]) {
    test('an update to $name keeps every row', () async {
      final bytes = file.readAsBytesSync();
      final database = await openerFor(folder, layout: layout).open();
      expect(await ofVersion1(database), before);
      for (final table in tablesOfVersion2) {
        expect(await database.read.all(table), isEmpty);
      }
      // And the new tables can be used.
      await database.write((writer) async {
        await writer.add(
          SetGoalRows.ofPlans,
          const SetGoal('pe1', 1, Effort(weightGrams: 60000, reps: 12)),
        );
        await writer.add(
          SetGoalRows.ofWorkouts,
          const SetGoal('we1', 1, Effort(weightGrams: 60000, reps: 12)),
        );
      });
      await database.close();
      final copy = openerFor(folder).files.finishedCopies().single;
      expect(copy.path, endsWith('000001-version-1.db'));
      expect(copy.readAsBytesSync(), bytes);
    });
  }

  test('the rows that were there are not written again', () async {
    Future<List<Object?>> rows() async {
      final database = await databaseFactoryFfi.openDatabase(file.path);
      final found = [
        for (final table in tablesOfVersion1)
          await database.rawQuery(
            'SELECT rowid AS _row, * FROM ${table.name} ORDER BY rowid',
          ),
        await database.query('setting', orderBy: 'rowid'),
      ];
      await database.close();
      return found;
    }

    final then = await rows();
    await (await openerFor(folder).open()).close();
    expect(await rows(), then);
  });

  for (final (name, failure) in <(String, Future<void> Function(Transaction))>[
    ('after the first new table', (it) => it.execute('no SQL')),
    ('after everything', (_) async => throw StateError('mistake')),
  ]) {
    test('broken off $name: the copy is put back', () async {
      final bytes = file.readAsBytesSync();
      final broken = Layout([
        createVersion1,
        (transaction) async {
          if (name.contains('first')) {
            await transaction.execute('CREATE TABLE plan_set_goal (id TEXT)');
          } else {
            await updateToVersion2(transaction);
          }
          await failure(transaction);
        },
      ]);
      await expectLater(
        openerFor(folder, layout: broken).open(),
        throwsA(
          isA<DatabaseProblem>().having(
            (it) => it.kind,
            'kind',
            DatabaseProblemKind.updateFailed,
          ),
        ),
      );
      expect(file.readAsBytesSync(), bytes);
      final old = await openerFor(folder, layout: version1).open();
      expect(await ofVersion1(old), before);
      await old.close();
      // The repaired one works.
      final database = await openerFor(folder).open();
      expect(await ofVersion1(database), before);
      await database.close();
    });
  }

  test('an app of version 1 refuses the database of today', () async {
    await (await openerFor(folder).open()).close();
    final bytes = file.readAsBytesSync();
    await expectLater(
      openerFor(folder, layout: version1).open(),
      throwsA(
        isA<DatabaseProblem>().having(
          (it) => it.kind,
          'kind',
          DatabaseProblemKind.newer,
        ),
      ),
    );
    expect(file.readAsBytesSync(), bytes);
  });

  group('backups', () {
    late MemoryPlace place;
    setUp(() => place = MemoryPlace());

    Future<String> backUp(Directory of) async {
      final there = {...place.files.keys};
      final database = await openerFor(of).open();
      final run = await backupsOf(
        of,
        database,
      ).backUp(place, placeName: 'folder');
      await database.close();
      expect(run.failure, isNull, reason: '$problems');
      return place.files.keys.firstWhere((it) => !there.contains(it));
    }

    test('one of version 1 is restored by the app of today', () async {
      final setup = await openerFor(folder, layout: version1).open();
      await finishWorkout(setup);
      before = (await ofVersion1(setup)).split('backup_run').first;
      await setup.close();
      // The code of today can't count in a database without the new tables, so
      // the file is put together here.
      const name = 'jolokilo-2026-12-30-08.00-0a0a0a0a-1.jolokilo';
      final written = File('${folder.path}/$name');
      await writeBackupFile(
        written,
        BackupHeader(
          layout: 1,
          made: berlin('2026-12-30T08:00:00'),
          series: '0a' * 16,
          number: 1,
          plans: 1,
          workouts: 1,
          databaseBytes: file.lengthSync(),
        ),
        file,
      );
      place.files[name] = written.readAsBytesSync();

      final phone = newFolder();
      final database = await openerFor(phone).open();
      await fill(database);
      await finishWorkout(database);
      final backups = backupsOf(phone, database);
      await backups.restore(await backups.prepare(place, name));
      final restored = await openerFor(phone).open();
      expect((await ofVersion1(restored)).split('backup_run').first, before);
      for (final table in tablesOfVersion2) {
        expect(await restored.read.all(table), isEmpty);
      }
      await restored.close();
    });

    test('one of today comes back with the goals of the sets', () async {
      final full = newFolder();
      final database = await openerFor(full).open();
      await fill(database);
      await finishWorkout(database);
      final all = await training(database);
      await database.close();
      final name = await backUp(full);

      final phone = newFolder();
      final other = await openerFor(phone).open();
      final backups = backupsOf(phone, other);
      await backups.restore(await backups.prepare(place, name));
      final restored = await openerFor(phone).open();
      expect(await training(restored), all);
      expect(await restored.read.all(SetGoalRows.ofPlans), hasLength(7));
      await restored.close();
    });

    test('one of today is refused by an app of version 1', () async {
      final name = await backUp(newFolder());
      final database = await openerFor(folder, layout: version1).open();
      await finishWorkout(database);
      before = await ofVersion1(database);
      final backups = backupsOf(folder, database, layout: version1);
      expect(
        {for (final it in await backups.list(place)) it.name: it.state},
        {name: BackupState.newer},
      );
      await expectLater(
        backups.prepare(place, name),
        throwsA(
          isA<RestoreProblem>().having(
            (it) => it.kind,
            'kind',
            RestoreProblemKind.newer,
          ),
        ),
      );
      expect(await ofVersion1(database), before);
      await database.close();
    });
  });
}
