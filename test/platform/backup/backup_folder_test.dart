// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/backup_folder.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';

/// What happens in the folder itself is tested on an emulator, see
/// tools/check_backup_folder.py.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('jolokilo/backup_folder');
  const folder = BackupFolder();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final asked = <MethodCall>[];

  void answer(Future<Object?>? Function(MethodCall call)? handler) {
    asked.clear();
    messenger.setMockMethodCallHandler(
      channel,
      handler == null
          ? null
          : (call) {
              asked.add(call);
              return handler(call);
            },
    );
  }

  tearDown(() => answer(null));

  final everything = <String, Future<Object?> Function()>{
    'choose': folder.choose,
    'name': folder.name,
    'forget': folder.forget,
    'list': folder.list,
    'write': () => folder.write('a', File('/b')),
    'read': () => folder.read('a', File('/b')),
    'delete': () => folder.delete('a'),
  };
  final kotlin = File(
    'android/app/src/main/kotlin/io/github/vondor/jolokilo/BackupFolder.kt',
  ).readAsStringSync();

  Matcher fails(PlaceProblem problem) => throwsA(
    isA<PlaceException>().having((it) => it.problem, 'problem', problem),
  );

  test('both halves use the same words', () async {
    for (final MapEntry(key: method, value: ask) in everything.entries) {
      expect(kotlin, contains('"$method" ->'));
      answer((_) async => method == 'list' ? <Object?>[] : null);
      await ask();
      expect(asked.single.method, method);
    }
    for (final choice in FolderChoice.values) {
      expect(kotlin, contains('"${choice.name}"'));
      answer((_) async => choice.name);
      expect(await folder.choose(), choice);
    }
    for (final problem in PlaceProblem.values) {
      // A folder on the phone needs no network, either the app has the right
      // to it or not, and Android says nothing else about one that is gone.
      expect(
        kotlin.contains('"${problem.name}"'),
        !const {
          PlaceProblem.offline,
          PlaceProblem.refused,
          PlaceProblem.missing,
          PlaceProblem.noFolder,
          PlaceProblem.readOnly,
        }.contains(problem),
        reason: problem.name,
      );
    }
  });

  test('no answer of Android goes to two parts of the app', () {
    // `MainActivity` asks one part after the other whose number it is.
    final codes = [
      for (final it in Directory(
        'android/app/src/main/kotlin',
      ).listSync(recursive: true).whereType<File>())
        for (final found in RegExp(
          r'(?:const val \w+ = |", )(\d{4})\b',
        ).allMatches(it.readAsStringSync()))
          found[1],
    ];
    expect(
      codes,
      containsAll(['2311', '2312', '2513', '2514', '2515', '2521']),
    );
    expect(codes.toSet(), hasLength(codes.length), reason: '$codes');
  });

  test('the folder to look into is another one for Android, too', () async {
    final visit = folder.visit;
    expect(kotlin, contains('call.argument<Boolean>("looks")'));
    answer((call) async => call.method == 'list' ? <Object?>[] : null);
    await visit.name();
    await visit.list();
    await visit.read('a', File('/b'));
    await visit.forget();
    expect(asked.map((it) => (it.arguments as Map)['looks']), [
      for (var i = 0; i < 4; i++) true,
    ]);
    expect((asked[2].arguments as Map)['name'], 'a');
    await folder.read('a', File('/b'));
    expect(asked.last.arguments, {'name': 'a', 'path': '/b'});

    // One of them waiting for its window is no answer for the other.
    final window = Completer<String>();
    answer((_) => window.future);
    final both = [folder.choose(), visit.choose()];
    window.complete('chosen');
    await Future.wait(both);
    expect(asked.map((it) => it.arguments), [
      null,
      {'looks': true},
    ]);
  });

  test('gives the names, sizes and paths on', () async {
    answer(
      (_) async => [
        {'name': 'a.zip', 'bytes': 5},
        {'name': 'b', 'bytes': 1 << 40},
      ],
    );
    expect(await folder.list(), [
      (name: 'a.zip', bytes: 5),
      (name: 'b', bytes: 1 << 40),
    ]);

    answer((_) async => null);
    await folder.write('ä.zip', File('relative'));
    expect(asked.single.arguments, {
      'name': 'ä.zip',
      'path': File('relative').absolute.path,
    });
    await folder.read('ä.zip', File('/to'));
    expect(asked.last.arguments, {'name': 'ä.zip', 'path': '/to'});
    await folder.delete('ä.zip');
    expect(asked.last.arguments, {'name': 'ä.zip'});
    expect(await folder.name(), isNull);
  });

  test('every failure is a PlaceException with the right problem', () async {
    for (final ask in everything.values) {
      for (final problem in PlaceProblem.values) {
        answer((_) => throw PlatformException(code: problem.name));
        await expectLater(ask(), fails(problem));
      }
      answer((_) => throw PlatformException(code: 'error', message: 'new'));
      await expectLater(ask(), fails(PlaceProblem.failed));
      // Not Android, or a part of the app that is not there.
      answer(null);
      await expectLater(ask(), fails(PlaceProblem.failed));
    }
  });

  test('an answer to the window that says nothing is no choice', () async {
    for (final word in [null, 'fine']) {
      answer((_) async => word);
      expect(await folder.choose(), FolderChoice.failed);
    }
  });

  test('a second tap opens no second window', () async {
    final window = Completer<String>();
    answer((_) => window.future);
    final both = [folder.choose(), folder.choose()];
    window.complete('chosen');
    expect(await Future.wait(both), [FolderChoice.chosen, FolderChoice.chosen]);
    expect(asked, hasLength(1));
    await folder.choose();
    expect(asked, hasLength(2));
  });
}
