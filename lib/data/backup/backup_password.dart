// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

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

  /// A new key for the password. It takes a moment, and nothing is stored.
  Future<BackupKey> make(String prepared) =>
      BackupKey.derive(prepared, KeyRecipe.fresh(_cost));

  /// Stores the key for all backups from now on. What counts is what the phone
  /// gives back afterwards, not what it says about storing it. Throws a
  /// [KeyStoreProblem] if that is not [key]; then the one before is put back.
  Future<void> keep(BackupKey key) => _change(
    () => _store.write(key.toStored()),
    until: (now) => now.isSame((isReadable: true, key: key.toStored())),
  );

  /// The same for having none.
  Future<void> remove() => _change(
    _store.clear,
    until: (now) => now.isSame((isReadable: true, key: null)),
  );

  Future<void> _change(
    Future<void> Function() change, {
    required bool Function(StoredKey now) until,
  }) async {
    final before = await stored();
    var problem = const KeyStoreProblem('Not as stored');
    try {
      await change();
    } on KeyStoreProblem catch (error) {
      problem = error;
    }
    final now = await stored();
    if (until(now)) return;
    if (before.isReadable && !now.isSame(before)) {
      try {
        await switch (before.key) {
          null => _store.clear(),
          final key => _store.write(key),
        };
      } on KeyStoreProblem {
        // Whoever asks next finds out what is there.
      }
    }
    throw problem;
  }

  Future<StoredKey> stored() async {
    try {
      return (isReadable: true, key: await _store.read());
    } on KeyStoreProblem {
      return (isReadable: false, key: null);
    }
  }
}

/// What the phone gives back: nothing, a key, or that it can't open what is
/// there.
typedef StoredKey = ({bool isReadable, Uint8List? key});

extension SameKey on StoredKey {
  bool isSame(StoredKey other) =>
      isReadable == other.isReadable && _text == other._text;

  String? get _text => switch (key) {
    null => null,
    final key => base64Encode(key),
  };
}
