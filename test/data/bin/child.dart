// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Empties the bin in a process of its own, which `bin_killed_test.dart`
/// kills: `dart run test/data/bin/child.dart <folder>`.
library;

import 'dart:io';

import 'package:jolokilo/data/bin/bin_store.dart';

import '../support.dart';

Future<void> main(List<String> arguments) async {
  _say('pid $pid');
  final bin = BinStore(await openerFor(Directory(arguments[0])).open());
  final asked = await bin.read();
  _say('erasing');
  final time = Stopwatch()..start();
  await bin.empty(asked);
  _say('erased in ${time.elapsedMicroseconds}');
  _say('done');
  exit(0);
}

// ignore: avoid_print
void _say(String text) => print(text);
