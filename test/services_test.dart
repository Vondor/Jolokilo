// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:material_ui/material_ui.dart';

import 'support/looks.dart';
import 'support/services.dart';

/// Reads and writes as the real pages will: the names come from the list, the
/// rest from the database, and it reads again after every change.
class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late final AppServices _services = context.services;
  late final StreamSubscription<void> _changes;
  var _text = '';

  @override
  void initState() {
    super.initState();
    _changes = _services.database.changes.listen((_) => unawaited(_read()));
    unawaited(_read());
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  Future<void> _read() async {
    final folders = await _services.database.read.all(Folders.table);
    final squat = (await _services.database.read.one(
      Exercises.table,
      'squat',
    ))!;
    final list = await _services.exerciseList;
    if (!mounted) return;
    setState(
      () => _text =
          '${folders.single.name}: ${list.byKey[squat.id]!.nameIn('de')}',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => _services.database.write(
        (writer) =>
            writer.change(Folders.table, 'f1', [Folders.name('Winter')]),
      ),
      child: Text(_text),
    ),
  );
}

void main() {
  testWidgets('a page reads, writes and shows what is stored', (tester) async {
    setPhone(tester);
    final services = await openServices(
      tester,
      fill: (writer) => writer.add(
        Folders.table,
        const Folder(id: 'f1', name: 'Summer', position: 0),
      ),
    );
    await startApp(tester, services: services);
    await openPage(tester, const _Page());
    expect(find.text('Summer: Kniebeuge'), findsOneWidget);

    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(find.text('Winter: Kniebeuge'), findsOneWidget);
  });

  test('the list is read once, and only when somebody asks', () async {
    var reads = 0;
    final services = AppServices(
      database: noServices().database,
      loadExerciseList: () async {
        reads++;
        return '{"exercises": []}';
      },
    );
    expect(reads, 0);
    final list = await services.exerciseList;
    expect(list, isA<ExerciseList>());
    expect(await services.exerciseList, same(list));
    expect(reads, 1);
  });
}
