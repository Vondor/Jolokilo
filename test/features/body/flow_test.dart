// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/domain/body/body_measure.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/keyboard.dart';
import '../../support/looks.dart';
import 'samples.dart';

void main() {
  late AppServices services;
  late Clock clock;

  Finder text(String text) => find.byWidgetPredicate(
    (it) => it is Text && it.data?.replaceAll('\u00a0', ' ') == text,
    description: 'text "$text"',
  );

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await lookAt(tester);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  List<String> lines(WidgetTester tester) => [
    for (final it in tester.widgetList<AppRow>(find.byType(AppRow)))
      '${it.title} | ${it.sub}'.replaceAll('\u00a0', ' '),
  ];

  Future<void> open(
    WidgetTester tester, {
    bool filled = true,
    String language = 'en',
  }) async {
    setPhone(tester, language: language);
    (services, clock) = await openBody(tester, filled: filled);
    await startApp(tester, services: services);
    await openBodyTab(tester);
  }

  Finder plus() => find.byTooltip(
    RegExp('Add a measurement|Messwert eintragen|Dodaj pomiar'),
  );

  testWidgets('the very first entry', (tester) async {
    await open(tester, filled: false);
    expect(find.textContaining('Nothing here yet'), findsOneWidget);
    await tap(tester, find.text('Enter your weight'));
    expect(find.text('Measured today'), findsOneWidget);
    // The keyboard is open, and nothing is offered.
    expect(typed(tester), '');
    await tap(tester, find.text('Save'));
    expect(
      find.text(
        'Please enter a number from 20 to 500, such as 80.5. '
        'Nothing is saved yet.',
      ),
      findsOneWidget,
    );
    expect(await stored(services), isEmpty);
    await tap(tester, find.byType(TextField));
    await press(tester, '80.9');
    expect(find.textContaining('Nothing is saved yet'), findsNothing);
    await tap(tester, find.text('Save'));
    expect(lines(tester), ['80.9 kg | Today, 29 Dec']);
    expect(text('Saved: 80.9 kg'), findsOneWidget);
    final entry = await BodyStore(services.database).newest(BodyMeasure.weight);
    expect(entry!.when, clock.now);
  });

  testWidgets('with nothing but an entry the app opens with the tabs', (
    tester,
  ) async {
    setPhone(tester);
    (services, clock) = await openBody(tester, filled: false);
    await services.database.write((writer) => writer.run('DELETE FROM folder'));
    await startApp(tester, services: services);
    expect(find.text('Progress'), findsNothing);
    await BodyStore(services.database).addWeight(80900, when: clock.now);
    await startApp(tester, services: services);
    expect(find.text('Progress'), findsOneWidget);
  });

  testWidgets('the list, the newest first', (tester) async {
    await open(tester);
    expect(lines(tester), [
      '81.35 kg | Monday, 28 Dec',
      '80.95 kg | Monday, 28 Dec',
      '81.2 kg | Monday, 21 Dec',
      '82 kg | Sunday, 6 Dec',
      '84.2 kg | Tuesday, 30 Dec 2025',
    ]);
  });

  testWidgets('the last value is offered, and only "Save" stores it', (
    tester,
  ) async {
    await open(tester);
    final before = await stored(services);
    await tap(tester, plus());
    expect(typed(tester), '81.35');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await stored(services), before);

    // One key replaces the old number, a second tap corrects a digit.
    await tap(tester, plus());
    await press(tester, '80');
    expect(typed(tester), '80');
    await press(tester, ',4');
    await tap(tester, find.text('Save'));
    expect(await stored(services), [(80400, '2026-12-29'), ...before]);
    await tap(tester, find.text('Undo'));
    expect(await stored(services), before);
  });

  for (final (language, save, shown) in [
    ('de', 'Speichern', '81,35'),
    ('pl', 'Zapisz', '81,35'),
    ('en', 'Save', '81.35'),
  ]) {
    testWidgets('comma and point in $language', (tester) async {
      await open(tester, language: language);
      for (final (keys, grams) in [('80,25', 80250), ('79.75', 79750)]) {
        await tap(tester, plus());
        expect(typed(tester), grams == 80250 ? shown : isNotEmpty);
        await press(tester, keys);
        await tap(tester, find.text(save));
        clock.forward(minutes: 1);
        expect((await stored(services)).first.$1, grams);
      }
    });
  }

  testWidgets('a slip is not stored', (tester) async {
    await open(tester);
    final before = await stored(services);
    await tap(tester, plus());
    for (final wrong in ['809', '8.09', '80.9.1', ',', '80,1234']) {
      await press(tester, wrong);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Nothing is saved yet'),
        findsOneWidget,
        reason: wrong,
      );
      expect(await stored(services), before);
      await tap(tester, find.byType(TextField));
      await press(tester, erase * 8);
    }
  });

  testWidgets('another day, but not tomorrow', (tester) async {
    await open(tester);
    await tap(tester, plus());
    await press(tester, '80.4');
    await tap(tester, find.text('Day'));
    final calendar = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(calendar.lastDate, DateTime(2026, 12, 29));
    await tap(tester, find.text('30'));
    await tap(tester, find.text('28'));
    await tap(tester, find.text('OK'));
    expect(find.text('Measured yesterday'), findsOneWidget);
    expect(find.text('Monday, 28 Dec'), findsOneWidget);
    await tap(tester, find.text('Save'));
    expect((await stored(services)).where((it) => it.$1 == 80400), [
      (80400, '2026-12-28'),
    ]);
  });

  testWidgets('correcting keeps the time, "Undo" takes it back', (
    tester,
  ) async {
    await open(tester);
    final before = await stored(services);
    await tap(tester, text('80.95 kg'));
    expect(find.text('Measured yesterday'), findsOneWidget);
    await tap(tester, find.byType(TextField));
    await press(tester, '80.5');
    await tap(tester, find.text('Save change'));
    expect(lines(tester)[1], '80.5 kg | Monday, 28 Dec');
    expect(find.text('Body weight is changed'), findsOneWidget);
    final entry = (await BodyStore(services.database)
        .entries(BodyMeasure.weight))[1];
    expect(entry.when, berlin('2026-12-28T06:30:00'));
    await tap(tester, find.text('Undo'));
    expect(await stored(services), before);
  });

  testWidgets('an entry that is opened again has no old "Undo" on it', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, text('81.35 kg'));
    await tap(tester, find.byType(TextField));
    await press(tester, '80');
    await tap(tester, find.text('Save change'));
    final changed = await stored(services);
    expect(find.text('Undo'), findsOneWidget);
    await tap(tester, text('80 kg'));
    expect(find.text('Undo'), findsNothing);
    // What was stored before is what the next "Undo" brings back.
    await tap(tester, find.byType(TextField));
    await press(tester, '79');
    await tap(tester, find.text('Save change'));
    await tap(tester, find.text('Undo'));
    expect(await stored(services), changed);
  });

  testWidgets('into the bin, back with "Undo" and from the bin', (
    tester,
  ) async {
    await open(tester);
    final before = await stored(services);
    await tap(tester, text('81.2 kg'));
    await tap(tester, find.text('Move to the bin'));
    expect(text('81.2 kg, 21 Dec is in the bin'), findsOneWidget);
    expect(lines(tester), hasLength(4));
    await tap(tester, find.text('Undo'));
    expect(await stored(services), before);

    await tap(tester, text('81.2 kg'));
    await tap(tester, find.text('Move to the bin'));
    await openTab(tester, 3);
    expect(find.text('1 thing'), findsOneWidget);
    await tap(tester, find.text('Bin'));
    expect(text('Body weight 81.2 kg, 21 Dec'), findsOneWidget);
    await tap(tester, find.text('Bring back'));
    expect(await stored(services), before);
  });

  testWidgets('two quick taps on "Save" are one entry', (tester) async {
    await open(tester);
    await tap(tester, plus());
    await press(tester, '80');
    await tester.ensureVisible(find.text('Save'));
    await lookAt(tester);
    final place = tester.getCenter(find.text('Save'));
    await tester.tapAt(place);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(place);
    await lookAt(tester);
    expect(await stored(services), hasLength(6));
    expect(find.text('My body'), findsOneWidget);
  });

  testWidgets('an entry from a wrong clock can be put right', (tester) async {
    await open(tester);
    for (final time in ['2031-05-01T08:00:00', '1912-05-01T08:00:00']) {
      final id = await BodyStore(services.database)
          .addWeight(77000, when: berlin(time));
      await tester.pumpAndSettle();
      await tap(tester, text('77 kg'));
      await tap(tester, find.text('Day'));
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tap(tester, find.text('Cancel'));
      await tap(tester, find.text('Move to the bin'));
      expect(await BodyStore(services.database).read(id), isNull);
    }
  });

  testWidgets('a screen reader hears what each thing is', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    expect(find.byTooltip('Add a measurement'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('My body')),
      isSemantics(isSelected: true, isButton: true, label: 'My body'),
    );
    expect(
      tester.getSemantics(text('81.35 kg')),
      isSemantics(label: '81.35\u00a0kg\nMonday, 28 Dec', hasTapAction: true),
    );
    await tap(tester, plus());
    expect(find.bySemanticsLabel(RegExp('Weight in kg')), findsOneWidget);
    handle.dispose();
  });
}
