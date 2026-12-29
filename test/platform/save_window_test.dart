// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/files/save_window.dart';

void main() {
  const channel = MethodChannel('jolokilo/save_window');
  late Directory folder;
  MethodCall? asked;
  Object? answer;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          asked = call;
          return call.method == 'newFile' ? '${folder.path}/file' : answer;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    folder.deleteSync(recursive: true);
  });

  test('a file left from last time is not used again', () async {
    File('${folder.path}/file').writeAsStringSync('old');
    expect((await const SaveWindow().newFile()).existsSync(), isFalse);
  });

  Future<SaveResult> save() async {
    final file = await const SaveWindow().newFile();
    file.writeAsStringSync('12345');
    return const SaveWindow().save(
      file,
      name: 'a.json',
      mimeType: 'application/json',
    );
  }

  test('hands over name, kind and size, and gives the answer back', () async {
    answer = {'outcome': 'full', 'name': 'a (1).json', 'isLeftBehind': true};
    final result = await save();
    expect(asked!.method, 'save');
    expect(asked!.arguments, {
      'name': 'a.json',
      'mimeType': 'application/json',
      'size': 5,
    });
    expect(result.outcome, SaveOutcome.full);
    expect(result.name, 'a (1).json');
    expect(result.isLeftBehind, isTrue);
  });

  test('both halves use the same words', () async {
    final kotlin = File(
      'android/app/src/main/kotlin/io/github/vondor/jolokilo/SaveWindow.kt',
    ).readAsStringSync();
    for (final outcome in SaveOutcome.values) {
      expect(kotlin, contains('"${outcome.name}"'));
      answer = {'outcome': outcome.name};
      final result = await save();
      expect(result.outcome, outcome);
      expect(result.isLeftBehind, isFalse);
    }
  });

  test('what became of an older file, in the same words', () async {
    final kotlin = File(
      'android/app/src/main/kotlin/io/github/vondor/jolokilo/SaveWindow.kt',
    ).readAsStringSync();
    for (final older in [null, ...OlderFile.values]) {
      if (older != null) expect(kotlin, contains('"${older.name}"'));
      answer = {'outcome': 'failed', 'olderFile': older?.name};
      expect((await save()).olderFile, older);
    }
  });

  test('an answer that says nothing is never a success', () async {
    for (answer in [
      null,
      <String, Object?>{},
      {'outcome': 'fine'},
    ]) {
      await expectLater(save(), throwsA(anything));
    }
  });
}
