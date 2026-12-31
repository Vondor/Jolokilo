// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../platform/backup/key_store.dart';
import 'backup_lock.dart';

enum BackupPasswordState {
  off,
  on,

  /// There was one, but this phone can't use its key any more. Then no backup
  /// is made until the user sets one again or says that there is to be none.
  gone,
}

/// A backup that has to be locked, but the key can't be used any more.
final class BackupPasswordGone implements Exception {
  const BackupPasswordGone();
}

/// The password for the backups of this phone. It is never stored, only the key
/// made out of it, see [KeyStore].
final class BackupPassword {
  const BackupPassword({required this._store, this._cost = usualKeyCost});

  /// Whoever has a file can try passwords for as long as they like, without the
  /// phone. Ten signs that are no single word take far longer than a life.
  static const shortest = 10;

  final KeyStore _store;
  final KeyCost _cost;

  static final _strangeSpaces = RegExp(
    '[\u00A0\u1680\u2000-\u200A\u202F\u205F\u3000]',
  );
  static final _outerSpaces = RegExp(r'^ +| +$');

  /// What really counts as the password: the same for the same signs, whatever
  /// keyboard they come from.
  ///
  /// As RFC 8265 has it for passwords ("OpaqueString"): every kind of space is a
  /// usual one, then the Unicode form NFC. Beside that, spaces at the start and
  /// the end are left out: keyboards add them by themselves, and nobody sees
  /// them.
  Future<String> prepare(String typed) async =>
      (await _store.composed(typed.replaceAll(_strangeSpaces, ' ')))
          .replaceAll(_outerSpaces, '');

  static bool isLongEnough(String prepared) =>
      prepared.runes.length >= shortest;

  /// Null if there is none. Throws a [BackupPasswordGone] if it can't be used.
  Future<BackupKey?> key() async {
    try {
      final stored = await _store.read();
      return stored == null ? null : BackupKey.fromStored(stored);
    } catch (_) {
      // Whatever it says: it is there, and it is of no use.
      throw const BackupPasswordGone();
    }
  }

  /// Makes the key for all backups from now on. It is read back once, so that
  /// "done" is true. Throws a [KeyStoreProblem]; then all is as it was.
  Future<void> set(String prepared) async =>
      keep(await BackupKey.derive(prepared, KeyRecipe.fresh(_cost)));

  Future<void> keep(BackupKey key) async {
    await _store.write(key.toStored());
    if (!key.isSame(await _keyBack())) {
      throw const KeyStoreProblem('Not as stored');
    }
  }

  Future<BackupKey> _keyBack() async {
    try {
      return (await key())!;
    } catch (_) {
      throw const KeyStoreProblem('Can not be read back');
    }
  }

  Future<void> remove() => _store.clear();
}
