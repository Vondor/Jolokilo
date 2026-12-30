// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers in the place of Android until the test ends. The names of the channel
/// and of the call are those of `AppVersion.kt`.
void onVersionAsked(Future<Object?> Function() answer) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('jolokilo/version');
  messenger.setMockMethodCallHandler(channel, (call) async {
    expect(call.method, 'name');
    return answer();
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}
