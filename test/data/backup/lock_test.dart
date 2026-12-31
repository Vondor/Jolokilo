// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The locked file by itself: published examples, a file that has to open for
/// ever, and every part of it changed.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' show SecretKey;
import 'package:cryptography/dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/backup/backup_file.dart';
import 'package:jolokilo/data/backup/backup_lock.dart';
import 'package:jolokilo/data/backup/backup_password.dart';

import '../support.dart';
import 'support.dart';

/// Made once by the app with the usual cost and never changed again. The
/// database in it is the sample; `tools/test_open_backup.py` opens it, too.
const golden = 'test/data/backup/locked_for_ever.jolokilo';
const goldenPassword = 'Drei Kürbisse im Aufzug';

String hex(List<int> bytes) =>
    [for (final it in bytes) it.toRadixString(16).padLeft(2, '0')].join();

Uint8List bytes(String hex) => Uint8List.fromList([
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
]);

BackupKey keyOf(String key) => BackupKey.fromStored(
  utf8.encode(
    jsonEncode({
      'salt': '00' * 16,
      'memory_kib': 8,
      'passes': 1,
      'lanes': 1,
      'key': key,
    }),
  ),
);

String keyIn(BackupKey key) =>
    (jsonDecode(utf8.decode(key.toStored())) as Map)['key'] as String;

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('jolokilo'));
  tearDown(() => root.deleteSync(recursive: true));

  File file(String name, [List<int>? content]) {
    final file = File('${root.path}/$name');
    if (content != null) file.writeAsBytesSync(content);
    return file;
  }

  group('published examples', () {
    test('Argon2id: RFC 9106, section 5.3', () async {
      final key =
          await DartArgon2id(
            parallelism: 4,
            memory: 32,
            iterations: 3,
            hashLength: 32,
            maxIsolates: 0,
          ).deriveKey(
            secretKey: SecretKey(List.filled(32, 1)),
            nonce: List.filled(16, 2),
            optionalSecret: List.filled(8, 3),
            associatedData: List.filled(12, 4),
          );
      expect(
        hex(await key.extractBytes()),
        '0d640df58d78766c08c037a34a8b53c9d01ef0452d75b65eb52520e96b01e659',
      );
    });

    test('Argon2id as we use it, against another library', () async {
      // Made with Python: Argon2id(salt=bytes(range(16)), length=32,
      // iterations=..., lanes=1, memory_cost=...).derive(...) of
      // cryptography 50.0.1, which works with OpenSSL.
      for (final (password, memoryKib, passes, wanted) in [
        (
          'three green lamps',
          8,
          1,
          'cd24d6ab1195b0f6914027ab22e8353f7b610001870f3a68b29fdbd1b136c363',
        ),
        (
          'Drei Kürbisse',
          19456,
          2,
          'e9cea4d1c525c000106c189fe8119e892de2b00f0cd424ba24348a054671e96f',
        ),
        (
          'żółw 🏋 w windzie',
          65536,
          3,
          '89d23951552b02eebcbdfad8a8320be9c1a57c31a01ed4e77f96cc8e9315ae26',
        ),
        (
          'x' * 300,
          1024,
          5,
          '6466ff19d07d13f88e1f5706e805068a5e6f7e47bbe75554f6236e419b77db77',
        ),
      ]) {
        final key = await BackupKey.derive(
          password,
          KeyRecipe(
            salt: '000102030405060708090a0b0c0d0e0f',
            memoryKib: memoryKib,
            passes: passes,
          ),
        );
        expect(keyIn(key), wanted, reason: '$memoryKib $passes');
      }
    });

    test('ChaCha20-Poly1305: RFC 8439, section 2.8.2', () {
      final key = keyOf(
        '808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f',
      );
      const nonce = '070000004041424344454647';
      final readable = bytes('50515253c0c1c2c3c4c5c6c7');
      final text = utf8.encode(
        'Ladies and Gentlemen of the class of \'99: If I could offer you only '
        'one tip for the future, sunscreen would be it.',
      );
      const locked =
          'd31a8d34648e60db7b86afbc53ef7ec2a4aded51296e08fea9e2b5a736ee62d6'
          '3dbea45e8ca9671282fafb69da92728b1a71de0a9e060b2905d6a5b67ecd3b36'
          '92ddbd7f2d778b8c9803aee328091b58fab324e4fad675945585808b4831d7bc'
          '3ff4def08e4b7a9de576d26586cec64b6116';
      const tag = '1ae10b594f09e26a7e902ecbd0600691';
      // In one piece and in pieces of every size: it has to be the same.
      for (var size = 1; size <= text.length; size++) {
        Iterable<Uint8List> cut(List<int> all) sync* {
          for (var i = 0; i < all.length; i += size) {
            yield Uint8List.fromList(all.sublist(i, min(i + size, all.length)));
          }
        }

        final closing = DatabaseLock.closing(key, nonce, readable);
        final out = [for (final it in cut(text)) ...closing.add(it)];
        expect(hex(out), locked, reason: '$size');
        expect(hex(closing.tag()), tag, reason: '$size');
        final opening = DatabaseLock.opening(key, nonce, readable);
        final back = [for (final it in cut(out)) ...opening.add(it)];
        expect(back, text, reason: '$size');
        expect(opening.isGenuine(bytes(tag)), isTrue, reason: '$size');
      }
    });
  });

  group('the file that opens for ever', () {
    late BackupKey key;
    late BackupHeader header;
    setUpAll(() async {
      final check = await checkBackupFile(File(golden), newestLayout: 99);
      expect(check.state, BackupState.locked);
      header = check.header!;
      key = await BackupKey.derive(goldenPassword, header.lock!.recipe);
    });

    test('opens, and holds the sample', () async {
      final database = file('opened');
      expect(await openLockedBackup(File(golden), key, into: database), isTrue);
      final folder = Directory('${root.path}/app')..createSync();
      database.renameSync(openerFor(folder).files.database.path);
      final opened = await openerFor(folder).open();
      try {
        final rows = await opened.read.sql(
          'SELECT name FROM plan WHERE deleted_utc_ms IS NULL',
        );
        expect(rows, hasLength(header.plans));
        expect('${rows.first.columns['name']}', isNotEmpty);
      } finally {
        await opened.close();
      }
    });

    test('and this app still writes it byte for byte', () async {
      final database = file('opened');
      await openLockedBackup(File(golden), key, into: database);
      final again = file('again');
      await writeBackupFile(again, header, database, key: key);
      expect(again.readAsBytesSync(), File(golden).readAsBytesSync());
    });

    test('its cost is the usual one', () {
      final (:recipe, nonce: _) = header.lock!;
      expect((
        memoryKib: recipe.memoryKib,
        passes: recipe.passes,
      ), usualKeyCost);
    });
  });

  group('a locked file', () {
    const password = 'three green lamps';
    late BackupKey key;
    late Uint8List inside;
    late Uint8List whole;

    BackupHeader headerFor(int length, {BackupLock? lock}) => BackupHeader(
      layout: 1,
      made: berlin('2026-12-31T18:00:00'),
      series: 'a' * 32,
      number: 3,
      plans: 1,
      workouts: 2,
      databaseBytes: length + (lock == null ? 0 : lockTagBytes),
      lock: lock,
    );

    Future<Uint8List> lock(Uint8List content) async {
      final to = file('to');
      await writeBackupFile(
        to,
        headerFor(
          content.length,
          lock: (recipe: key.recipe, nonce: DatabaseLock.newNonce()),
        ),
        file('from', content),
        key: key,
      );
      return to.readAsBytesSync();
    }

    /// With a checksum that fits, as somebody would do on purpose.
    Uint8List summed(List<int> changed) {
      final all = changed.sublist(0, changed.length - 9);
      final zipped = Uint8List.fromList(gzip.encode(all));
      final sum = ByteData.sublistView(
        zipped,
        zipped.length - 8,
      ).getUint32(0, Endian.little);
      return Uint8List.fromList([
        ...all,
        ...ascii.encode('${sum.toRadixString(16).padLeft(8, '0')}\n'),
      ]);
    }

    Future<BackupState> stateOf(List<int> content) async =>
        (await checkBackupFile(file('look', content), newestLayout: 1)).state;

    Future<bool> opens(List<int> content, [BackupKey? other]) async {
      final into = file('into');
      final isOpen = await openLockedBackup(
        file('look', content),
        other ?? key,
        into: into,
      );
      if (isOpen) {
        expect(into.readAsBytesSync(), inside);
      } else {
        expect(into.existsSync(), isFalse, reason: 'nothing of it is left');
      }
      return isOpen;
    }

    int databaseStart() => whole.indexOf(10, whole.indexOf(10) + 1) + 1;

    setUp(() async {
      key = await BackupKey.derive(password, KeyRecipe.fresh(cheap));
      final random = Random(7);
      inside = Uint8List.fromList([
        for (var i = 0; i < 700001; i++) random.nextInt(256),
      ]);
      whole = await lock(inside);
    });

    test('says what it is, opens with its key, and hides the rest', () async {
      expect(await stateOf(whole), BackupState.locked);
      expect(await opens(whole), isTrue);
      final head = latin1.decode(whole.sublist(0, databaseStart()));
      expect(head, contains('"protection":"argon2id-chacha20-poly1305"'));
      expect(head, contains('"workouts":2'));
      final body = whole.sublist(databaseStart());
      expect(body.length, inside.length + lockTagBytes + 9);
      var same = 0;
      for (var i = 0; i < inside.length; i++) {
        if (body[i] == inside[i]) same++;
      }
      // By chance one in 256.
      expect(same, lessThan(inside.length ~/ 200));
    });

    test('of every length, also next to the size of a piece', () async {
      for (final length in [1, 15, 16, 17, 63, 64, 65, 1 << 18, 524289]) {
        inside = Uint8List.fromList(List.filled(length, 9));
        final file = await lock(inside);
        expect(await stateOf(file), BackupState.locked, reason: '$length');
        expect(await opens(file), isTrue, reason: '$length');
      }
    });

    test('the same twice is never the same file', () async {
      final again = await lock(inside);
      final start = databaseStart();
      expect(again.length, whole.length);
      expect(again.sublist(start), isNot(whole.sublist(start)));
    });

    test('another password, or the same with another salt', () async {
      final wrong = await BackupKey.derive('three green lamp', key.recipe);
      expect(await opens(whole, wrong), isFalse);
      final other = await BackupKey.derive(password, KeyRecipe.fresh(cheap));
      expect(other.isSame(key), isFalse);
      expect(await opens(whole, other), isFalse);
      final same = await BackupKey.derive(password, key.recipe);
      expect(same.isSame(key), isTrue);
      expect(await opens(whole, same), isTrue);
    });

    test('damage is damage, not a wrong password', () async {
      final random = Random(3);
      for (var i = 0; i < 40; i++) {
        final changed = Uint8List.fromList(whole);
        // Not in the first lines: there it can also look like a newer form.
        final at =
            databaseStart() + random.nextInt(whole.length - databaseStart());
        changed[at] ^= 1 << random.nextInt(8);
        expect(await stateOf(changed), BackupState.damaged, reason: '$at');
      }
      for (final length in [
        0,
        10,
        databaseStart(),
        databaseStart() + 1000,
        whole.length - 30,
        whole.length - 9,
        whole.length - 1,
      ]) {
        expect(
          await stateOf(whole.sublist(0, length)),
          BackupState.damaged,
          reason: '$length',
        );
      }
    });

    test('whatever is changed on purpose: it does not open', () async {
      final start = databaseStart();
      for (final at in [
        start,
        start + 1,
        start + inside.length ~/ 2,
        start + inside.length - 1,
        // The tag.
        start + inside.length,
        start + inside.length + 15,
      ]) {
        final changed = Uint8List.fromList(whole);
        changed[at] ^= 1;
        final bad = summed(changed);
        expect(await stateOf(bad), BackupState.locked, reason: '$at');
        expect(await opens(bad), isFalse, reason: '$at');
      }
    });

    test('what can be read can not be changed either', () async {
      final head = latin1.decode(whole.sublist(0, databaseStart()));
      final json = jsonDecode(head.split('\n')[1]) as Map<String, dynamic>;
      const others = <String, Object>{
        'made_utc_ms': 1796000000000,
        'made_offset_min': 0,
        'series': 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
        'number': 4,
        'plans': 0,
        'workouts': 3,
        'nonce': '000102030405060708090a0b',
      };
      Uint8List withLine(Map<String, dynamic> line) => summed([
        ...latin1.encode('${head.split('\n')[0]}\n${jsonEncode(line)}\n'),
        ...whole.sublist(databaseStart()),
      ]);
      expect(withLine(json), whole);
      for (final MapEntry(:key, :value) in others.entries) {
        expect(json[key], isNot(value));
        final bad = withLine({...json, key: value});
        expect(await stateOf(bad), BackupState.locked, reason: key);
        expect(await opens(bad), isFalse, reason: key);
      }
      // Not even a space or a field more.
      expect(await opens(withLine({...json, 'more': 1})), isFalse);
      final spaced = summed([
        ...latin1.encode(head.replaceFirst(',"', ', "')),
        ...whole.sublist(databaseStart()),
      ]);
      expect(await stateOf(spaced), BackupState.locked);
      expect(await opens(spaced), isFalse);
    });

    test('that wants too much of the phone is refused unopened', () async {
      final head = latin1.decode(whole.sublist(0, databaseStart()));
      Future<BackupState> with_(String from, Object to) {
        expect(head, contains(from));
        return stateOf(
          summed([
            ...latin1.encode(head.replaceFirst(from, '$to')),
            ...whole.sublist(databaseStart()),
          ]),
        );
      }

      for (final kib in [0, 7, -8, 128 * 1024 + 1, 1 << 40]) {
        expect(
          await with_('"memory_kib":8', '"memory_kib":$kib'),
          BackupState.newer,
          reason: '$kib',
        );
      }
      for (final passes in [0, -1, 100000000, 1 << 62]) {
        expect(
          await with_('"passes":1', '"passes":$passes'),
          BackupState.newer,
          reason: '$passes',
        );
      }
      expect(await with_('"lanes":1', '"lanes":2'), BackupState.newer);
      for (final (from, to) in [
        ('"memory_kib":8', '"memory_kib":"8"'),
        ('"memory_kib":8', '"memory_kib":8.5'),
        ('"passes":1,', ''),
        ('"salt":"${key.recipe.salt}"', '"salt":"00"'),
        ('"salt":"${key.recipe.salt}"', '"salt":"${'G' * 32}"'),
        ('"nonce":"', '"nonce":"00'),
      ]) {
        expect(await with_(from, to), BackupState.damaged, reason: to);
      }
      // Asked directly it does not begin either.
      await expectLater(
        BackupKey.derive(
          password,
          KeyRecipe(salt: '00' * 16, memoryKib: 1 << 30, passes: 1),
        ),
        throwsArgumentError,
      );
    });

    test('what is compared with the original has to be the same', () async {
      final look = file('look', whole);
      Future<bool> same(List<int> other) =>
          openLockedBackup(look, key, sameAs: file('other', other));
      expect(await same(inside), isTrue);
      expect(await same([...inside, 0]), isFalse);
      expect(await same(inside.sublist(1)), isFalse);
      expect(await same(Uint8List.fromList(inside)..[700000] ^= 1), isFalse);
    });

    test('the key goes only with its file, and nobody reads it by chance', () {
      expect(
        () => writeBackupFile(
          file('to'),
          headerFor(inside.length),
          file('from'),
          key: key,
        ),
        throwsArgumentError,
      );
      expect('$key', 'BackupKey');
      expect('${key.recipe}', isNot(contains(keyIn(key))));
    });
  });

  group('what counts as the password', () {
    late BackupPassword password;
    setUp(() => password = passwordIn(root));

    test('the same signs from another keyboard', () async {
      expect(
        await password.prepare('u\u0308ber alle Berge'),
        await password.prepare('über alle Berge'),
      );
      expect(
        await password.prepare('three\u00A0green\u202Flamps\u3000here'),
        'three green lamps here',
      );
    });

    test('no spaces at the ends, but those between', () async {
      expect(
        await password.prepare('  three green  lamps \u00A0'),
        'three green  lamps',
      );
      expect(await password.prepare('   '), '');
    });

    test('capital letters and signs stay as they are', () async {
      for (final typed in ['Three Green!', 'żółw 🏋️‍♀️ ß ẞ', 'a\tb\u200Dc']) {
        expect(await password.prepare(typed), typed);
      }
    });

    test('long enough: counted as signs', () {
      expect(BackupPassword.isLongEnough('123456789'), isFalse);
      expect(BackupPassword.isLongEnough('1234567890'), isTrue);
      expect(BackupPassword.isLongEnough('🏋🏋🏋🏋🏋'), isFalse);
    });
  });
}
