// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Kills the app in the middle of a workout, and logs from two sides at once.
@TestOn('linux')
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/workout/times.dart';

import '../data/killable.dart';
import '../data/support.dart';
import 'support.dart';

void main() {
  late Directory folder;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    final database = await openerFor(folder).open();
    await addPlans(database);
    await WorkoutService(database).begin('push');
    await database.close();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<Child> start(String what, [String from = 'app']) => Child.start([
    what,
    folder.path,
    from,
  ], program: 'test/workouts/child.dart');

  test('killed at any moment: the workout goes on with every set', () async {
    final random = Random(5);
    var stored = 0;
    for (var attempt = 0; attempt < 4; attempt++) {
      final child = await start('train on and on');
      await child.says('stored ${stored + 1}');
      await Future<void>.delayed(
        Duration(microseconds: random.nextInt(150000)),
      );
      await child.kill();

      final database = await openerFor(folder).open();
      final view = (await WorkoutService(database).running())!;
      final bench = view.exercises.first;
      final said = child.lines.where((it) => it.startsWith('stored')).length;
      expect(bench.sets.length, greaterThanOrEqualTo(stored + said));
      stored = bench.sets.length;
      for (final (index, it) in bench.sets.indexed) {
        expect(it.set.position, index + 1);
        expect(it.set.done.reps, index + 1);
        expect(it.set.note, 'set ${index + 1}');
      }
      // The same set, the same rest.
      expect(view.open, same(bench));
      expect(bench.next.place, stored + 1);
      final last = bench.sets.last.set;
      expect(view.rest!.setId, last.id);
      expect(view.rest!.started, last.logged.utc);
      expect(view.rest!.length, const Duration(minutes: 2));
      await database.close();
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('app and notification log the same sets: each is there once', () async {
    final children = [
      await start('log the same sets'),
      await start('log the same sets', 'notification'),
    ];
    var stored = 0;
    for (final child in children) {
      await child.says('done');
      final line = child.lines.firstWhere((it) => it.startsWith('stored '));
      stored += int.parse(line.substring(7));
    }
    expect(stored, 40);
    final database = await openerFor(folder).open();
    final view = (await WorkoutService(database).running())!;
    expect(
      [for (final it in view.exercises.first.sets) it.set.position],
      [for (var place = 1; place <= 40; place++) place],
    );
    await database.close();
  }, timeout: const Timeout(Duration(minutes: 2)));
}
