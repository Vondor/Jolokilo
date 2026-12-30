// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/features/settings/language_page.dart';
import 'package:jolokilo/features/settings/look_page.dart';
import 'package:jolokilo/features/settings/settings_page.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import 'support/looks.dart';
import 'support/services.dart';
import 'support/version.dart';

void main() {
  testLooks('more', prepare: (tester) => _tab(tester, 3));
  testLooks(
    'settings',
    services: (tester) async {
      onVersionAsked(() async => '0.261230.21-test');
      return noServices();
    },
    page: () => const SettingsPage(),
  );
  testLooks('language', page: () => const LanguagePage());
  testLooks('look', page: () => const LookPage());
}

Future<void> _tab(WidgetTester tester, int index) => tester.tap(
  find
      .descendant(of: find.byType(AppTabBar), matching: find.byType(InkWell))
      .at(index),
);
