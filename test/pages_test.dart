// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/features/settings/language_page.dart';
import 'package:jolokilo/features/settings/look_page.dart';
import 'package:jolokilo/features/settings/settings_page.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import 'support/looks.dart';

void main() {
  testLooks('train');
  testLooks('muscles', prepare: (tester) => _tab(tester, 1));
  testLooks('progress', prepare: (tester) => _tab(tester, 2));
  testLooks('more', prepare: (tester) => _tab(tester, 3));
  testLooks('settings', page: () => const SettingsPage());
  testLooks('language', page: () => const LanguagePage());
  testLooks('look', page: () => const LookPage());
}

Future<void> _tab(WidgetTester tester, int index) => tester.tap(
  find
      .descendant(of: find.byType(AppTabBar), matching: find.byType(InkWell))
      .at(index),
);
