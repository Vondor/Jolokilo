// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/next_plan.dart';
import 'package:jolokilo/domain/plans/plan_library.dart';

/// "The next workout" in `docs/WORKOUT_RULES.md`.
void main() {
  PlanLine line(
    String id, {
    String? folder = 'split',
    int position = 0,
    int exercises = 1,
    int created = 1,
    bool archived = false,
  }) => PlanLine(
    Plan(
      id: id,
      folderId: folder,
      name: id,
      position: position,
      created: DateTime.utc(2026, 10, created),
      archived: archived ? DateTime.utc(2026, 12) : null,
    ),
    exercises: exercises,
  );

  final push = line('push');
  final pull = line('pull', position: 1);
  final legs = line('legs', position: 2);

  PlanLibrary library(List<PlanLine> plans, {String? current = 'split'}) =>
      PlanLibrary(
        folders: [
          for (final (index, id) in ['split', 'winter'].indexed)
            Folder(id: id, name: id, position: index, isCurrent: id == current),
        ],
        plans: plans,
      );

  /// One workout on this day of December.
  PlanTrained on(int day, PlanLine line) => PlanTrained(
    planId: line.plan.id,
    folderId: line.plan.folderId,
    position: line.plan.position,
    started: DateTime.utc(2026, 12, day, 17),
    day: '2026-12-$day',
  );

  String? next(PlanLibrary library, [List<PlanTrained> trained = const []]) =>
      NextPlan.of(library, trained)?.plan.plan.id;

  final split = library([push, pull, legs]);

  test('never trained: the first one, the others in their order', () {
    final answer = NextPlan.of(split, const [])!;
    expect(answer.plan, push);
    expect(answer.others, [pull, legs]);
  });

  test('after the last one trained, and from the end to the start', () {
    expect(next(split, [on(20, push)]), 'pull');
    expect(next(split, [on(20, push), on(22, pull)]), 'legs');
    expect(next(split, [on(20, push), on(22, pull), on(24, legs)]), 'push');
  });

  test('a skipped plan is not made up for', () {
    // Push, then Legs: Pull was left out.
    expect(next(split, [on(20, push), on(22, legs)]), 'push');
  });

  test('a repeated plan goes on from there', () {
    // Pull, Push, Push again: only the newest counts.
    expect(next(split, [on(20, pull), on(24, push)]), 'pull');
  });

  test('a plan of another folder changes nothing', () {
    final winter = line('winter 1', folder: 'winter');
    final loose = line('loose', folder: null);
    final both = library([push, pull, legs, winter, loose]);
    expect(next(both, [on(20, push), on(24, winter), on(25, loose)]), 'pull');
    expect(next(both, [on(24, winter)]), 'push');
  });

  test('the order of the folder counts, also after it was changed', () {
    final changed = library([
      line('legs'),
      line('push', position: 1),
      line('pull', position: 2),
    ]);
    expect(next(changed, [on(24, line('legs'))]), 'push');
  });

  test('a last plan in the archive or the bin still has its place', () {
    final archived = line('pull', position: 1, archived: true);
    expect(next(library([push, archived, legs]), [on(24, pull)]), 'legs');
    expect(next(library([push, legs]), [on(24, pull)]), 'legs');
    expect(next(library([push, pull]), [on(24, legs)]), 'push');
  });

  test('a plan that moved to another folder no longer counts here', () {
    final moved = line('pull', folder: 'winter', position: 1);
    final trained = [on(20, push), on(24, moved)];
    expect(next(library([push, legs, moved]), trained), 'legs');
  });

  test('a plan without exercises only comes if there is no other', () {
    final empty = line('pull', position: 1, exercises: 0);
    final answer = NextPlan.of(library([push, empty, legs]), [on(24, push)])!;
    expect(answer.plan, legs);
    expect(answer.others, [push, empty]);
    expect(next(library([empty])), 'pull');
  });

  test('one plan comes again and again', () {
    expect(next(library([push]), [on(24, push)]), 'push');
  });

  test('without a current folder: the newest plan and those beside it', () {
    final old = line('old', folder: null, created: 2);
    final a = line('a', folder: 'winter', created: 9);
    final b = line('b', folder: 'winter', position: 1, created: 5);
    final answer = NextPlan.of(library([old, a, b], current: null), [
      on(24, a),
    ])!;
    expect(answer.plan, a);
    expect(answer.others, [b]);
  });

  test('nothing to offer', () {
    expect(next(library([])), isNull);
    expect(next(library([line('a', folder: 'winter')])), isNull);
    expect(next(library([line('a', archived: true)], current: null)), isNull);
  });
}
