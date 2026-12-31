// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';
import 'package:jolokilo/features/share/open_page.dart';
import 'package:jolokilo/features/share/share_page.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../../support/services.dart';
import 'support.dart';

void main() {
  Future<AppServices> filled(WidgetTester tester) =>
      openServices(tester, fill: fillWithOwn);
  Future<AppServices> longNames(WidgetTester tester) =>
      openServices(tester, fill: (it) => fillWithOwn(it, longNames: true));
  Future<AppServices> Function(WidgetTester) withFile(
    Uint8List? content, {
    Completer<void>? slow,
    bool filled = true,
  }) =>
      (tester) => openServices(
        tester,
        fill: filled ? fillWithOwn : null,
        sharedFiles: FakeFiles()
          ..slow = slow
          ..files.addAll({'content://a': ?content}),
      );
  Widget opened() => const OpenPage('content://a');

  testLooks(
    'share_plan',
    page: () => const SharePage.plan('push'),
    services: filled,
  );
  testLooks(
    'share_folder',
    page: () => const SharePage.folder('ppl'),
    services: filled,
    prepare: (tester) async {
      await tester.ensureVisible(find.byType(AppSwitchRow));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppSwitchRow));
    },
  );
  testLooks(
    'share_long_names',
    page: () => const SharePage.folder('ppl'),
    services: longNames,
  );
  testLooks('open_plan', page: opened, services: withFile(fileOf(friendsPlan)));
  testLooks(
    'open_folder',
    page: opened,
    services: withFile(fileOf(friendsFolder.withoutWeights()), filled: false),
  );
  testLooks(
    'open_long_names',
    page: opened,
    services: withFile(fileOf(friendsLongNames)),
  );
  testLooks(
    'open_refused',
    page: opened,
    services: withFile(
      Uint8List.fromList('{"format": "jolokilo-export"}'.codeUnits),
    ),
  );
  testLooks(
    'open_reading',
    page: opened,
    services: withFile(null, slow: Completer()),
  );

  // The narrowest phones, as the app is there with a large display size.
  testWidgets('all of it on a narrow phone', (tester) async {
    for (final language in languages) {
      for (final scale in [1.0, 2.0]) {
        for (final (page, file) in [
          (const SharePage.folder('ppl'), null),
          (const SharePage.plan('push'), null),
          (opened(), fileOf(friendsLongNames)),
          (opened(), fileOf(friendsPlan)),
          (opened(), Uint8List.fromList('JOLOKILO-BACKUP 1'.codeUnits)),
          (opened(), null),
        ]) {
          setPhone(
            tester,
            size: const Size(320, 640),
            language: language,
            textScale: scale,
          );
          final services = await openServices(
            tester,
            fill: (it) => fillWithOwn(it, longNames: true),
            sharedFiles: FakeFiles()..files.addAll({'content://a': ?file}),
          );
          await startApp(tester, services: services);
          await openPage(tester, page);
          expectNothingCutOff(tester);
          await expectEverythingInReach(tester);
        }
      }
    }
  });

  testWidgets('a file with as much as it can hold opens at once', (
    tester,
  ) async {
    setPhone(tester);
    final plan = SharedPlan('Push', [
      for (var i = 0; i < 10; i++) friendsPlan.plans.single.exercises.last,
    ]);
    final services = await openServices(
      tester,
      sharedFiles: FakeFiles()
        ..files['content://a'] = fileOf(
          SharedPlans(
            folder: 'All',
            plans: [for (var i = 0; i < 100; i++) plan],
          ),
        ),
    );
    await startApp(tester, services: services);
    await openPage(tester, opened());
    // Only the lines that can be seen are built.
    expect(find.byType(AppRow).evaluate().length, lessThan(40));
    await tester.fling(
      find.byType(Scrollable).last,
      const Offset(0, -600),
      9000,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
