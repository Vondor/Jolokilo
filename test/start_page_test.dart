// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/app.dart';
import 'package:jolokilo/app/theme.dart';
import 'package:material_ui/material_ui.dart';

const _texts = {
  'en': 'This app is still being built. There is nothing to do here yet.',
  'de': 'Diese App wird noch gebaut. Hier gibt es noch nichts zu tun.',
  'pl': 'Ta aplikacja dopiero powstaje. Na razie nie ma tu nic do zrobienia.',
};

void main() {
  Future<void> start(WidgetTester tester, String language) async {
    tester.platformDispatcher.localesTestValue = [Locale(language)];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(const JolokiloApp());
    await tester.pumpAndSettle();
  }

  for (final MapEntry(key: language, value: text) in _texts.entries) {
    testWidgets('speaks $language like the phone', (tester) async {
      await start(tester, language);
      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('speaks English on a phone in another language', (tester) async {
    await start(tester, 'fr');
    expect(find.text(_texts['en']!), findsOneWidget);
  });

  testWidgets('switches between light and dark with the phone', (tester) async {
    Color background() =>
        Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor;

    await start(tester, 'en');
    expect(background(), AppTheme.light.scaffoldBackgroundColor);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(background(), AppTheme.dark.scaffoldBackgroundColor);
    expect(background(), isNot(AppTheme.light.scaffoldBackgroundColor));
  });

  testWidgets('text is readable in light and dark', (tester) async {
    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await start(tester, 'en');
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }
  });
}
