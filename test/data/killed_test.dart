// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Kills real processes in the middle of their work, as Android does.
@TestOn('linux')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/tables.dart';

import 'made_up_version_2.dart';
import 'support.dart';

final class Child {
  Child._(this._process) {
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(lines.add);
    _process.stderr.transform(utf8.decoder).listen(_errors.write);
  }

  static Future<Child> start(List<String> arguments) async => Child._(
    await Process.start(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/dart-sdk/bin/dart',
      ['run', 'test/data/child.dart', ...arguments],
    ),
  );

  final Process _process;
  final _errors = StringBuffer();
  final lines = <String>[];

  Future<void> says(String line) async {
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (!lines.contains(line)) {
      if (DateTime.now().isAfter(end)) fail('No "$line": $lines $_errors');
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  /// At once, without a chance to clean up.
  Future<void> kill() async {
    final pid = int.parse(
      lines.firstWhere((line) => line.startsWith('pid ')).substring(4),
    );
    final wasRunning = Process.killPid(pid, ProcessSignal.sigkill);
    await _process.exitCode;
    if (!wasRunning) expect(lines, contains('done'), reason: '$_errors');
  }
}

void main() {
  late Directory folder;
  late File file;
  late String before;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    file = openerFor(folder).files.database;
    final database = await openerFor(folder).open();
    await fill(database);
    before = await contents(database);
    await database.close();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<Child> start(String what, [String name = '']) =>
      Child.start([what, folder.path, name]);

  /// The process really was in the middle: part of its work is in the file,
  /// and SQLite's notes to undo it lie beside it.
  void expectHalfWritten(int sizeBefore) {
    expect(file.lengthSync(), greaterThan(sizeBefore + 1000000));
    expect(File('${file.path}-journal').lengthSync(), greaterThan(512));
  }

  test('killed inside a write: nothing of it is there', () async {
    final size = file.lengthSync();
    final child = await start('stop inside a write');
    await child.says('in the middle');
    await child.kill();
    expectHalfWritten(size);

    final database = await openerFor(folder).open();
    expect(await contents(database), before);
    await database.write((it) => it.setSetting('after', 1));
    await database.close();
    expect([for (final it in folder.listSync()) it.path], [file.path]);
  });

  test('killed at any moment: every write is whole', () async {
    final random = Random(3);
    var rounds = 0;
    for (var attempt = 0; attempt < 5; attempt++) {
      final child = await start('write again and again');
      await child.says('stored 0');
      await Future<void>.delayed(
        Duration(microseconds: random.nextInt(200000)),
      );
      await child.kill();

      final database = await openerFor(folder).open();
      final rows = await database.read.sql(
        "SELECT name, count(*) AS n FROM folder WHERE name LIKE 'round %' "
        'GROUP BY name',
      );
      for (final row in rows) {
        expect(row.columns['n'], 5, reason: '${row.columns}');
      }
      // What the process said it stored is stored.
      final said = child.lines.where((it) => it.startsWith('stored')).length;
      expect(rows.length, greaterThanOrEqualTo(said));
      rounds += rows.length;
      await database.write(
        (it) => it.run("DELETE FROM folder WHERE name LIKE 'round %'"),
      );
      expect(await contents(database), before);
      await database.close();
    }
    printOnFailure('$rounds writes');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('killed inside an update: the next start does it', () async {
    final size = file.lengthSync();
    for (var attempt = 0; attempt < 2; attempt++) {
      final child = await start('stop inside an update');
      await child.says('in the middle');
      await child.kill();
      expectHalfWritten(size);
    }

    // The old app would still find everything.
    final old = await openerFor(folder).open();
    expect(await contents(old), before);
    await old.close();

    final database = await openerFor(folder, layout: version2).open();
    expect(await contents(database), before);
    await database.close();
    // Killed updates use up one copy, not one each.
    expect(openerFor(folder).files.finishedCopies(), hasLength(1));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('killed at any moment of an update: old or new, all there', () async {
    // Big enough for the copy and the update to take a moment.
    final database = await openerFor(folder).open();
    await database.write((it) => it.setSetting('much', 'x' * 20000000));
    before = await contents(database);
    await database.close();
    final original = '${folder.path}/original';
    file.copySync(original);

    final random = Random(4);
    for (var attempt = 0; attempt < 8; attempt++) {
      File(original).copySync(file.path);
      final child = await start('update');
      await child.says('ready');
      await Future<void>.delayed(
        Duration(milliseconds: attempt * 40 + random.nextInt(40)),
      );
      await child.kill();

      final after = await openerFor(folder, layout: version2).open();
      expect(await contents(after), before);
      await after.close();
      openerFor(folder).files.copies.deleteSync(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('killed while a copy is put back: the next start goes on', () async {
    final files = openerFor(folder).files;
    final good = file.readAsBytesSync();
    // First moment: the copy has its new name, the broken file is still there
    // with SQLite's notes beside it. Second: the notes are gone.
    for (final withNotes in [true, false]) {
      File('${file.path}.putting-back').writeAsBytesSync(good);
      file.writeAsStringSync('broken');
      if (withNotes) {
        File('${file.path}-journal').writeAsStringSync('old notes');
      }
      expect(files.isPuttingBack, isTrue);
      final database = await openerFor(folder).open();
      expect(await contents(database), before);
      await database.close();
      expect([for (final it in folder.listSync()) it.path], [file.path]);
    }
  });

  test('two processes count up together and lose nothing', () async {
    final children = [
      await start('count up', 'screen'),
      await start('count up', 'notification'),
    ];
    for (final child in children) {
      await child.says('done');
    }
    final database = await openerFor(folder).open();
    final entry = await database.read.one(CardioEntries.table, 'c1');
    expect(entry!.durationSeconds, 2100 + 400);
    for (final name in ['screen', 'notification']) {
      expect(
        await database.read.all(Folders.table, where: [Folders.name(name)]),
        hasLength(200),
      );
    }
    await database.close();
  }, timeout: const Timeout(Duration(minutes: 2)));
}
