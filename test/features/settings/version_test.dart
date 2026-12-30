// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/features/settings/settings_page.dart';
import 'package:jolokilo/platform/version/app_version.dart';

import '../../support/looks.dart';
import '../../support/version.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the name comes exactly as Android says it', () async {
    onVersionAsked(() async => '0.261230.21-test');
    expect(await const AppVersion().name(), '0.261230.21-test');
  });

  for (final (what, answer) in <(String, Future<Object?> Function()?)>[
    ('no Kotlin half', null),
    ('an error', () async => throw PlatformException(code: 'error')),
    ('null', () async => null),
    ('nothing in it', () async => ' '),
  ]) {
    test('$what: no version', () async {
      if (answer != null) onVersionAsked(answer);
      expect(await const AppVersion().name(), isNull);
    });

    testWidgets('$what: no row', (tester) async {
      if (answer != null) onVersionAsked(answer);
      setPhone(tester);
      await startApp(tester);
      await openPage(tester, const SettingsPage());
      expect(find.text('AI'), findsOneWidget);
      expect(find.text('Version'), findsNothing);
    });
  }

  for (final (language, word) in [
    ('en', 'Version'),
    ('de', 'Version'),
    ('pl', 'Wersja'),
  ]) {
    testWidgets('the last row says the version, $language', (tester) async {
      onVersionAsked(() async => '0.261230.21');
      setPhone(tester, language: language);
      final spoken = tester.ensureSemantics();
      await startApp(tester);
      await openPage(tester, const SettingsPage());
      expect(find.bySemanticsLabel('$word\n0.261230.21'), findsOneWidget);
      spoken.dispose();
    });
  }

  testWidgets('nothing moves when Android answers late', (tester) async {
    final answer = Completer<String>();
    onVersionAsked(() => answer.future);
    setPhone(tester);
    await startApp(tester);
    await openPage(tester, const SettingsPage());
    final before = tester.getRect(find.text('AI'));
    expect(find.text('Version'), findsNothing);

    answer.complete('0.261230.21');
    await lookAt(tester);
    expect(find.text('0.261230.21'), findsOneWidget);
    expect(tester.getRect(find.text('AI')), before);
  });

  testWidgets('an answer after the page was closed does no harm', (
    tester,
  ) async {
    final answer = Completer<String>();
    onVersionAsked(() => answer.future);
    await startApp(tester);
    await openPage(tester, const SettingsPage());
    await tester.pageBack();
    await tester.pumpAndSettle();
    answer.complete('0.261230.21');
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsNothing);
  });
}
