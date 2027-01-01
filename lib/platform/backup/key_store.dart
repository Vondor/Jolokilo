// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:typed_data';

/// The phone could not do what was asked, or a key that is stored can't be
/// read any more.
final class KeyStoreProblem implements Exception {
  const KeyStoreProblem([this.detail]);

  /// For the log: the kind of the error, never what was stored.
  final String? detail;

  @override
  String toString() => 'KeyStoreProblem: ${detail ?? ''}';
}

/// Keeps one secret on this phone, such as the key of the backups, where no
/// other app and no copy of the phone's files gives it away.
///
/// Every method throws a [KeyStoreProblem] and nothing else if it fails.
abstract interface class KeyStore {
  /// Null if none is stored. It throws if there is one, but the phone does not
  /// open it: for now or for good, nobody can tell. Nothing is deleted.
  Future<Uint8List?> read();

  /// Takes the place of the one before in one step.
  Future<void> write(Uint8List key);

  Future<void> clear();

  /// The Unicode form NFC of [text], which Dart has no way to make. One keyboard
  /// gives "ü" as one sign and another one as "u" with two dots.
  Future<String> composed(String text);
}

/// Where there is none: nothing is stored, and nothing can be.
final class NoKeyStore implements KeyStore {
  const NoKeyStore();

  @override
  Future<Uint8List?> read() async => null;
  @override
  Future<void> write(Uint8List key) async =>
      throw const KeyStoreProblem('None here');
  @override
  Future<void> clear() async {}
  @override
  Future<String> composed(String text) async =>
      throw const KeyStoreProblem('None here');
}
