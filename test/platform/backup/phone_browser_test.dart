// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/key_store.dart';
import 'package:jolokilo/platform/backup/phone_browser.dart';
import 'package:jolokilo/platform/backup/phone_key_store.dart';

/// What the sign-in to a Nextcloud needs of Android.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const folder = 'android/app/src/main/kotlin/io/github/vondor/jolokilo';
  final asked = <MethodCall>[];

  void answer(String channel, Object? Function(MethodCall call)? how) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          MethodChannel(channel),
          how == null
              ? null
              : (call) async {
                  asked.add(call);
                  return how(call);
                },
        );
  }

  setUp(asked.clear);

  test('the browser gets https and nothing else', () async {
    const browser = PhoneBrowser();
    answer('jolokilo/browser', (_) => true);
    const page = 'https://cloud.example.org/login/v2/flow/abc';
    expect(await browser.open(Uri.parse(page)), isTrue);
    expect(asked.single.method, 'open');
    expect(asked.single.arguments, {'page': page});
    for (final other in ['http://x.example', 'intent://x', 'https:///x', '']) {
      expect(await browser.open(Uri.parse(other)), isFalse, reason: other);
    }
    expect(asked, hasLength(1));

    answer('jolokilo/browser', (_) => false);
    expect(await browser.open(Uri.parse(page)), isFalse);
    answer('jolokilo/browser', (_) => throw PlatformException(code: 'x'));
    expect(await browser.open(Uri.parse(page)), isFalse);
    answer('jolokilo/browser', null);
    expect(await browser.open(Uri.parse(page)), isFalse);

    final kotlin = File('$folder/PhoneBrowser.kt').readAsStringSync();
    for (final word in ['"jolokilo/browser"', '"open" ->', '"page"']) {
      expect(kotlin, contains(word));
    }
  });

  test('the sign-in has a store of its own beside that of the key', () async {
    final kotlin = File('$folder/BackupKeyStore.kt').readAsStringSync();
    for (final (KeyStore store, name) in [
      (const PhoneKeyStore(), 'backup_key'),
      (const PhoneKeyStore.nextcloud(), 'nextcloud_sign_in'),
    ]) {
      answer('jolokilo/$name', (_) => Uint8List.fromList([1]));
      expect(await store.read(), [1]);
      answer('jolokilo/$name', null);
      await expectLater(store.read(), throwsA(isA<KeyStoreProblem>()));
      expect(kotlin, contains('"$name"'));
    }
    expect(asked, hasLength(2));
  });
}
