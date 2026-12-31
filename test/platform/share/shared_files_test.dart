// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/share/shared_files.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('jolokilo/shared_files');
  const files = SharedFiles();
  final phone =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  MethodCall? asked;
  Object? answer;

  setUp(
    () => phone.setMockMethodCallHandler(channel, (call) async {
      asked = call;
      return answer;
    }),
  );
  tearDown(() => phone.setMockMethodCallHandler(channel, null));

  test('hands over what Android needs and gives its answer', () async {
    final content = Uint8List.fromList([1, 2]);
    answer = true;
    expect(await files.share(content, name: 'a', title: 'b'), isTrue);
    expect(asked!.method, 'share');
    expect(asked!.arguments, {'content': content, 'name': 'a', 'title': 'b'});
    expect(await files.pick(), isTrue);
    expect(asked!.method, 'pick');

    answer = content;
    expect(await files.read('content://x/1', most: 5), content);
    expect(asked!.method, 'read');
    expect(asked!.arguments, {'address': 'content://x/1', 'most': 5});

    answer = null;
    expect(await files.share(content, name: 'a', title: 'b'), isFalse);
    expect(await files.pick(), isFalse);
    expect(await files.read('content://x/1', most: 5), isNull);
    expect(await files.waiting(), isNull);
  });

  test('hears that a file has come until it stops listening', () async {
    var came = 0;
    Future<void> say(String method) => phone.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method)),
      (_) {},
    );
    files.listen(() => came++);
    await say('came');
    await say('something else');
    expect(came, 1);
    files.listen(null);
    await say('came');
    expect(came, 1);
  });
}
