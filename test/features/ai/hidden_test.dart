// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/settings.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/features/exercises/own_exercise_page.dart';
import 'package:jolokilo/features/workout/change_set_page.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:jolokilo/widgets/app_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/looks.dart';
import '../home/samples.dart';

/// AI as a word, in the three languages of the app.
final _ai = RegExp(r'\b(AI|KI|SI)\b|[Aa]rtificial|[Kk]ünstliche|[Ss]ztuczn');

/// Every text and every spoken name on the screen that mentions AI, and the
/// picture that stands for it.
Set<String> _traces(WidgetTester tester) {
  final found = <String>{};
  void look(String text) {
    if (_ai.hasMatch(text)) found.add(text);
  }

  for (final it in tester.allRenderObjects.whereType<RenderParagraph>()) {
    look(it.text.toPlainText());
  }
  void node(SemanticsNode it) {
    for (final text in [it.label, it.value, it.hint, it.tooltip]) {
      look(text);
    }
    it.visitChildren((child) {
      node(child);
      return true;
    });
  }

  node(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  for (final it in tester.widgetList<AppIcon>(find.byType(AppIcon))) {
    if (it.icon == AppIcons.chat) found.add('picture');
  }
  return found;
}

void main() {
  /// Everything the app can show is filled, so that nothing hides behind
  /// "nothing here yet".
  Future<(AppServices, Map<AppRoute, Object?>)> filled(
    WidgetTester tester,
  ) async {
    final (services, clock) = await openSplit(tester);
    await BodyStore(
      services.database,
      now: clock.call,
    ).addWeight(80500, when: services.now());
    final done = (await services.workouts.past()).first.workout.id;
    final exercise = (await services.database.read.sql(
      "SELECT id FROM plan_exercise WHERE plan_id = 'push' LIMIT 1",
    )).single.columns['id'];
    return (
      services,
      {
        AppRoute.planMenu: 'push',
        AppRoute.plan: 'push',
        AppRoute.changePlan: 'push',
        AppRoute.planExercise: exercise,
        AppRoute.exercise: 'bench_press',
        AppRoute.exerciseProgress: 'bench_press',
        AppRoute.noChange: 'bench_press',
        AppRoute.testResult: 'bench_press',
        AppRoute.gettingWeaker: 'bench_press',
        AppRoute.pain: 'bench_press',
        AppRoute.workoutDone: done,
        AppRoute.pastWorkout: done,
        AppRoute.ownExercise: const NewOwnExercise(),
      },
    );
  }

  for (final (language, row, off) in [
    ('en', 'AI', 'Off'),
    ('de', 'KI', 'Aus'),
    ('pl', 'AI', 'Wyłączone'),
  ]) {
    testWidgets('while AI is off, one row is its only trace, $language', (
      tester,
    ) async {
      setPhone(tester, language: language, size: const Size(390, 6000));
      final spoken = tester.ensureSemantics();
      final (services, arguments) = await filled(tester);
      // Turned off by hand must hide as much as never turned on.
      await startApp(
        tester,
        services: services,
        store: MemorySettingsStore()
          ..values['ai'] = language == 'de' ? 'off' : '',
      );

      final tabs = find.descendant(
        of: find.byType(AppTabBar),
        matching: find.byType(InkWell),
      );
      for (var tab = 0; tab < 4; tab++) {
        await tester.tap(tabs.at(tab));
        await lookAt(tester);
        expect(_traces(tester), isEmpty, reason: 'tab $tab');
      }

      for (final route in AppRoute.values) {
        // The page behind the one row.
        if (route == AppRoute.ai) continue;
        final top = tester.element(
          find.byType(Scaffold, skipOffstage: false).first,
        );
        if (route == AppRoute.workout) {
          final running = await startPlan(services, 'push');
          await services.workouts.next(0, kilos(80, 8));
          arguments[AppRoute.workout] = running.workout.id;
          arguments[AppRoute.rest] = running.workout.id;
        }
        if (route == AppRoute.changeSet) {
          final id = arguments[AppRoute.rest]! as String;
          final view = (await services.workouts.workout(id))!;
          if (!top.mounted) return;
          enterSet(top, view.exercises.first).ignore();
        } else {
          route.open<void>(top, argument: arguments[route]).ignore();
        }
        await lookAt(tester);
        final page = tester.element(find.byType(Scaffold).last);
        expect(ModalRoute.of(page)!.settings.name, route.name);
        expect(
          find.descendant(
            of: find.byType(Scaffold).last,
            matching: find.byType(Text),
          ),
          findsWidgets,
          reason: route.name,
        );
        if (route == AppRoute.settings) {
          final traces = _traces(tester);
          expect(traces, isNotEmpty);
          expect(
            traces.difference({row, '$row\n$off'}),
            isEmpty,
            reason: 'settings',
          );
          expect(find.text(row), findsOneWidget);
          expect(find.text(off), findsOneWidget);
        } else {
          expect(_traces(tester), isEmpty, reason: route.name);
        }
        Navigator.pop(page);
        await lookAt(tester);
      }
      spoken.dispose();
    });
  }

  // For questions, sheets and messages, which the walk does not open.
  for (final language in languages) {
    test('only the texts of the AI pages mention AI, $language', () {
      final texts = jsonDecode(
        File('lib/l10n/app_$language.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect([
        for (final MapEntry(:key, :value) in texts.entries)
          if (!key.startsWith('@') &&
              !key.startsWith(RegExp('ai[A-Z]')) &&
              _ai.hasMatch('$value'))
            key,
      ], isEmpty);
    });
  }

  test('only the AI pages and the one row use those texts', () {
    final elsewhere = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.startsWith('lib/features/ai/') &&
            !file.path.startsWith('lib/l10n/') &&
            RegExp(r'\btexts\.ai[A-Z]|AppIcons\.chat|AskPage|\baiState\b')
                .hasMatch(file.readAsStringSync()))
          file.path,
    ];
    // M6.2 adds its places here, each shown only while `settings.aiOn`.
    expect(elsewhere, ['lib/features/settings/settings_page.dart']);
  });
}
