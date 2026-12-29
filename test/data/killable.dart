// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A program in a process of its own that a test can kill.
final class Child {
  Child._(this._process) {
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(lines.add);
    _process.stderr.transform(utf8.decoder).listen(_errors.write);
  }

  static Future<Child> start(
    List<String> arguments, {
    String program = 'test/data/child.dart',
  }) async => Child._(
    await Process.start(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/dart-sdk/bin/dart',
      ['run', program, ...arguments],
    ),
  );

  final Process _process;
  final _errors = StringBuffer();
  final lines = <String>[];

  Future<void> says(String line) async {
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (!lines.contains(line)) {
      if (DateTime.now().isAfter(end)) fail('No "$line": $lines $_errors');
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  /// At once, without a chance to clean up.
  Future<void> kill() async {
    final pid = int.parse(
      lines.firstWhere((line) => line.startsWith('pid ')).substring(4),
    );
    final wasRunning = Process.killPid(pid, ProcessSignal.sigkill);
    await _process.exitCode;
    if (!wasRunning) expect(lines, contains('done'), reason: '$_errors');
  }
}
