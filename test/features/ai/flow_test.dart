// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/settings.dart';
import 'package:jolokilo/features/ai/ask_page.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:jolokilo/widgets/app_switch.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';

class _FullPhone extends MemorySettingsStore {
  @override
  Future<void> write(String name, String value) async =>
      throw Exception('no room');
}

/// The first write takes longer than all the others.
class _SlowStart extends MemorySettingsStore {
  var _isFirst = true;

  @override
  Future<void> write(String name, String value) async {
    if (_isFirst) {
      _isFirst = false;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await super.write(name, value);
  }
}

void main() {
  late MemorySettingsStore store;
  late AppSettings settings;
  late List<String> asked;

  setUp(() {
    store = MemorySettingsStore();
    asked = [];
  });

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await lookAt(tester);
    await tester.tap(find.text(text).last);
    await lookAt(tester);
  }

  Future<void> openAi(WidgetTester tester) async {
    setPhone(tester);
    settings = await startApp(tester, store: store);
    for (final row in ['More', 'Settings', 'AI']) {
      await tap(tester, row);
    }
  }

  Future<void> openAsk(WidgetTester tester, Set<AiPart> sees) async {
    setPhone(tester);
    settings = await startApp(tester, store: store);
    await settings.setAi(sees);
    await openPage(tester, AskPage(onAsk: asked.add));
  }

  List<bool> switches(WidgetTester tester) => [
    for (final it in tester.widgetList<SwitchPicture>(
      find.byType(SwitchPicture),
    ))
      it.on,
  ];

  String sub(WidgetTester tester) => tester
      .widgetList<AppRow>(find.byType(AppRow))
      .firstWhere((it) => it.title == 'AI')
      .sub!;

  test('off until it is turned on, and off for anything unclear', () async {
    for (final (stored, on, sees) in [
      (null, false, <AiPart>{}),
      ('off', false, <AiPart>{}),
      ('', false, <AiPart>{}),
      ('true', false, <AiPart>{}),
      ('plans,on', false, <AiPart>{}),
      ('off,plans', false, <AiPart>{}),
      ('on', true, <AiPart>{}),
      ('on,plans', true, {AiPart.plans}),
      ('on,sleep,body', true, {AiPart.body}),
    ]) {
      final store = MemorySettingsStore();
      if (stored != null) store.values['ai'] = stored;
      final settings = await AppSettings.load(store);
      expect(settings.aiOn, on, reason: '$stored');
      expect(settings.aiSees, sees, reason: '$stored');
    }
  });

  testWidgets('turned on with what was chosen, kept, and off forgets it', (
    tester,
  ) async {
    await openAi(tester);
    expect(switches(tester), [false, false, false]);
    await tap(tester, 'My plans');
    await tap(tester, 'My body data');
    expect(switches(tester), [true, false, true]);
    // Nothing holds before "Turn on".
    expect(settings.aiOn, isFalse);
    expect(store.values, isEmpty);

    await tap(tester, 'Turn on');
    expect(sub(tester), 'On: plans, body data');
    expect(store.values['ai'], 'on,plans,body');

    settings = await startApp(tester, store: store);
    expect(settings.aiSees, {AiPart.plans, AiPart.body});
    for (final row in ['More', 'Settings', 'AI']) {
      await tap(tester, row);
    }
    expect(find.text('AI is on'), findsOneWidget);
    // Now each switch holds at once.
    await tap(tester, 'My body data');
    await tap(tester, 'My workouts');
    expect(store.values['ai'], 'on,plans,workouts');

    await tap(tester, 'Turn off and hide everything about AI');
    expect(sub(tester), 'Off');
    expect(settings.aiSees, isEmpty);
    expect(store.values['ai'], 'off');
    await tap(tester, 'AI');
    expect(switches(tester), [false, false, false]);
  });

  testWidgets('two switches tapped before the next picture both hold', (
    tester,
  ) async {
    await openAi(tester);
    Future<void> tapBoth(String one, String other) async {
      final places = [
        for (final it in [one, other]) tester.getCenter(find.text(it)),
      ];
      for (final it in places) {
        await tester.tapAt(it);
      }
      await lookAt(tester);
    }

    // Still a choice, before "Turn on".
    await tapBoth('My plans', 'My workouts');
    expect(switches(tester), [true, true, false]);
    await tapBoth('My plans', 'My body data');
    expect(switches(tester), [false, true, true]);
    await tap(tester, 'My plans');
    await tap(tester, 'Turn on');
    expect(store.values['ai'], 'on,plans,workouts,body');

    await tap(tester, 'AI');
    await tapBoth('My plans', 'My workouts');
    expect(switches(tester), [false, false, true]);
    expect(store.values['ai'], 'on,body');
    await tapBoth('My body data', 'My plans');
    expect(switches(tester), [true, false, false]);
    expect(store.values['ai'], 'on,plans');

    // Off wins over a switch that is tapped right after it.
    await tapBoth('Turn off and hide everything about AI', 'My workouts');
    expect(settings.aiOn, isFalse);
    expect(store.values['ai'], 'off');
  });

  test('an older choice is never stored over a newer one', () async {
    final slow = _SlowStart();
    final settings = await AppSettings.load(slow);
    await Future.wait([
      settings.setAi({...AiPart.values}),
      settings.letAiSee(AiPart.plans, allowed: false),
      settings.letAiSee(AiPart.body, allowed: false),
    ]);
    expect(slow.values['ai'], 'on,workouts');
  });

  testWidgets('"No" and the way back change nothing', (tester) async {
    await openAi(tester);
    await tap(tester, 'My workouts');
    await tap(tester, 'No, hide everything about AI');
    expect(sub(tester), 'Off');
    await tap(tester, 'AI');
    expect(switches(tester), [false, false, false]);
    await tap(tester, 'My workouts');
    await tester.binding.handlePopRoute();
    await lookAt(tester);
    expect(sub(tester), 'Off');
    expect(store.values, isEmpty);
  });

  testWidgets('on without anything to see says so', (tester) async {
    await openAi(tester);
    await tap(tester, 'Turn on');
    expect(sub(tester), 'On, but it sees nothing');
  });

  testWidgets('a quick second tap does not undo the first, and the page stays '
      'as it was while it closes', (tester) async {
    await openAi(tester);
    final place = tester.getCenter(find.text('Turn on'));
    await tester.tapAt(place);
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('AI is on'), findsNothing);
    await tester.tapAt(place);
    await lookAt(tester);
    expect(settings.aiOn, isTrue);
    expect(sub(tester), 'On, but it sees nothing');
  });

  testWidgets('says that nobody can ask yet, off and on', (tester) async {
    await openAi(tester);
    expect(find.textContaining('You can’t ask yet'), findsOneWidget);
    await tap(tester, 'Turn on');
    await tap(tester, 'AI');
    expect(find.textContaining('You can’t ask yet'), findsOneWidget);
  });

  testWidgets('says so when the choice cannot be saved', (tester) async {
    store = _FullPhone();
    await openAi(tester);
    await tap(tester, 'Turn on');
    expect(find.textContaining('could not be saved'), findsOneWidget);
  });

  testWidgets('each switch is one thing for a screen reader', (tester) async {
    final spoken = tester.ensureSemantics();
    await openAi(tester);
    await tap(tester, 'My workouts');
    expect(
      tester.getSemantics(find.text('My workouts')),
      isSemantics(
        label: 'My workouts\nWeights, reps, dates, cardio and your notes',
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('My plans')),
      isSemantics(hasToggledState: true, isToggled: false),
    );
    spoken.dispose();
  });

  testWidgets('a question that may be answered is asked', (tester) async {
    await openAsk(tester, {AiPart.workouts});
    expect(find.text('It gets: workouts'), findsOneWidget);
    expect(find.text('Not: plans, body data'), findsOneWidget);
    await tap(tester, 'Why am I stuck?');
    expect(asked, ['Why am I stuck?']);
  });

  testWidgets('a question that needs more says so and offers the switch', (
    tester,
  ) async {
    await openAsk(tester, {});
    expect(find.text('It gets only your question'), findsOneWidget);
    await tap(tester, 'Make my plan better');
    expect(find.text('Let AI see your plans?'), findsOneWidget);
    expect(find.textContaining('they are switched off'), findsOneWidget);
    await tap(tester, 'Not now');
    expect(asked, isEmpty);
    expect(settings.aiSees, isEmpty);

    await tap(tester, 'Make my plan better');
    await tap(tester, 'Turn on');
    expect(settings.aiSees, {AiPart.plans});
    expect(store.values['ai'], 'on,plans');
    expect(asked, ['Make my plan better']);
    expect(find.text('It gets: plans'), findsOneWidget);

    // Only what the question needs, and one switch at a time.
    await tap(tester, 'Am I training too much?');
    expect(find.text('Let AI see your workouts?'), findsOneWidget);
    await tap(tester, 'Turn on');
    expect(settings.aiSees, {AiPart.plans, AiPart.workouts});
    await tap(tester, 'What works best for me?');
    expect(asked, hasLength(3));
  });

  testWidgets('an own question', (tester) async {
    await openAsk(tester, {});
    expect(find.text('Ask this question'), findsNothing);
    await tester.enterText(find.byType(TextField), '   ');
    await lookAt(tester);
    expect(find.text('Ask this question'), findsNothing);
    await tester.enterText(find.byType(TextField), ' ${'a' * 600}');
    await lookAt(tester);
    await tap(tester, 'Ask this question');
    expect(asked.single, 'a' * 499);
  });

  testWidgets('"Change" leads to the switches, and off closes the questions', (
    tester,
  ) async {
    await openAsk(tester, {AiPart.plans});
    await tester.enterText(find.byType(TextField), 'How often?');
    await tap(tester, 'Change');
    await tap(tester, 'My workouts');
    await tester.binding.handlePopRoute();
    await lookAt(tester);
    expect(find.text('It gets: plans, workouts'), findsOneWidget);
    expect(find.text('How often?'), findsOneWidget);
    await tap(tester, 'Change');
    await tap(tester, 'Turn off and hide everything about AI');
    expect(find.byType(AskPage, skipOffstage: false), findsNothing);
  });
}
