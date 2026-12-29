// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/settings.dart';
import 'package:jolokilo/app/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'support/looks.dart';

class _FullPhone extends MemorySettingsStore {
  @override
  Future<void> write(String name, String value) async =>
      throw Exception('no room');
}

void main() {
  /// From the start of the app to a row in the settings, as a user goes.
  Future<void> openRow(WidgetTester tester, String row) async {
    for (final text in ['More', 'Settings', row]) {
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('a language is seen at once and at the next start', (
    tester,
  ) async {
    setPhone(tester);
    final store = MemorySettingsStore();
    await startApp(tester, store: store);
    await openRow(tester, 'Language');
    await tester.tap(find.text('Polski'));
    await tester.pumpAndSettle();
    expect(find.text('Język'), findsOneWidget);

    await startApp(tester, store: store);
    expect(find.text('Trening'), findsWidgets);
  });

  testWidgets('each language can be chosen and left again', (tester) async {
    setPhone(tester, language: 'de');
    final settings = await startApp(tester);
    for (final (language, title) in [
      (AppLanguage.english, 'Train'),
      (AppLanguage.polish, 'Trening'),
      (AppLanguage.german, 'Training'),
      (AppLanguage.polish, 'Trening'),
      (AppLanguage.phone, 'Training'),
    ]) {
      await settings.setLanguage(language);
      await tester.pumpAndSettle();
      expect(find.text(title), findsNWidgets(2), reason: '$language');
    }
  });

  testWidgets('follows the phone, and English for any other language', (
    tester,
  ) async {
    for (final (language, title) in [
      ('de', 'Training'),
      ('pl', 'Trening'),
      ('en', 'Train'),
      ('fr', 'Train'),
    ]) {
      setPhone(tester, language: language);
      await startApp(tester);
      expect(find.text(title), findsNWidgets(2), reason: language);
    }
  });

  testWidgets('a look is seen at once, at the next start, and is stronger '
      'than the phone', (tester) async {
    setPhone(tester);
    final store = MemorySettingsStore();
    await startApp(tester, store: store);
    await openRow(tester, 'Look');
    expect(pageColour(tester), AppColors.light.background);

    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(pageColour(tester), AppColors.dark.background);

    await startApp(tester, store: store);
    expect(pageColour(tester), AppColors.dark.background);

    await openRow(tester, 'Look');
    await tester.tap(find.text('Light'));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(pageColour(tester), AppColors.light.background);

    await tester.tap(find.text('Same as the phone'));
    await tester.pumpAndSettle();
    expect(pageColour(tester), AppColors.dark.background);
  });

  testWidgets('says so when a choice cannot be saved, and still follows it', (
    tester,
  ) async {
    setPhone(tester);
    await startApp(tester, store: _FullPhone());
    await openRow(tester, 'Look');
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(pageColour(tester), AppColors.dark.background);
    expect(find.textContaining('could not be saved'), findsOneWidget);
  });

  test('a stored value nobody knows means: same as the phone', () async {
    final store = MemorySettingsStore()
      ..values.addAll({'language': 'klingon', 'look': 'pink'});
    final settings = await AppSettings.load(store);
    expect(settings.language, AppLanguage.phone);
    expect(settings.look, AppLook.phone);
  });

  testWidgets('back goes to the first tab before it leaves the app', (
    tester,
  ) async {
    setPhone(tester);
    await startApp(tester);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Train'), findsNWidgets(2));
  });
}
