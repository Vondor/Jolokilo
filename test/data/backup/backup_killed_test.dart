// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Ends the app at every single step of a backup and of a restore, and a few
/// times as a real process.
@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';

import '../killable.dart';
import '../support.dart';
import 'dying.dart';
import 'support.dart';

void main() {
  late Directory root;
  late Directory folder;

  setUp(() {
    root = Directory.systemTemp.createTempSync('jolokilo');
    folder = Directory('${root.path}/app')..createSync();
  });
  tearDown(() => root.deleteSync(recursive: true));

  void copyTree(Directory from, Directory to) {
    if (to.existsSync()) to.deleteSync(recursive: true);
    to.createSync();
    for (final it in from.listSync(recursive: true)) {
      final path = to.path + it.path.substring(from.path.length);
      if (it is Directory) Directory(path).createSync(recursive: true);
      if (it is File) {
        File(path).parent.createSync(recursive: true);
        it.copySync(path);
      }
    }
  }

  Future<R> use<R>(Future<R> Function(JolokiloDatabase database) act) async {
    final database = await openerFor(folder).open();
    try {
      return await act(database);
    } finally {
      await database.close();
    }
  }

  test('a backup that ends at any step loses nothing', () async {
    final place = MemoryPlace();
    await use((database) async {
      await fill(database);
      await finishWorkout(database);
      for (var i = 0; i < Backups.kept; i++) {
        final run = await backupsOf(
          folder,
          database,
        ).backUp(place, placeName: 'folder');
        expect(run.failure, isNull, reason: '$problems');
      }
    });
    final before = await use(training);
    final atPlace = Map.of(place.files);
    final start = Directory('${root.path}/start');
    copyTree(folder, start);

    final ends = <String>{};
    for (var step = 1; ; step++) {
      copyTree(start, folder);
      place.files
        ..clear()
        ..addAll(atPlace);
      final app = Dying(step);
      // The place ends with the app, too: before and after each of its steps.
      place.before = place.after = (step, name) {
        if (step != 'list') app.change('place $step');
      };
      await app
          .run(() async {
            final database = await openerFor(
              folder,
              factory: app.factory,
            ).open();
            await backupsOf(
              folder,
              database,
              factory: app.factory,
            ).backUp(place, placeName: 'folder');
          })
          .catchError((_) {});
      place.before = place.after = null;
      await app.closeAll();
      if (!app.isDead) break;
      ends.add(app.lastStep!.split(' ').first);

      // Only the very oldest may be gone, and only if a new one is there.
      final gone = atPlace.keys.where((it) => !place.files.containsKey(it));
      final isNew = place.files.length > atPlace.length - gone.length;
      expect(gone, anyOf(isEmpty, isNew ? [atPlace.keys.first] : isEmpty));
      for (final MapEntry(:key, :value) in atPlace.entries) {
        if (!gone.contains(key)) expect(place.files[key], same(value));
      }
      await use((database) async {
        expect(await training(database), before, reason: app.lastStep);
        // The next one works and leaves no more than it should.
        final backups = backupsOf(folder, database);
        expect(
          (await backups.backUp(place, placeName: 'folder')).failure,
          null,
        );
        final found = await backups.list(place);
        expect(
          found.where((it) => it.state == BackupState.good),
          hasLength(Backups.kept),
          reason: app.lastStep,
        );
      });
    }
    expect(ends, containsAll(['place', 'rename', 'write', 'insert', 'delete']));
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('a restore that ends at any step: all or nothing', () async {
    final place = MemoryPlace();
    final backedUp = await use((database) async {
      await fill(database);
      await finishWorkout(database);
      await backupsOf(folder, database).backUp(place, placeName: 'folder');
      return training(database);
    });
    // Since then something changed.
    await use(
      (database) => database.write((writer) async {
        await writer.change(Folders.table, 'f1', [Folders.name('Later')]);
        await writer.erase(CardioEntries.table, 'c1');
      }),
    );
    final before = await use(training);
    final start = Directory('${root.path}/start');
    copyTree(folder, start);

    var old = 0;
    var restored = 0;
    for (var step = 1; ; step++) {
      copyTree(start, folder);
      final app = Dying(step);
      await app
          .run(() async {
            final database = await openerFor(
              folder,
              factory: app.factory,
            ).open();
            final backups = backupsOf(folder, database, factory: app.factory);
            await backups.restore(
              await backups.prepare(place, place.files.keys.single),
            );
          })
          .catchError((_) {});
      await app.closeAll();

      final after = await use(training);
      if (after == backedUp) {
        restored++;
        // And the way back exists.
        await use((database) async {
          final backups = backupsOf(folder, database);
          final earlier = await backups.earlierStates();
          expect(earlier, hasLength(1), reason: app.lastStep);
          await backups.restore(await backups.prepareEarlier(earlier.single));
        });
        expect(await use(training), before, reason: app.lastStep);
      } else {
        expect(after, before, reason: app.lastStep);
        expect(restored, 0, reason: 'once restored, it stays so');
        old++;
      }
      if (!app.isDead) break;
    }
    expect(old, greaterThan(20));
    expect(restored, greaterThan(2));
  }, timeout: const Timeout(Duration(minutes: 5)));

  for (final (what, from, to) in [
    ('set', null, 'three green lamps'),
    ('changed', 'another one here', 'three green lamps'),
    ('removed', 'another one here', null),
  ]) {
    test('the password is $what, and the app ends at any step: the one before '
        'or the new one, or it asks; never open by itself', () async {
      await use((database) async {
        await fill(database);
        await finishWorkout(database);
        if (from != null) await backupsOf(folder, database).setPassword(from);
      });
      final start = Directory('${root.path}/start');
      copyTree(folder, start);
      final ends = <String>{};
      for (var step = 1; ; step++) {
        copyTree(start, folder);
        final app = Dying(step);
        final keys = FolderKeyStore(folder)
          ..before = ((step) async => app.change('before $step'))
          ..after = ((step) async => app.change('after $step'));
        final before = await keys.read();
        await app
            .run(() async {
              final database = await openerFor(
                folder,
                factory: app.factory,
              ).open();
              final backups = backupsOf(
                folder,
                database,
                factory: app.factory,
                keys: keys,
              );
              await (to == null
                  ? backups.removePassword()
                  : backups.setPassword(to));
            })
            .catchError((_) {});
        await app.closeAll();
        if (app.isDead) ends.add(app.lastStep!);

        final isNew = '${await keys.read()}' != '$before';
        final expected = !app.isDead || isNew
            ? (to == null ? BackupPasswordState.off : BackupPasswordState.on)
            : from == null
            ? null
            : BackupPasswordState.on;
        await use((database) async {
          final backups = backupsOf(folder, database);
          final (:state, salt: _) = await backups.passwordState(repair: true);
          final noted = await database.read.setting(Backups.passwordSetting);
          expect(
            state,
            expected ??
                anyOf(BackupPasswordState.off, BackupPasswordState.gone),
            reason: app.lastStep,
          );
          expect(noted, state == BackupPasswordState.off ? isNull : isTrue);
          final place = MemoryPlace();
          await backups.backUp(place, placeName: 'folder');
          expect([
            for (final it in await backups.list(place)) it.state,
          ], state == BackupPasswordState.gone ? isEmpty : [BackupState.good]);
          for (final it in place.files.values) {
            expect(
              String.fromCharCodes(it.take(600)).contains('"salt"'),
              state == BackupPasswordState.on,
            );
          }
          if (state != BackupPasswordState.on) return;
          // And if the key is lost as well, nothing goes out open.
          FolderKeyStore(folder).file.deleteSync();
          expect(
            (await backups.passwordState()).state,
            BackupPasswordState.gone,
          );
        });
        if (!app.isDead) break;
      }
      final step = to == null ? 'clear' : 'write';
      expect(ends, containsAll(['before $step', 'after $step']));
      expect(ends.length, greaterThan(2));
    });
  }

  test('killed while it locks: the good one stays, and nothing half comes '
      'after it', () async {
    final at = Directory('${root.path}/place')..createSync();
    final place = FolderPlace(at);
    await use((database) async {
      await fill(database);
      await finishWorkout(database);
      // Enough for the locking to take a moment.
      await database.write((it) => it.setSetting('much', 'x' * 8000000));
      final backups = backupsOf(folder, database);
      await backups.setPassword('three green lamps');
      final run = await backups.backUp(place, placeName: 'folder');
      expect(run.failure, isNull, reason: '$problems');
    });
    final first = at.listSync().whereType<File>().single;
    final bytes = first.readAsBytesSync();
    final before = await use(training);
    for (var attempt = 0; attempt < 8; attempt++) {
      final child = await Child.start([
        folder.path,
        at.path,
      ], program: 'test/data/backup/child.dart');
      await child.says(attempt.isEven ? 'open' : 'prepared');
      await Future<void>.delayed(Duration(milliseconds: 60 + attempt * 110));
      await child.kill();
      expect(first.readAsBytesSync(), bytes);
      await use((database) async {
        expect(await training(database), before, reason: '$attempt');
        final backups = backupsOf(folder, database);
        final state = await backups.passwordState();
        expect(state.state, BackupPasswordState.on);
        await backups.discard(
          await backups.prepare(place, first.uri.pathSegments.last),
        );
      });
      for (final it in at.listSync().whereType<File>()) {
        // Whatever the child has put there: never an open one.
        final start = String.fromCharCodes(it.readAsBytesSync().take(600));
        if (start.contains('\n{')) expect(start, contains('"salt"'));
        if (it.path != first.path) it.deleteSync();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('a real process, killed at any moment', () async {
    final at = Directory('${root.path}/place')..createSync();
    final place = FolderPlace(at);
    await use((database) async {
      await fill(database);
      await finishWorkout(database);
      // Enough for each step to take a moment.
      await database.write((it) => it.setSetting('much', 'x' * 8000000));
      final run = await backupsOf(
        folder,
        database,
      ).backUp(place, placeName: 'folder');
      expect(run.failure, isNull, reason: '$problems');
    });
    final first = at.listSync().whereType<File>().single;
    final bytes = first.readAsBytesSync();
    final before = await use(training);

    for (var attempt = 0; attempt < 8; attempt++) {
      final child = await Child.start([
        folder.path,
        at.path,
      ], program: 'test/data/backup/child.dart');
      await child.says(attempt.isEven ? 'open' : 'prepared');
      await Future<void>.delayed(Duration(milliseconds: 30 + attempt * 60));
      await child.kill();
      expect(first.readAsBytesSync(), bytes);
      await use((database) async {
        expect(await training(database), before, reason: '$attempt');
        final all = await backupsOf(folder, database).list(place);
        expect(
          all.singleWhere((it) => it.name == first.uri.pathSegments.last).state,
          BackupState.good,
        );
      });
      for (final it in at.listSync()) {
        if (it.path != first.path) it.deleteSync();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
