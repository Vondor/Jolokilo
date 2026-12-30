// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/settings.dart';
import 'package:jolokilo/features/ai/ai_page.dart';
import 'package:jolokilo/features/ai/ask_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';

/// The narrowest phones, as the app is there with a large display size.
const _narrow = Size(320, 640);

Future<void> _allow(WidgetTester tester, Set<AiPart> sees) =>
    tester.element(find.byType(Scaffold).last).settings.setAi(sees);

Widget _ask() => AskPage(onAsk: (_) {});

Future<void> _missing(WidgetTester tester) async {
  await _allow(tester, {});
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byType(AppButton).first);
  await lookAt(tester);
  await tester.tap(find.byType(AppButton).first);
}

Future<void> _typed(WidgetTester tester) async {
  await _allow(tester, {AiPart.plans, AiPart.workouts});
  await tester.enterText(find.byType(TextField), 'Squat 2 × 5 or 3 × 8?');
}

void main() {
  final states =
      <String, (Widget Function(), Future<void> Function(WidgetTester)?)>{
        'ai_off': (AiPage.new, null),
        'ai_on': (
          AiPage.new,
          (tester) => _allow(tester, {AiPart.plans, AiPart.workouts}),
        ),
        'ai_ask': (
          _ask,
          (tester) => _allow(tester, {AiPart.plans, AiPart.workouts}),
        ),
        'ai_ask_own': (_ask, _typed),
        'ai_ask_missing': (_ask, _missing),
      };
  for (final MapEntry(key: name, value: (page, prepare)) in states.entries) {
    testLooks(name, page: page, prepare: prepare);
    for (final language in languages) {
      testWidgets('$name: largest text, 320 px wide, $language', (
        tester,
      ) async {
        setPhone(tester, size: _narrow, language: language, textScale: 2);
        await startApp(tester);
        await openPage(tester, page());
        await prepare?.call(tester);
        await lookAt(tester);
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
      });
    }
  }
}
