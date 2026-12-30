// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/body/body_measure.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/support.dart' show berlin;
import '../../support/looks.dart' show lookAt;
import '../../support/services.dart';
import '../../workouts/support.dart' show Clock;

export '../../data/support.dart' show berlin;
export '../../workouts/support.dart' show Clock;

/// Made-up entries, two of them on one day and one from the year before.
/// Tuesday, 29 December 2026, in the evening.
Future<(AppServices, Clock)> openBody(
  WidgetTester tester, {
  bool filled = true,
}) async {
  final clock = Clock(berlin('2026-12-29T17:42:00'));
  // The tabs are there once anything was made.
  final services = await openServices(
    tester,
    now: clock.call,
    fill: (writer) => writer.add(
      Folders.table,
      const Folder(id: 'split', name: 'Split', position: 0, isCurrent: true),
    ),
  );
  final store = BodyStore(services.database);
  for (final (time, grams) in [
    if (filled) ...[
      ('2025-12-30T07:00:00', 84200),
      ('2026-12-06T07:00:00', 82000),
      ('2026-12-21T06:30:00', 81200),
      ('2026-12-28T19:00:00', 81350),
      ('2026-12-28T06:30:00', 80950),
    ],
  ]) {
    await store.addWeight(grams, when: berlin(time));
  }
  return (services, clock);
}

/// The numbers of picture 4.7, and [more] than one week with daily entries.
Future<(AppServices, Clock)> openBodyOfPicture(
  WidgetTester tester, {
  bool more = false,
}) async {
  final (services, clock) = await openBody(tester, filled: false);
  final store = BodyStore(services.database);
  Moment on(int day) => Moment.here(DateTime(2026, 10, 2 + day, 7));
  for (final (day, grams) in [
    (0, 84200), (5, 84000), (9, 84300), (16, 83600), (23, 83400), //
    (28, 83100), (60, 81900), (64, 81700), (71, 81800), (78, 81200),
    if (more) ...[
      (80, 81900), (81, 80900), (82, 81500), (83, 80700), (84, 81300), //
      (85, 81200), (86, 80600), (87, 81400),
    ],
    (88, 80900),
  ]) {
    await store.addWeight(grams, when: on(day));
  }
  await store.add([
    (BodyMeasure.waist.part, 880),
    (BodyMeasure.bodyFat.part, 1960),
  ], when: on(3));
  await store.add([
    (BodyMeasure.waist.part, 860),
    (BodyMeasure.upperArm.part, 380),
    (BodyMeasure.bodyFat.part, 1750),
  ], when: on(80));
  return (services, clock);
}

/// What is stored outside the bin: grams and day, the newest first.
Future<List<(int, String)>> stored(AppServices services) async => [
  for (final it in await BodyStore(
    services.database,
  ).entries(BodyMeasure.weight))
    (it.value, it.when.day),
];

Future<void> openTab(WidgetTester tester, int index) async {
  await tester.tap(
    find
        .descendant(of: find.byType(AppTabBar), matching: find.byType(InkWell))
        .at(index),
  );
  await tester.pumpAndSettle();
}

/// "My body" in the tab "Progress".
Future<void> openBodyTab(WidgetTester tester) async {
  await openTab(tester, 2);
  await lookAt(tester);
  await tester.tap(
    find.textContaining(RegExp('My body|Mein Körper|Moje ciało')).last,
  );
  await lookAt(tester);
}
