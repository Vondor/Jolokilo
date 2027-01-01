// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';

import 'key_store.dart';

/// Android's Keystore locks what is stored with a key it never gives away, not
/// even to this app. The other half is `BackupKeyStore.kt`.
class PhoneKeyStore implements KeyStore {
  /// For the key of the backups.
  const PhoneKeyStore() : _channel = const MethodChannel('jolokilo/backup_key');

  /// For the sign-in to a Nextcloud. What is done here leaves the other alone.
  const PhoneKeyStore.nextcloud()
    : _channel = const MethodChannel('jolokilo/nextcloud_sign_in');

  final MethodChannel _channel;

  @override
  Future<Uint8List?> read() =>
      _ask(() => _channel.invokeMethod<Uint8List>('read'));

  @override
  Future<void> write(Uint8List key) =>
      _ask(() => _channel.invokeMethod<void>('write', {'key': key}));

  @override
  Future<void> clear() => _ask(() => _channel.invokeMethod<void>('clear'));

  @override
  Future<String> composed(String text) => _ask(
    () async =>
        (await _channel.invokeMethod<String>('composed', {'text': text}))!,
  );

  static Future<T> _ask<T>(Future<T> Function() question) async {
    try {
      return await question();
    } on PlatformException catch (error) {
      throw KeyStoreProblem(error.message);
    } on MissingPluginException {
      throw const KeyStoreProblem('No Android');
    }
  }
}
