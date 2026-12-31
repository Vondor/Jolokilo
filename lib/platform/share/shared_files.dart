// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';

/// Files that go to another app or come from one. The other half is
/// `SharedFiles.kt`.
class SharedFiles {
  const SharedFiles();

  static const _channel = MethodChannel('jolokilo/shared_files');

  /// Opens Android's share window with [content] as a file called [name].
  /// [title] stands above it on older phones. False if that is not possible,
  /// for example without room for the file. What the user then does with it,
  /// Android does not say.
  Future<bool> share(
    Uint8List content, {
    required String name,
    required String title,
  }) async =>
      await _channel.invokeMethod<bool>('share', {
        'content': content,
        'name': name,
        'title': title,
      }) ??
      false;

  /// Calls [onFile] when a file has come; [waiting] then gives it.
  void listen(void Function()? onFile) => _channel.setMethodCallHandler(
    onFile == null
        ? null
        : (call) async {
            if (call.method == 'came') onFile();
          },
  );

  /// The address of the file that came last, only once. Null if there is none.
  Future<String?> waiting() => _channel.invokeMethod<String>('waiting');

  /// What is in the file at [address], but not much more than [most] bytes of
  /// it. Null if it can't be read.
  Future<Uint8List?> read(String address, {required int most}) => _channel
      .invokeMethod<Uint8List>('read', {'address': address, 'most': most});

  /// Opens Android's window for picking a file, which then comes like any
  /// other, see [listen]. False if this Android has no such window.
  Future<bool> pick() async =>
      await _channel.invokeMethod<bool>('pick') ?? false;
}
