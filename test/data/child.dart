// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Uses the database in a process of its own, so that `killed_test.dart` can
/// kill it: `dart run test/data/child.dart <what to do> <folder> [name]`.
library;

import 'dart:io';

import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/layout_v1.dart';
import 'package:jolokilo/data/layout_v2.dart';
import 'package:jolokilo/data/new_id.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';

import 'made_up_version_3.dart';
import 'support.dart';

Future<void> main(List<String> arguments) async {
  final folder = Directory(arguments[1]);
  // The process that runs this code; `dart run` may be another one.
  _say('pid $pid');
  switch (arguments[0]) {
    case 'stop inside a write':
      final database = await openerFor(folder).open();
      await database.write((writer) async {
        await writer.change(Folders.table, 'f1', [Folders.name('half')]);
        await _addMuch(writer);
        await _stop();
      });
    case 'write again and again':
      final database = await openerFor(folder).open();
      for (var round = 0; ; round++) {
        await database.write((writer) async {
          for (var i = 0; i < 5; i++) {
            await writer.add(
              Folders.table,
              Folder(id: newId(), name: 'round $round', position: i),
            );
          }
        });
        _say('stored $round');
      }
    case 'count up':
      final database = await openerFor(folder).openBeside();
      for (var i = 0; i < 200; i++) {
        await database.write((writer) async {
          final entry = await writer.one(CardioEntries.table, 'c1');
          await writer.change(CardioEntries.table, 'c1', [
            CardioEntries.durationSeconds(entry!.durationSeconds + 1),
          ]);
          await writer.add(
            Folders.table,
            Folder(id: newId(), name: arguments[2], position: i),
          );
        });
      }
      await database.close();
      _say('done');
    case 'stop inside an update':
      await openerFor(
        folder,
        layout: Layout([
          createVersion1,
          updateToVersion2,
          (transaction) async {
            await makeUpVersion3(transaction);
            await transaction.execute(
              'UPDATE logged_set SET note = hex(zeroblob(2000))',
            );
            await transaction.execute('CREATE TABLE much (text TEXT)');
            await transaction.execute(_much('INSERT INTO much'));
            await _stop();
          },
        ]),
      ).open();
    case 'update':
      _say('ready');
      await (await openerFor(folder, layout: version3).open()).close();
      _say('done');
  }
  exit(0);
}

// ignore: avoid_print
void _say(String text) => print(text);

/// 12 MB, far more than SQLite keeps in memory: it has to write into the file
/// before the transaction is finished.
String _much(String start) =>
    '$start WITH RECURSIVE n (i) AS '
    '(SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 3000) '
    "SELECT hex(zeroblob(2000)) || i FROM n";

Future<void> _addMuch(Writer writer) => writer.run(
  _much("INSERT INTO setting (key, value_json)").replaceFirst(
    'SELECT hex(zeroblob(2000)) || i FROM',
    'SELECT i, hex(zeroblob(2000)) FROM',
  ),
);

Future<void> _stop() async {
  _say('in the middle');
  await Future<void>.delayed(const Duration(days: 1));
}
