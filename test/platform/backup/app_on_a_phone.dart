// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// A small app around the real [BackupFolder], because no page uses it yet.
/// Only for `tools/check_backup_folder.py`, which writes a question as a file
/// into the app's cache and waits for the file with the answer. It is built
/// like the real app, with the same Android part:
///
///     flutter build apk --release -t test/platform/backup/app_on_a_phone.dart
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:jolokilo/platform/backup/backup_folder.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:jolokilo/platform/files/save_window.dart';

Future<void> main() async {
  runApp(const ColoredBox(color: Color(0xFF336699)));
  final cache = (await const SaveWindow().newFile()).parent;
  final question = File('${cache.path}/question.json');
  while (true) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (!question.existsSync()) continue;
    final asked =
        jsonDecode(question.readAsStringSync()) as Map<String, Object?>;
    question.deleteSync();
    // Not waited for: a question can come while Android's window is open.
    unawaited(_answer(cache, asked));
  }
}

Future<void> _answer(Directory cache, Map<String, Object?> asked) async {
  const folder = BackupFolder();
  final name = asked['name'] as String? ?? '';
  final file = File(asked['path'] as String? ?? '');

  // How long nothing else could happen, which is what freezes a screen.
  final clock = Stopwatch()..start();
  var last = 0;
  var longestPause = 0;
  void look([Timer? _]) {
    final now = clock.elapsedMilliseconds;
    if (now - last > longestPause) longestPause = now - last;
    last = now;
  }

  final timer = Timer.periodic(const Duration(milliseconds: 5), look);

  Object? value;
  String? problem;
  String? detail;
  try {
    switch (asked['do']) {
      case 'choose':
        value = (await folder.choose()).name;
      case 'choose twice':
        final both = await Future.wait([folder.choose(), folder.choose()]);
        value = [for (final it in both) it.name];
      case 'name':
        value = await folder.name();
      case 'forget':
        await folder.forget();
      case 'list':
        value = {for (final it in await folder.list()) it.name: it.bytes};
      case 'write':
        await folder.write(name, file);
      case 'read':
        await folder.read(name, file);
      case 'delete':
        await folder.delete(name);
      default:
        problem = 'unknown question';
    }
  } on PlaceException catch (error) {
    problem = error.problem.name;
    detail = error.detail;
  } catch (error) {
    problem = 'something else than a PlaceException';
    detail = '$error';
  }
  look();
  timer.cancel();
  final id = asked['id']! as String;
  File('${cache.path}/$id.part')
    ..writeAsStringSync(
      jsonEncode({
        'value': value,
        'problem': problem,
        'detail': detail,
        'ms': clock.elapsedMilliseconds,
        'longest_pause_ms': longestPause,
      }),
    )
    ..renameSync('${cache.path}/$id.json');
}
