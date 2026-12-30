// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Makes backups and restores one, again and again, until
/// `backup_killed_test.dart` kills it:
/// `dart run test/data/backup/child.dart <folder of the app> <place>`.
library;

import 'dart:io';

import '../support.dart';
import 'support.dart';

Future<void> main(List<String> arguments) async {
  _say('pid $pid');
  final folder = Directory(arguments[0]);
  final place = FolderPlace(Directory(arguments[1]));
  while (true) {
    final database = await openerFor(folder).open();
    _say('open');
    final backups = backupsOf(folder, database);
    final run = await backups.backUp(place, placeName: 'folder');
    if (run.failure != null) throw StateError(run.failure!);
    final found = await backups.list(place);
    final ready = await backups.prepare(place, found.first.name);
    _say('prepared');
    await backups.restore(ready);
    _say('restored');
  }
}

// ignore: avoid_print
void _say(String text) => print(text);
