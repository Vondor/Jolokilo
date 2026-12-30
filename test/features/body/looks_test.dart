// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/features/body/body_entry_page.dart';
import 'package:jolokilo/features/body/body_part_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:jolokilo/widgets/time_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/keyboard.dart';
import '../../support/looks.dart';
import 'samples.dart';

void main() {
  testLooks(
    'body_data',
    services: (tester) async => (await openBodyOfPicture(tester)).$1,
    prepare: (tester) => openBodyTab(tester),
  );
  testLooks(
    'body_trend',
    services: (tester) async =>
        (await openBodyOfPicture(tester, more: true)).$1,
    prepare: (tester) async {
      await openBodyTab(tester);
      await tester.ensureVisible(find.byType(AppSwitchRow));
      await lookAt(tester);
      await tester.tap(find.byType(AppSwitchRow));
      await lookAt(tester);
      await tester.ensureVisible(find.byType(TimeChart));
    },
  );
  testLooks(
    'body_part',
    page: () => const BodyPartPage('waist'),
    services: (tester) async => (await openBodyOfPicture(tester)).$1,
  );
  testLooks(
    'body_one',
    page: () => const BodyPartPage('upper_arm'),
    services: (tester) async => (await openBodyOfPicture(tester)).$1,
  );
  testLooks(
    'body_weight',
    services: (tester) async => (await openBody(tester)).$1,
    prepare: (tester) => openBodyTab(tester),
  );
  testLooks(
    'body_weight_none',
    services: (tester) async => (await openBody(tester, filled: false)).$1,
    prepare: (tester) async {
      await openBodyTab(tester);
      await tester.ensureVisible(find.byType(AppButton));
    },
  );
  testLooks(
    'body_entry_new',
    page: BodyEntryPage.new,
    services: (tester) async => (await openBody(tester)).$1,
  );
  testLooks(
    'body_entry_wrong',
    page: BodyEntryPage.new,
    services: (tester) async => (await openBody(tester)).$1,
    prepare: (tester) async {
      await press(tester, '809');
      await tester.ensureVisible(find.byType(AppButton).last);
      await lookAt(tester);
      await tester.tap(find.byType(AppButton).last);
    },
  );
  testLooks(
    'body_entry_change',
    services: (tester) async => (await openBody(tester)).$1,
    prepare: (tester) async {
      await openBodyTab(tester);
      // With large text the rows are far down and not built yet.
      while (find.byType(AppRow).evaluate().isEmpty) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.byType(AppRow).first);
      await lookAt(tester);
      await tester.tap(find.byType(AppRow).first);
    },
  );

  Future<void> openCalendar(WidgetTester tester) async {
    final (services, _) = await openBody(tester);
    await startApp(tester, services: services);
    await openPage(tester, const BodyEntryPage());
    await tester.ensureVisible(find.byType(AppRow));
    await lookAt(tester);
    await tester.tap(find.byType(AppRow));
    await lookAt(tester);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  }

  // Not with `testLooks`: days that can't be chosen are pale on purpose, and
  // Flutter's calendar has smaller days than our buttons.
  for (final brightness in Brightness.values) {
    final look = brightness.name;
    testWidgets('the calendar, $look', (tester) async {
      setPhone(tester, brightness: brightness);
      await openCalendar(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          File('test/screens/body_calendar_$look.png').absolute.uri,
        ),
      );
    });
  }
  // The narrowest phones, as the app is there with a large display size.
  const narrow = Size(320, 640);
  testWidgets('the chart and its words on a narrow phone', (tester) async {
    for (final language in languages) {
      for (final scale in [1.0, 2.0]) {
        setPhone(tester, size: narrow, language: language, textScale: scale);
        final (services, _) = await openBodyOfPicture(tester, more: true);
        await startApp(tester, services: services);
        await openBodyTab(tester);
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
      }
    }
  });
  testWidgets('what is wrong is there to its end on a narrow phone', (
    tester,
  ) async {
    for (final language in languages) {
      setPhone(tester, size: narrow, language: language, textScale: 2);
      final (services, _) = await openBody(tester);
      await startApp(tester, services: services);
      await openPage(tester, const BodyEntryPage());
      await press(tester, '809');
      await tester.ensureVisible(find.byType(AppButton).last);
      await lookAt(tester);
      await tester.tap(find.byType(AppButton).last);
      await lookAt(tester);
      expect(find.textContaining('20'), findsOneWidget);
      expectNothingCutOff(tester);
    }
  });
  for (final (language, size) in [
    for (final language in languages) ...[
      (language, smallPhone),
      (language, narrow),
    ],
  ]) {
    testWidgets('the calendar: largest text, ${size.width}, $language', (
      tester,
    ) async {
      setPhone(tester, size: size, language: language, textScale: 2);
      await openCalendar(tester);
      for (final day in [for (var day = 1; day <= 31; day++) '$day']) {
        final number = find.text(day);
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(of: number, matching: find.byType(RichText)),
        );
        expect(
          text.getMaxIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(text.size.width),
          reason: 'cut off: $day',
        );
      }
      if (const bool.fromEnvironment('large')) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            File(
              'build/large/body_calendar_${language}_${size.width.round()}.png',
            ).absolute.uri,
          ),
        );
      }
    });
  }
}
