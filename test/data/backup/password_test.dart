// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Backups with a password: when they are locked, when the key is gone, and
/// getting them back here and on another phone.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backup_file.dart';
import 'package:jolokilo/data/backup/backup_lock.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/platform/backup/key_store.dart';

import '../support.dart';
import 'support.dart';

/// The folder of one phone, and what is open there.
final class Phone {
  Phone(this.folder) : keys = FolderKeyStore(folder);

  final Directory folder;
  final FolderKeyStore keys;
  late JolokiloDatabase database;
  late Backups backups;

  Future<void> open() async {
    database = await openerFor(folder).open();
    backups = backupsOf(folder, database, keys: keys);
  }

  Future<void> set(String typed) async =>
      backups.setPassword(await backups.preparePassword(typed));

  Future<BackupPasswordState> state() async =>
      (await backups.passwordState()).state;
}

void main() {
  late Directory root;
  late Phone phone;
  late MemoryPlace place;
  final phones = <Phone>[];

  Future<Phone> newPhone() async {
    final folder = Directory('${root.path}/${phones.length}')..createSync();
    final phone = Phone(folder);
    phones.add(phone);
    await phone.open();
    return phone;
  }

  setUp(() async {
    problems.clear();
    root = Directory.systemTemp.createTempSync('jolokilo');
    place = MemoryPlace();
    phone = await newPhone();
    await fill(phone.database);
    await finishWorkout(phone.database);
  });
  tearDown(() async {
    for (final it in phones) {
      await it.database.close();
    }
    phones.clear();
    root.deleteSync(recursive: true);
  });

  const password = 'three green lamps';

  Future<BackupRun> run(Phone from) =>
      from.backups.backUp(place, placeName: 'folder');

  Future<String> backUp(Phone from) async {
    final before = {...place.files.keys};
    expect((await run(from)).failure, isNull, reason: '$problems');
    return place.files.keys.singleWhere((it) => !before.contains(it));
  }

  Future<BackupCheck> check(String name) async {
    final file = File('${root.path}/check')
      ..writeAsBytesSync(place.files[name]!);
    return checkBackupFile(file, newestLayout: 99);
  }

  Future<BackupState> stateOf(String name) async => (await check(name)).state;

  Matcher problem(RestoreProblemKind kind) =>
      throwsA(isA<RestoreProblem>().having((it) => it.kind, 'kind', kind));

  Future<BackupKey?> restore(Phone to, String name, [String? typed]) async {
    final ready = await to.backups.prepare(
      place,
      name,
      password: typed == null ? null : await to.backups.preparePassword(typed),
    );
    final unusedKey = await to.backups.restore(ready);
    await to.open();
    return unusedKey;
  }

  group('making', () {
    test('without a password nothing is as with one', () async {
      expect(await phone.state(), BackupPasswordState.off);
      final name = await backUp(phone);
      expect(await stateOf(name), BackupState.good);
      final text = latin1.decode(place.files[name]!);
      expect(text, contains('"protection":"none","database_bytes":'));
      for (final word in ['salt', 'nonce', 'passes']) {
        expect(text.split('\n')[1], isNot(contains(word)));
      }
      expect(phone.keys.file.existsSync(), isFalse);
      expect(
        await phone.database.read.setting(Backups.passwordSetting),
        isNull,
      );
    });

    test('from then on locked, and without one again', () async {
      final before = await backUp(phone);
      final untouched = place.files[before];
      await phone.set(password);
      expect(await phone.state(), BackupPasswordState.on);
      final locked = [await backUp(phone), await backUp(phone)];
      expect(place.files[before], same(untouched));
      final nonces = <String>{};
      for (final it in locked) {
        final (:state, :header) = await check(it);
        expect(state, BackupState.locked);
        nonces.add(header!.lock!.nonce);
        expect(
          latin1.decode(place.files[it]!),
          isNot(contains('SQLite format')),
        );
      }
      expect(nonces, hasLength(2));
      await phone.backups.removePassword();
      expect(await phone.state(), BackupPasswordState.off);
      expect(await stateOf(await backUp(phone)), BackupState.good);
      expect(await stateOf(locked.first), BackupState.locked);
    });

    test('it is still on at the next start', () async {
      await phone.set(password);
      final salt = (await phone.backups.passwordState()).salt;
      await phone.database.close();
      await phone.open();
      expect((await phone.backups.passwordState()).salt, salt);
      expect(await stateOf(await backUp(phone)), BackupState.locked);
    });

    test('the same password set again has another key', () async {
      await phone.set(password);
      final salt = (await phone.backups.passwordState()).salt;
      await phone.set(password);
      expect((await phone.backups.passwordState()).salt, isNot(salt));
    });

    test('nobody finds the password, the key or the training outside of the '
        'key store', () async {
      await phone.set(password);
      final stored = phone.keys.file.readAsStringSync();
      final key = (jsonDecode(stored) as Map)['key'] as String;
      expect(stored, isNot(contains(password)));
      final name = await backUp(phone);
      place.files['bad.jolokilo'] = Uint8List(9);
      await phone.backups.list(place);
      await run(phone);

      final raw = latin1.decode([
        for (var i = 0; i < key.length; i += 2)
          int.parse(key.substring(i, i + 2), radix: 16),
      ]);
      final secrets = [
        password,
        key,
        raw,
        base64Encode(latin1.encode(raw)).replaceAll('=', ''),
      ];
      void expectNone(String text, String where) {
        for (final it in secrets) {
          expect(text.contains(it), isFalse, reason: where);
        }
      }

      for (final it in phone.folder.listSync(recursive: true)) {
        if (it is File && it.path != phone.keys.file.path) {
          expectNone(latin1.decode(it.readAsBytesSync()), it.path);
        }
      }
      for (final MapEntry(:key, :value) in place.files.entries) {
        expectNone(latin1.decode(value), key);
      }
      final export = File('${root.path}/export');
      await writeExport(
        phone.database,
        file: export,
        exercises: ExerciseList.parse(
          File(ExerciseList.asset).readAsStringSync(),
        ),
        language: 'en',
        now: DateTime.utc(2026, 12, 31),
      );
      expectNone(latin1.decode(export.readAsBytesSync()), 'export');
      expectNone('$problems', 'log');
      expectNone('${await phone.backups.list(place)}', 'list');
      expect(await stateOf(name), BackupState.locked);
    });

    test('a file that comes back unlike it was written', () async {
      await phone.set(password);
      place.spoil = (bytes) =>
          Uint8List.fromList(bytes)..[bytes.length ~/ 2] ^= 1;
      expect(BackupFailure.of(await run(phone)), BackupFailure.notAsWritten);
      expect(place.files, isEmpty);
    });
  });

  group('the key is gone:', () {
    test('no backup is made, least of all an open one', () async {
      await phone.set(password);
      await backUp(phone);
      final before = Map.of(place.files);
      for (final lose in <void Function()>[
        phone.keys.lose,
        () => phone.keys.file.deleteSync(),
        () => phone.keys.file.writeAsStringSync('{"key":"no"}'),
        () => phone.keys.refuses = true,
      ]) {
        lose();
        expect(await phone.state(), BackupPasswordState.gone);
        expect(BackupFailure.of(await run(phone)), BackupFailure.passwordGone);
        expect(place.files, before);
        phone.keys.refuses = false;
      }
    });

    test('entered again it goes on; the old files open with what was typed '
        'then', () async {
      await phone.set(password);
      final old = await backUp(phone);
      phone.keys.lose();
      // Listed as locked, because this phone can't open it any more.
      expect(
        (await phone.backups.list(place)).single.state,
        BackupState.locked,
      );
      await expectLater(
        phone.backups.prepare(place, old),
        problem(RestoreProblemKind.passwordNeeded),
      );
      await phone.set(password);
      expect(await phone.state(), BackupPasswordState.on);
      expect(await stateOf(await backUp(phone)), BackupState.locked);
      // Another key now, the salt is new.
      await expectLater(
        phone.backups.prepare(place, old),
        problem(RestoreProblemKind.passwordNeeded),
      );
      await phone.backups.discard(
        await phone.backups.prepare(place, old, password: password),
      );
    });

    test('or the user says that there is to be none', () async {
      await phone.set(password);
      phone.keys.lose();
      await phone.backups.removePassword();
      expect(await stateOf(await backUp(phone)), BackupState.good);
    });

    test('a phone that can not keep it: nothing is changed', () async {
      phone.keys.refuses = true;
      await expectLater(
        phone.backups.setPassword(password),
        throwsA(isA<KeyStoreProblem>()),
      );
      phone.keys.refuses = false;
      expect(await phone.state(), BackupPasswordState.off);
      expect(await stateOf(await backUp(phone)), BackupState.good);

      await phone.set(password);
      final salt = (await phone.backups.passwordState()).salt;
      phone.keys.refuses = true;
      await expectLater(
        phone.backups.setPassword('another one here'),
        throwsA(isA<KeyStoreProblem>()),
      );
      phone.keys.refuses = false;
      expect((await phone.backups.passwordState()).salt, salt);
    });

    test('an older copy of the database from before the password: locked, and '
        'repaired in case the key is lost, too', () async {
      await phone.set(password);
      await phone.database.write(
        (writer) => writer.setSetting(Backups.passwordSetting, null),
      );
      expect(await phone.state(), BackupPasswordState.on);
      expect(await stateOf(await backUp(phone)), BackupState.locked);
      await phone.backups.passwordState(repair: true);
      phone.keys.file.deleteSync();
      expect(await phone.state(), BackupPasswordState.gone);
    });
  });

  group('what is said and what is so are the same', () {
    /// From now on the database does not take what says that there is a
    /// password, or that there is none.
    Future<void> breakSetting() async {
      for (final what in ['INSERT', 'UPDATE', 'DELETE']) {
        final row = what == 'DELETE' ? 'OLD' : 'NEW';
        await phone.database.write(
          (writer) => writer.run(
            'CREATE TRIGGER no_$what BEFORE $what ON setting '
            "WHEN $row.key = '${Backups.passwordSetting}' "
            "BEGIN SELECT RAISE(ABORT, 'test'); END",
          ),
        );
      }
    }

    Future<Object?> noted() =>
        phone.database.read.setting(Backups.passwordSetting);

    test('setting, but the database fails: there is none', () async {
      await breakSetting();
      await expectLater(phone.set(password), throwsException);
      expect(await phone.state(), BackupPasswordState.off);
      expect(phone.keys.file.existsSync(), isFalse);
      expect(await stateOf(await backUp(phone)), BackupState.good);
    });

    test('changing, but the database fails: the old one', () async {
      await phone.set(password);
      final before = await phone.backups.passwordState();
      await breakSetting();
      await expectLater(phone.set('another one here'), throwsException);
      expect(await phone.backups.passwordState(), before);
    });

    test('removing, but the database fails: it is still on', () async {
      await phone.set(password);
      final before = await phone.backups.passwordState();
      await breakSetting();
      await expectLater(phone.backups.removePassword(), throwsException);
      expect(await phone.backups.passwordState(), before);
      expect(await stateOf(await backUp(phone)), BackupState.locked);
    });

    test('removing, but the key stays: on, also in the database', () async {
      await phone.set(password);
      final before = await phone.backups.passwordState();
      phone.keys.before = (_) => throw const KeyStoreProblem('test');
      await expectLater(
        phone.backups.removePassword(),
        throwsA(isA<KeyStoreProblem>()),
      );
      expect(await phone.backups.passwordState(), before);
      expect(await noted(), isTrue);
    });

    test('the phone stores something else: the old one is back', () async {
      final bad = Uint8List.fromList([1, 2, 3]);
      phone.keys.spoil = (_) => bad;
      await expectLater(phone.set(password), throwsA(isA<KeyStoreProblem>()));
      expect(
        (await phone.state(), await noted()),
        (BackupPasswordState.off, null),
      );

      phone.keys.spoil = null;
      await phone.set(password);
      final before = await phone.backups.passwordState();
      var isFirst = true;
      phone.keys.spoil = (key) {
        final stored = isFirst ? bad : key;
        isFirst = false;
        return stored;
      };
      await expectLater(
        phone.set('another one here'),
        throwsA(isA<KeyStoreProblem>()),
      );
      expect(await phone.backups.passwordState(), before);
    });

    test('nor can it be put back: asked for, never open', () async {
      phone.keys.after = (step) async {
        if (step == 'write') phone.keys.lose();
      };
      phone.keys.before = (step) async {
        if (step == 'clear') throw const KeyStoreProblem('test');
      };
      await expectLater(phone.set(password), throwsA(isA<KeyStoreProblem>()));
      expect(await phone.state(), BackupPasswordState.gone);
      expect(BackupFailure.of(await run(phone)), BackupFailure.passwordGone);
    });

    test('the phone says no, but has done it: done', () async {
      phone.keys.after = (_) => throw const KeyStoreProblem('test');
      expect(
        (await phone.backups.setPassword(password)).state,
        BackupPasswordState.on,
      );
      expect(await phone.state(), BackupPasswordState.on);
      expect(
        (await phone.backups.removePassword()).state,
        BackupPasswordState.off,
      );
      expect(await phone.state(), BackupPasswordState.off);
    });

    test('a backup that begins in between waits for the moment', () async {
      final written = Completer<void>();
      final go = Completer<void>();
      phone.keys.before = (_) async {
        written.complete();
        await go.future;
      };
      final setting = phone.set(password);
      await written.future;
      final made = backUp(phone);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(place.files, isEmpty);
      go.complete();
      await setting;
      expect(await stateOf(await made), BackupState.locked);
    });
  });

  group('getting back', () {
    late String before;
    setUp(() async => before = await training(phone.database));

    test('on this phone nobody is asked', () async {
      await phone.set(password);
      final name = await backUp(phone);
      final found = (await phone.backups.list(place)).single;
      expect((found.state, found.workouts), (BackupState.good, 2));
      await restore(phone, name);
      expect(await training(phone.database), before);
      expect(await phone.state(), BackupPasswordState.on);
    });

    test('on a new phone: wrong, wrong, right, and it goes on with this '
        'password', () async {
      await phone.set(password);
      final name = await backUp(phone);
      final other = await newPhone();
      final empty = await contents(other.database);
      final found = (await other.backups.list(place)).single;
      expect((found.state, found.workouts), (BackupState.locked, 2));
      await expectLater(
        other.backups.prepare(place, name),
        problem(RestoreProblemKind.passwordNeeded),
      );
      for (final wrong in ['three green lamp', 'Three green lamps', '']) {
        await expectLater(
          other.backups.prepare(place, name, password: wrong),
          problem(RestoreProblemKind.passwordWrong),
        );
        expect(await contents(other.database), empty);
        expect(
          Directory('${other.folder.path}/backup').listSync(),
          isEmpty,
          reason: 'nothing that was opened lies about',
        );
      }
      // Other spaces, as another keyboard makes them.
      await restore(other, name, ' three\u00A0green lamps ');
      expect(await training(other.database), before);
      expect(await other.state(), BackupPasswordState.on);
      final next = await backUp(other);
      expect(await stateOf(next), BackupState.locked);
      // Its own key now opens the first one, too.
      await restore(other, name);
      // And the first phone opens those of the second one: the same key.
      await restore(phone, next);
      expect(await training(phone.database), before);
    });

    test('a phone with a password of its own keeps it', () async {
      await phone.set(password);
      final name = await backUp(phone);
      final other = await newPhone();
      await other.set('another one here');
      final salt = (await other.backups.passwordState()).salt;
      await restore(other, name, password);
      expect((await other.backups.passwordState()).salt, salt);
    });

    test('one that backs up without a password goes on so, until the user '
        'takes that of the backup', () async {
      await phone.set(password);
      final name = await backUp(phone);
      final other = await newPhone();
      await other.database.write(
        (writer) => writer.setSetting('backup', {'on': true}),
      );
      final key = await restore(other, name, password);
      expect(await other.state(), BackupPasswordState.off);
      expect(other.keys.file.existsSync(), isFalse);
      await other.backups.usePassword(key!);
      final next = await backUp(other);
      expect(await stateOf(next), BackupState.locked);
      final third = await newPhone();
      expect(await restore(third, next, password), isNull);
    });

    test('one without a password brings none and takes none', () async {
      final name = await backUp(phone);
      final other = await newPhone();
      await restore(other, name);
      expect(await other.state(), BackupPasswordState.off);
      await phone.set(password);
      await restore(phone, name);
      expect(await phone.state(), BackupPasswordState.on);
      expect(await stateOf(await backUp(phone)), BackupState.locked);
    });

    test('the new phone can not keep the key: it asks again', () async {
      await phone.set(password);
      final name = await backUp(phone);
      final other = await newPhone();
      final ready = await other.backups.prepare(
        place,
        name,
        password: password,
      );
      other.keys.refuses = true;
      await other.backups.restore(ready);
      other.keys.refuses = false;
      await other.open();
      expect(await training(other.database), before);
      expect(await other.state(), BackupPasswordState.gone);
      expect(BackupFailure.of(await run(other)), BackupFailure.passwordGone);
    });

    test('without a database, as on the rescue page', () async {
      await phone.set(password);
      final name = await backUp(phone);
      final other = await newPhone();
      await other.database.close();
      final rescue = backupsOf(other.folder, null, keys: other.keys);
      await expectLater(
        rescue.prepare(place, name),
        problem(RestoreProblemKind.passwordNeeded),
      );
      await rescue.restore(
        await rescue.prepare(place, name, password: password),
      );
      await other.open();
      expect(await training(other.database), before);
      expect(await other.state(), BackupPasswordState.on);
    });

    test(
      'locked with the right password, but it holds something bad',
      () async {
        await phone.set(password);
        final name = await backUp(phone);
        final key = BackupKey.fromStored((await phone.keys.read())!);
        final header = (await check(name)).header!;
        final from = File('${root.path}/from');
        final to = File('${root.path}/to');
        for (final content in [
          List.filled(5000, 65),
          [...ascii.encode('SQLite format 3'), 0, ...List.filled(5000, 255)],
        ]) {
          from.writeAsBytesSync(content);
          await writeBackupFile(
            to,
            BackupHeader(
              layout: 1,
              made: header.made,
              series: header.series,
              number: 9,
              plans: 1,
              workouts: 1,
              databaseBytes: content.length + lockTagBytes,
              lock: (recipe: key.recipe, nonce: DatabaseLock.newNonce()),
            ),
            from,
            key: key,
          );
          place.files['bad.jolokilo'] = to.readAsBytesSync();
          await expectLater(
            phone.backups.prepare(place, 'bad.jolokilo'),
            problem(RestoreProblemKind.damaged),
          );
          expect(await training(phone.database), before);
        }
      },
    );

    test('damaged is said without asking for a password', () async {
      await phone.set(password);
      final name = await backUp(phone);
      place.files[name] = place.files[name]!.sublist(0, 9000);
      final other = await newPhone();
      await expectLater(
        other.backups.prepare(place, name),
        problem(RestoreProblemKind.damaged),
      );
    });
  });

  group('which ones go', () {
    test('ten with this password; those with an old one do not count, and go '
        'when there are ten newer ones', () async {
      await phone.set(password);
      final old = [for (var i = 0; i < 3; i++) await backUp(phone)];
      await phone.set('another one here');
      final names = <String>[];
      for (var i = 0; i < Backups.kept; i++) {
        expect(place.files.keys, containsAll(old));
        names.add(await backUp(phone));
      }
      expect(place.files.keys.toSet(), names.toSet());
      names.add(await backUp(phone));
      expect(place.files.keys.toSet(), names.skip(1).toSet());
    });

    test('open ones from before the password count', () async {
      final open = [for (var i = 0; i < 9; i++) await backUp(phone)];
      await phone.set(password);
      final first = await backUp(phone);
      expect(place.files.keys, containsAll(open));
      await backUp(phone);
      expect(place.files.keys, isNot(contains(open.first)));
      expect(place.files.keys, containsAll([...open.skip(1), first]));
    });

    test('damaged locked ones neither count nor go', () async {
      await phone.set(password);
      final bad = await backUp(phone);
      place.files[bad] = place.files[bad]!.sublist(0, 9000);
      for (var i = 0; i < 12; i++) {
        await backUp(phone);
      }
      expect(place.files, hasLength(Backups.kept + 1));
      expect(place.files.keys, contains(bad));
    });
  });
}
