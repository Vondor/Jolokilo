// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/domain/body/body_measure.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:jolokilo/widgets/app_text_field.dart';
import 'package:jolokilo/widgets/time_chart.dart';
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

  /// Not the large number above the chart.
  Finder entry(String value) =>
      find.descendant(of: find.byType(AppRow), matching: text(value));

  Future<void> open(
    WidgetTester tester, {
    bool filled = true,
    String language = 'en',
  }) async {
    // Rows below the lower edge are not built.
    setPhone(tester, language: language, size: const Size(390, 1600));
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
    await tap(tester, find.text('Add a measurement'));
    expect(find.text('Measured today'), findsOneWidget);
    // The keyboard is open, and nothing is offered.
    expect(typed(tester), '');
    await tap(tester, find.text('Save'));
    expect(
      find.text('Please enter at least one number. Nothing is saved yet.'),
      findsOneWidget,
    );
    await press(tester, '8');
    await tap(tester, find.text('Save'));
    expect(
      find.text(
        'Please enter a number from 20 to 500, such as 80.5. '
        'Nothing is saved yet.',
      ),
      findsOneWidget,
    );
    expect(await stored(services), isEmpty);
    // The keyboard is back in the field that is wrong.
    await press(tester, '${erase}80.9');
    expect(find.textContaining('Nothing is saved yet'), findsNothing);
    await tap(tester, find.text('Save'));
    expect(lines(tester), ['80.9 kg | Today, 29 Dec']);
    expect(text('Saved: 80.9 kg'), findsOneWidget);
    final entries = await BodyStore(services.database)
        .entries(BodyMeasure.weight);
    expect(entries.single.when, clock.now);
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

  testWidgets('the last value is shown and never stored by itself', (
    tester,
  ) async {
    await open(tester);
    final before = await stored(services);
    await tap(tester, plus());
    expect(typed(tester), '');
    expect(find.text('last time 81.35'), findsOneWidget);
    await press(tester, '80');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await stored(services), before);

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
        expect(
          find.textContaining(grams == 80250 ? shown : '80'),
          findsWidgets,
        );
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
      await tap(tester, find.text('Save'));
      expect(
        find.textContaining('Nothing is saved yet'),
        findsOneWidget,
        reason: wrong,
      );
      expect(await stored(services), before);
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
    await tap(tester, entry('80.95 kg'));
    expect(find.text('Measured yesterday'), findsOneWidget);
    await tap(tester, find.byType(TextField));
    await press(tester, '80.5');
    await tap(tester, find.text('Save change'));
    expect(lines(tester)[1], '80.5 kg | Monday, 28 Dec');
    expect(find.text('Body weight is changed'), findsOneWidget);
    final changed = (await BodyStore(services.database)
        .entries(BodyMeasure.weight))[1];
    expect(changed.when, berlin('2026-12-28T06:30:00'));
    await tap(tester, find.text('Undo'));
    expect(await stored(services), before);
  });

  testWidgets('an entry that is opened again has no old "Undo" on it', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, entry('81.35 kg'));
    await tap(tester, find.byType(TextField));
    await press(tester, '80');
    await tap(tester, find.text('Save change'));
    final changed = await stored(services);
    expect(find.text('Undo'), findsOneWidget);
    await tap(tester, entry('80 kg'));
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
    await tap(tester, entry('81.2 kg'));
    await tap(tester, find.text('Move to the bin'));
    expect(text('81.2 kg, 21 Dec is in the bin'), findsOneWidget);
    expect(lines(tester), hasLength(4));
    await tap(tester, find.text('Undo'));
    expect(await stored(services), before);

    await tap(tester, entry('81.2 kg'));
    await tap(tester, find.text('Move to the bin'));
    await openTab(tester, 3);
    expect(find.text('1 thing'), findsOneWidget);
    await tap(tester, find.text('Bin'));
    expect(text('Body weight 81.2 kg, 21 Dec'), findsOneWidget);
    await tap(tester, find.text('Bring back'));
    expect(await stored(services), before);
  });

  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate((it) => it is AppTextField && it.label == label),
    matching: find.byType(TextField),
  );

  Future<Map<String, List<int>>> everything() async => {
    for (final it in await BodyStore(services.database).histories())
      it.part.ownName ?? it.part.id: [for (final e in it.entries) e.value],
  };

  testWidgets('waist and body fat without a weight', (tester) async {
    await open(tester);
    final before = await everything();
    await tap(tester, plus());
    await tap(tester, field('Body fat in %'));
    await press(tester, '175');
    await tap(tester, field('Waist in cm'));
    await press(tester, '86.5');
    await tap(tester, find.text('Save'));
    // Nothing at all is stored while one of them is wrong.
    expect(find.textContaining('a number from 1 to 80'), findsOneWidget);
    expect(await everything(), before);
    await press(tester, '15');
    await tap(tester, find.text('Save'));
    expect(text('Saved: 2 measurements'), findsOneWidget);
    // The weight of last time is not taken for one of today.
    expect(await everything(), {
      ...before,
      'body_fat': [1500],
      'waist': [865],
    });
    expect(lines(tester).first, 'Waist | 86.5 cm, 29 Dec');
    await tap(tester, find.text('Undo'));
    expect(await everything(), before);
  });

  testWidgets('a body part of the user', (tester) async {
    await open(tester, filled: false);
    Future<void> add(String name) async {
      await tap(tester, find.text('Add another body part'));
      await press(tester, name);
      await tap(tester, find.text('Add'));
    }

    await tap(tester, plus());
    // One that is there already is not made twice.
    await add('waist');
    expect(find.byType(AppTextField), findsNWidgets(5));
    await add('Thigh');
    expect(find.byType(AppTextField), findsNWidgets(6));
    // Its field is open.
    await press(tester, '55.5');
    await tap(tester, find.text('Save'));
    expect(await everything(), {
      'Thigh': [555],
    });
    expect(lines(tester), ['Thigh | 55.5 cm, 29 Dec']);
    await tap(tester, plus());
    expect(find.text('Thigh in cm'), findsOneWidget);
    expect(find.text('last time 55.5'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Without entries it is gone from the pages, and in the bin with its name.
    await tap(tester, find.text('Thigh'));
    await tap(tester, entry('55.5 cm'));
    await tap(tester, find.text('Move to the bin'));
    expect(find.textContaining('Nothing here yet'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(lines(tester), isEmpty);
    // The same name later is the same body part.
    await tap(tester, plus());
    await add('thigh');
    await press(tester, '56');
    await tap(tester, find.text('Save'));
    expect(await everything(), {
      'Thigh': [560],
    });
    await openTab(tester, 3);
    await tap(tester, find.text('Bin'));
    expect(text('Thigh 55.5 cm, 29 Dec'), findsOneWidget);
    await tap(tester, find.text('Bring back'));
    expect(await everything(), {
      'Thigh': [560, 555],
    });
  });

  for (final (language, change, fat) in [
    (
      'en',
      '3.3 kg less since October',
      '2.1 percentage points less since October',
    ),
    (
      'de',
      '3,3 kg weniger seit Oktober',
      '2,1 Prozentpunkte weniger seit Oktober',
    ),
    (
      'pl',
      '3,3 kg mniej od października',
      '2,1 pkt proc. mniej od października',
    ),
  ]) {
    testWidgets('the numbers of the picture, $language', (tester) async {
      setPhone(tester, language: language);
      (services, clock) = await openBodyOfPicture(tester);
      await startApp(tester, services: services);
      await openBodyTab(tester);
      expect(text(change), findsOneWidget);
      await tap(tester, find.byType(AppChip).at(1));
      expect(text(fat), findsOneWidget);
    });
  }

  testWidgets('the change in plain numbers, nothing else', (tester) async {
    await open(tester, filled: false);
    final store = BodyStore(services.database);
    Future<void> weigh(int grams, String day) async {
      await store.addWeight(grams, when: berlin('${day}T07:00:00'));
      await tester.pumpAndSettle();
    }

    // Long ago, and the only one.
    await weigh(80000, '2025-11-02');
    expect(text('80 kg'), findsNWidgets(2));
    expect(find.textContaining('since'), findsNothing);
    expect(find.text('Last measured: 2 Nov 2025'), findsOneWidget);
    await weigh(80000, '2026-11-20');
    expect(find.text('Unchanged since November 2025'), findsOneWidget);
    await weigh(81000, '2026-12-20');
    expect(text('1 kg more since November'), findsOneWidget);
    expect(find.textContaining('Last measured'), findsNothing);
    await tap(tester, find.text('All'));
    expect(text('1 kg more since November 2025'), findsOneWidget);
  });

  testWidgets('every entry is a dot; the trend is off until it is wanted', (
    tester,
  ) async {
    setPhone(tester);
    final handle = tester.ensureSemantics();
    (services, clock) = await openBodyOfPicture(tester, more: true);
    await startApp(tester, services: services);
    await openBodyTab(tester);
    TimeChart chart() => tester.widget(find.byType(TimeChart));
    expect(chart().dots, hasLength(19));
    expect(chart().dots.first, (day: '2026-10-02', value: 84200.0));
    expect(chart().today, '2026-12-29');
    expect(chart().evened, isEmpty);
    expect(find.textContaining('Dashed'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          'Body weight: 19 measurements, 2 Oct to 29 Dec. First 84.2.kg, '
          'last 80.9.kg, lowest 80.6.kg, highest 84.3.kg. '
          'Longest time without a measurement: 32 days.',
        ),
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Show trend line'));
    expect(chart().dots, hasLength(19));
    expect(chart().evened.last.value, closeTo(81085.714, 0.001));
    handle.dispose();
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
      await tap(tester, entry('77 kg'));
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
      tester.getSemantics(entry('81.35 kg')),
      isSemantics(label: '81.35\u00a0kg\nMonday, 28 Dec', hasTapAction: true),
    );
    await tap(tester, plus());
    expect(find.bySemanticsLabel(RegExp('Weight in kg')), findsOneWidget);
    handle.dispose();
  });
}
