// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/rest/rest_notice.dart';
import 'package:jolokilo/platform/rest/rest_signal.dart';

/// The names on the channels are those of `RestSignal.kt`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const signal = RestSignal();

  test('asks and tells Android', () async {
    final calls = <String>[];
    for (final name in ['jolokilo/rest', 'jolokilo/rest_questions']) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'permissions' => {
            'notifications': true,
            'canAsk': false,
            'exact': true,
          },
          'notifications' => true,
          'exact' => false,
          _ => null,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    final now = await signal.permissions();
    expect((now.notifications, now.canAsk, now.exact), (true, false, true));
    expect(await signal.askForNotifications(), isTrue);
    expect(await signal.askForExactTime(), isFalse);
    await signal.over();
    await signal.clear();
    expect(calls, ['permissions', 'notifications', 'exact', 'over', 'clear']);
  });

  test('a notice survives as text', () {
    final notice = RestNotice(
      workoutId: 'w',
      setId: 's',
      started: DateTime.utc(2026, 12, 29, 17),
      ends: DateTime.utc(2026, 12, 29, 17, 2),
      vibrates: false,
      language: 'pl',
      words: {for (final it in RestWord.values) it: '${it.name} "ż"'},
      done: const SetToLog('we', 3, weightGrams: 82500, reps: 8),
    );
    final again = RestNotice.parse(notice.text);
    expect(again.text, notice.text);
    expect(again.done!.json, notice.done!.json);
    expect(again.ends, notice.ends);
  });
}
