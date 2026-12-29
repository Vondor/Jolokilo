// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Kills the app while it erases what is in the bin.
@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/cardio/cardio_store.dart';
import 'package:jolokilo/data/columns.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../killable.dart';
import '../support.dart';
import 'support.dart';

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('jolokilo'));
  tearDown(() => folder.deleteSync(recursive: true));

  Future<Map<String, Columns>> read() async {
    final database = await openerFor(folder).open();
    final rows = await rowsOf(database);
    await database.close();
    return rows;
  }

  test('killed at any moment: everything is erased or nothing', () async {
    final database = await openerFor(folder).open();
    await addTraining(database);
    final plans = PlanStore(database);
    // Enough for a while of erasing.
    await database.write((writer) async {
      for (var i = 0; i < 300; i++) {
        await writer.add(
          Plans.table,
          Plan(
            id: 'p$i',
            folderId: null,
            name: 'Plan $i',
            position: i,
            created: utc('2026-10-02T12:00:00'),
            deletion: Deletion(utc('2026-10-03T12:00:00')),
          ),
        );
      }
    });
    await plans.binFolder('folder');
    await plans.binPlan('arms');
    await database.binOwnExercise('own', now: Moment.now().utc);
    await CardioStore(database)
        .remove((await database.read.all(CardioEntries.table)).single.id);
    await database.close();
    final before = await read();
    final file = File('${folder.path}/jolokilo.db');
    final saved = file.readAsBytesSync();

    // Once to the end, to know the result and how long it takes.
    final whole = await Child.start([
      folder.path,
    ], program: 'test/data/bin/child.dart');
    await whole.says('done');
    final microseconds = int.parse(
      whole.lines.firstWhere((it) => it.startsWith('erased')).split(' ').last,
    );
    await whole.kill();
    final after = await read();
    expect(after.length, before.length - 300 - 1 - 6 - 2 - 1);

    var inTheMiddle = 0;
    for (var attempt = 0; attempt < 6; attempt++) {
      for (final it in folder.listSync().whereType<File>()) {
        it.deleteSync();
      }
      file.writeAsBytesSync(saved);
      final child = await Child.start([
        folder.path,
      ], program: 'test/data/bin/child.dart');
      await child.says('erasing');
      await Future<void>.delayed(
        Duration(microseconds: microseconds * attempt ~/ 6),
      );
      await child.kill();
      if (!child.lines.contains('done')) inTheMiddle++;
      expect(await read(), anyOf(before, after), reason: '$attempt');
    }
    expect(inTheMiddle, greaterThan(0));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('one thing that can not be erased: nothing is', () async {
    final database = await openerFor(folder).open();
    await addTraining(database);
    final clock = Clock(today);
    final bin = BinStore(database, now: clock.call);
    await PlanStore(database, now: clock.call).binFolder('folder');
    final run = (await database.read.all(CardioEntries.table)).single.id;
    await CardioStore(database, now: clock.call).remove(run);
    await bin.look();
    await openDaily(bin, clock, 27);
    final before = await rowsOf(database);
    await database.write(
      (it) => it.run(
        'CREATE TRIGGER no BEFORE DELETE ON cardio_entry '
        "BEGIN SELECT RAISE(ABORT, 'no'); END",
      ),
    );
    await expectLater(bin.empty(await bin.read()), throwsA(anything));
    await expectLater(openDaily(bin, clock, 1), throwsA(anything));
    expect(await rowsOf(database), before);
    // The next start does it.
    await database.write((it) => it.run('DROP TRIGGER no'));
    await openDaily(bin, clock, 1);
    expect(await bin.keys(), isEmpty);
    await database.close();
  });
}
