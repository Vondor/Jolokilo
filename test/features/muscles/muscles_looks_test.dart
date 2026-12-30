// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/features/muscles/muscles_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'sample_split.dart';

const _longFolder = 'Ganzkörpertraining Fitnessstudio Winterhalbjahr';

Future<AppServices> _filled(WidgetTester tester) =>
    openServices(tester, fill: fillSplit);

Future<AppServices> _longNames(WidgetTester tester) => openServices(
  tester,
  fill: (writer) => fillSplit(
    writer,
    folderName: _longFolder,
    plans: {
      for (final (index, MapEntry(key: id, value: (_, sets)))
          in pushPullLegs.entries.indexed)
        id: ('Oberkörperkräftigung mit Schulterdrücken ${index + 1}', sets),
    },
    times: const {'push': 1, 'legs': 3},
  ),
);

Future<void> openMuscles(WidgetTester tester) async {
  await tester.tap(
    find
        .descendant(of: find.byType(AppTabBar), matching: find.byType(InkWell))
        .at(1),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapButton(WidgetTester tester, Finder button) async {
  await openMuscles(tester);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
}

Finder get _change => find.descendant(
  of: find.byType(MusclesPage),
  matching: find.byWidgetPredicate((it) => it is AppButton && !it.wide),
);

Finder get _showExercises => find.descendant(
  of: find.byType(MusclesPage),
  matching: find.byWidgetPredicate((it) => it is AppButton && it.wide),
);

void main() {
  // Pictures 3.1 and 8.3.
  testLooks('muscles', services: _filled, prepare: openMuscles);
  testLooks('muscles_long_names', services: _longNames, prepare: openMuscles);
  // Picture 3.2.
  testLooks(
    'muscles_often',
    services: _filled,
    prepare: (tester) => _tapButton(tester, _change),
  );
  testLooks(
    'muscles_often_long_names',
    services: _longNames,
    prepare: (tester) => _tapButton(tester, _change),
  );

  // Without a picture.
  testLooks(
    'muscles_which_plan',
    services: _filled,
    prepare: (tester) => _tapButton(tester, _showExercises),
  );
  testLooks(
    'muscles_all_trained',
    services: (tester) => openServices(
      tester,
      fill: (writer) async {
        await fillSplit(writer);
        await addPlan(writer, 'gap', 'Rest', {'gap': 21}, position: 4);
      },
    ),
    prepare: openMuscles,
  );
  testLooks(
    'muscles_no_exercises',
    services: (tester) => openServices(
      tester,
      fill: (writer) => fillSplit(writer, plans: const {'push': ('Push', {})}),
    ),
    prepare: openMuscles,
  );
  testLooks(
    'muscles_all_at_zero',
    services: (tester) => openServices(
      tester,
      fill: (writer) => fillSplit(writer, timesOfAll: 0),
    ),
    prepare: openMuscles,
  );
  testLooks(
    'muscles_no_plan',
    services: (tester) => openServices(
      tester,
      fill: (writer) =>
          fillSplit(writer, plans: const {}, folderName: _longFolder),
    ),
    prepare: openMuscles,
  );
  testLooks(
    'muscles_no_folder',
    services: (tester) => openServices(
      tester,
      fill: (writer) => fillSplit(writer, isCurrent: false),
    ),
    prepare: openMuscles,
  );
  testLooks(
    'muscles_nothing_at_all',
    services: (tester) => openServices(tester, fill: fillOnlyBin),
    prepare: openMuscles,
  );
  testLooks(
    'muscles_problem',
    services: (tester) async => noServices(),
    prepare: openMuscles,
  );
}
