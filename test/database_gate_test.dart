// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/database_gate.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_problem.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'data/support.dart';

void main() {
  const shown = {
    DatabaseProblemKind.newer,
    DatabaseProblemKind.phoneFull,
    DatabaseProblemKind.copyFailed,
    DatabaseProblemKind.updateFailed,
    DatabaseProblemKind.damaged,
  };

  Future<void> showProblem(
    WidgetTester tester,
    DatabaseProblemKind kind, {
    String language = 'en',
  }) async {
    tester.platformDispatcher.localesTestValue = [Locale(language)];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      DatabaseGate(
        key: UniqueKey(),
        open: () async => throw DatabaseProblem(kind, 'secret'),
        app: (_) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('every problem has its own words in every language', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      final pages = <String>{};
      for (final kind in shown) {
        await showProblem(tester, kind, language: locale.languageCode);
        pages.add(
          [
            for (final text in tester.widgetList<Text>(find.byType(Text)))
              text.data,
          ].join('\n'),
        );
        expect(find.textContaining('secret'), findsNothing);
      }
      expect(pages, hasLength(shown.length), reason: '$locale');
    }
  });

  testWidgets('readable in light and dark, large and small, and tappable', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 2.0]) {
        for (final language in ['de', 'pl']) {
          tester.platformDispatcher
            ..platformBrightnessTestValue = brightness
            ..textScaleFactorTestValue = scale;
          await showProblem(
            tester,
            DatabaseProblemKind.damaged,
            language: language,
          );
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await tester.ensureVisible(find.byType(FilledButton));
          await tester.pumpAndSettle();
          expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    }
    handle.dispose();
  });

  testWidgets('trying again opens the app', (tester) async {
    final folder = Directory.systemTemp.createTempSync('jolokilo');
    addTearDown(() => folder.deleteSync(recursive: true));
    final database = (await tester.runAsync(openerFor(folder).open))!;
    var tries = 0;
    JolokiloDatabase? given;
    await tester.pumpWidget(
      DatabaseGate(
        open: () async => ++tries == 1
            ? throw const DatabaseProblem(DatabaseProblemKind.phoneFull)
            : database,
        app: (database) {
          given = database;
          return const SizedBox(key: Key('app'));
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(tries, 2);
    expect(find.byKey(const Key('app')), findsOneWidget);
    expect(given, same(database));
    await tester.runAsync(database.close);
  });
}
