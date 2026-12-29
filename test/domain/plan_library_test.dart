// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/plan_library.dart';

PlanLine line(
  String id, {
  String? folder,
  bool archived = false,
  String? lastDone,
  String created = '2024-01-01',
}) => PlanLine(
  Plan(
    id: id,
    folderId: folder,
    name: id,
    position: 0,
    created: DateTime.parse('${created}T12:00:00Z'),
    archived: archived ? DateTime.utc(2026) : null,
  ),
  lastDone: lastDone,
);

List<String> ids(List<PlanLine> lines) => [for (final it in lines) it.plan.id];

void main() {
  test('every plan is in exactly one place, also without its folder', () {
    final library = PlanLibrary(
      folders: const [
        Folder(id: 'a', name: 'A', position: 0),
        Folder(id: 'b', name: 'B', position: 1, isCurrent: true),
      ],
      plans: [
        line('1', folder: 'a'),
        line('2', folder: 'b'),
        line('3'),
        line('4', folder: 'in the bin'),
        line('5', folder: 'a', archived: true),
        line('6', folder: 'in the bin', archived: true),
      ],
    );
    expect(library.current!.id, 'b');
    expect([for (final it in library.others) it.id], ['a']);
    expect(ids(library.plansIn('a')), ['1']);
    expect(ids(library.plansIn('b')), ['2']);
    expect(ids(library.withoutFolder), ['3', '4']);
    expect(ids(library.archive), unorderedEquals(['5', '6']));
    expect(library.archivedFrom('a'), 1);
    expect(library.archivedFrom('b'), 0);
    for (final id in ['1', '2', '3', '4', '5', '6']) {
      expect(library.plan(id)!.plan.id, id);
    }
    expect(library.plan('7'), isNull);
    expect(library.isEmpty, isFalse);
  });

  test('the archive starts with the plan done last', () {
    final library = PlanLibrary(
      folders: const [],
      plans: [
        line('old', archived: true, lastDone: '2019-11-08'),
        line('never done', archived: true, created: '2021-05-05'),
        line('new', archived: true, lastDone: '2026-08-30'),
      ],
    );
    expect(ids(library.archive), ['new', 'never done', 'old']);
    expect(library.oldestYear, 2019);
  });

  test('nothing there', () {
    final library = PlanLibrary(folders: const [], plans: const []);
    expect(library.isEmpty, isTrue);
    expect(library.current, isNull);
    expect(library.oldestYear, isNull);
  });

  test('one place up and down, and not beyond the ends', () {
    const ids = ['a', 'b', 'c'];
    expect(movedOnePlace(ids, 'b', up: true), ['b', 'a', 'c']);
    expect(movedOnePlace(ids, 'b', up: false), ['a', 'c', 'b']);
    expect(movedOnePlace(ids, 'a', up: true), ids);
    expect(movedOnePlace(ids, 'c', up: false), ids);
    expect(movedOnePlace(ids, 'x', up: false), ids);
  });
}
