// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/backup_folder.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';

import '../data/backup/support.dart';

/// Android's folders and its window to pick one, without Android.
final class FoldersOfTest implements BackupFolder {
  FoldersOfTest() : folders = {'Gym copies': MemoryPlace()}, _user = null;
  FoldersOfTest._(FoldersOfTest this._user) : folders = _user.folders;

  /// Whoever picks for a [visit] is the same user.
  final FoldersOfTest? _user;

  final Map<String, MemoryPlace> folders;

  @override
  late final FoldersOfTest visit = FoldersOfTest._(this);

  /// The one the app has the right to use.
  String? picked;

  /// What the user does in Android's window: picks this one, or goes back if
  /// it is null.
  String? next = 'Gym copies';

  /// Instead of what the user does.
  FolderChoice? answer;

  /// Runs while the window is open.
  Future<void> Function()? whileOpen;

  /// Runs before each file is written.
  Future<void> Function()? whileWriting;

  /// False as after the memory card was taken out.
  var isThere = true;

  int choices = 0;

  MemoryPlace get first => folders['Gym copies']!;

  @override
  Future<FolderChoice> choose() async {
    final user = _user ?? this;
    user.choices++;
    await user.whileOpen?.call();
    if (user.answer case final answer?) return answer;
    if (user.next == null) return FolderChoice.cancelled;
    picked = user.next;
    isThere = true;
    return FolderChoice.chosen;
  }

  @override
  Future<String?> name() async => picked;

  @override
  Future<void> forget() async => picked = null;

  MemoryPlace get _place => isThere && picked != null
      ? folders[picked]!
      : throw const PlaceException(PlaceProblem.gone);

  @override
  Future<List<PlacedFile>> list() async => _place.list();
  @override
  Future<void> write(String name, File from) async {
    await whileWriting?.call();
    return _place.write(name, from);
  }

  @override
  Future<void> read(String name, File to) async => _place.read(name, to);
  @override
  Future<void> delete(String name) async => _place.delete(name);
}

/// Files are read and written outside the made-up time of a widget test.
Future<void> waitUntil(
  WidgetTester tester,
  bool Function() condition, {
  String? reason,
}) async {
  // Each step of the app needs a turn of its own, so many short ones.
  // A busy computer took 19 seconds for one backup, so the limit is far above.
  final waiting = Stopwatch()..start();
  while (!condition() && waiting.elapsed < const Duration(seconds: 60)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1)),
    );
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(condition(), isTrue, reason: reason ?? 'waited 60 seconds');
}

Future<void> waitForText(WidgetTester tester, String text) => waitUntil(
  tester,
  () => find.text(text).evaluate().isNotEmpty,
  reason: 'waited for: $text',
);
