// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:material_ui/material_ui.dart';

import 'support/looks.dart';
import 'support/services.dart';

void main() {
  testWidgets('every page opens and gets what it was given', (tester) async {
    setPhone(tester);
    await startApp(tester, services: await openServices(tester));
    for (final route in AppRoute.values) {
      final tabs = tester.element(
        find.byType(Scaffold, skipOffstage: false).first,
      );
      final answer = route.open<String>(tabs, argument: 'an-id');
      await tester.pumpAndSettle();
      final page = tester.element(find.byType(Scaffold).last);
      expect(ModalRoute.of(page)!.settings.name, route.name);
      expect(AppRoute.argumentOf<String>(page), 'an-id');
      Navigator.pop(page, 'answer');
      await tester.pumpAndSettle();
      expect(await answer, 'answer');
    }
  });
}
