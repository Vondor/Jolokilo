// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/routes.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/share/share_file.dart';
import 'package:jolokilo/data/share/share_store.dart';
import 'package:jolokilo/data/tables.dart';
import "package:jolokilo/domain/model/records.dart";
import 'package:jolokilo/domain/plans/plan_library.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';
import 'package:jolokilo/features/home/first_start_page.dart';
import 'package:jolokilo/features/plans/plans_page.dart';
import 'package:jolokilo/features/share/open_page.dart';
import 'package:jolokilo/features/share/share_page.dart';
import 'package:jolokilo/features/workout/start_workout.dart';
import 'package:jolokilo/features/workout/workout_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/share/support.dart' show textOf;
import '../../data/support.dart' show contents;
import '../../support/looks.dart';
import '../../support/services.dart';
import 'support.dart';

/// Shares and opens as a user does, with the real pages and database. What
/// Android does in between is checked by tools/emulator_share.py.
void main() {
  late AppServices services;
  late FakeFiles files;

  Future<void> start(
    WidgetTester tester, {
    Future<void> Function(Writer writer)? fill = fillWithOwn,
    String? openedBefore,
  }) async {
    setPhone(tester);
    files = FakeFiles();
    services = await openServices(tester, fill: fill, sharedFiles: files);
    files.files['a'] = fileOf(friendsPlan);
    files.files['b'] = fileOf(friendsFolder);
    if (openedBefore != null) files.open(openedBefore);
    await startApp(tester, services: services);
  }

  Future<void> open(WidgetTester tester, String address) async {
    files.open(address);
    await lookAt(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tapText(tester, text);
    await lookAt(tester);
  }

  Future<PlanLibrary> library() => PlanStore(services.database).read();
  Future<Iterable<String>> loose() async =>
      (await library()).withoutFolder.map((it) => it.plan.name);

  group('share', () {
    Future<void> toMenu(WidgetTester tester, String plan) async {
      await start(tester);
      AppRoute.plans.open<void>(tester.element(find.byType(TabsPage))).ignore();
      await lookAt(tester);
      await tap(tester, plan);
      await tester.tap(find.byTooltip('More for this plan').last);
      await lookAt(tester);
      await tap(tester, 'Share with a friend');
      expect(find.byType(SharePage), findsOneWidget);
    }

    testWidgets('a plan, with weights only after the switch, which is off '
        'again the next time', (tester) async {
      await toMenu(tester, 'Push');
      expect(
        find.text('Your own exercise is in it too: “Cable press, one arm”'),
        findsOneWidget,
      );
      expect(find.text('No weights.'), findsOneWidget);
      await tap(tester, 'Share');
      await tap(tester, 'Include my weights');
      expect(find.text('Your weights too.'), findsOneWidget);
      expect(find.text('No weights.'), findsNothing);
      await tap(tester, 'Share');
      final kinds = await ShareStore(services.database).kinds();
      expect(
        [for (final it in files.shared) it.name],
        ['Push.jolokiloplan', 'Push.jolokiloplan'],
      );
      final [without, withThem] = [
        for (final it in files.shared) readShared(it.content, kinds: kinds),
      ];
      expect(without.hasWeights, isFalse);
      expect(textOf(withThem.withoutWeights()), textOf(without));
      expect(withThem.hasWeights, isTrue);
      expect(find.byType(SnackBar), findsNothing);

      await tester.pageBack();
      await lookAt(tester);
      await tap(tester, 'Share with a friend');
      expect(find.text('No weights.'), findsOneWidget);
      await tap(tester, 'Share');
      expect(
        readShared(files.shared.last.content, kinds: kinds).hasWeights,
        isFalse,
      );
    });

    testWidgets('a folder', (tester) async {
      await start(tester);
      await openPage(tester, const SharePage.folder('ppl'));
      expect(find.text('4 exercises, 14 sets'), findsOneWidget);
      await tap(tester, 'Share');
      expect(files.shared.single.name, 'Push Pull Legs.jolokiloplan');
    });

    testWidgets('no room for the file: says so, and it works later', (
      tester,
    ) async {
      await toMenu(tester, 'Push');
      files.canShare = false;
      await tap(tester, 'Share');
      expect(
        find.text('The file couldn’t be made. Please try again.'),
        findsOneWidget,
      );
      files.canShare = true;
      await tap(tester, 'Share');
      expect(files.shared, hasLength(1));
    });

    testWidgets('nothing in it, or too much', (tester) async {
      await start(tester);
      await services.database.write((writer) async {
        await writer.add(
          Plans.table,
          Plan(
            id: 'none',
            folderId: null,
            name: 'None',
            position: 90,
            created: _made,
          ),
        );
        await writer.add(
          Folders.table,
          const Folder(id: 'huge', name: 'Huge', position: 90),
        );
        for (var i = 0; i < 101; i++) {
          await writer.add(
            Plans.table,
            Plan(
              id: 'h$i',
              folderId: 'huge',
              name: 'Plan $i',
              position: i,
              created: _made,
            ),
          );
          await writer.sql(
            'INSERT INTO plan_exercise SELECT ?1, ?2, exercise_id, position, '
            'sets, weight_g, reps, duration_s, rest_s, '
            'weight_in_all_plans, weight_changed_utc_ms FROM plan_exercise '
            "WHERE id = 'push0'",
            ['e$i', 'h$i'],
          );
        }
      });
      await openPage(tester, const SharePage.plan('none'));
      expect(
        find.text('Add an exercise first, then you can share this.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Share').last);
      await lookAt(tester);
      expect(files.shared, isEmpty);

      await openPage(tester, const SharePage.folder('huge'));
      await tap(tester, 'Share');
      expect(files.shared, isEmpty);
      expect(
        find.text('That’s too much for one file. Share fewer plans at once.'),
        findsOneWidget,
      );
    });
  });

  group('open', () {
    testWidgets('looking stores nothing; Add stores it; Undo takes it back', (
      tester,
    ) async {
      await start(tester);
      final before = await contents(services.database);
      await open(tester, 'a');
      expect(find.byType(OpenPage), findsOneWidget);
      expect(
        find.text('3 sets: 60/\u200b70/\u200b80 kg × 12/\u200b10/\u200b8'),
        findsOneWidget,
      );
      expect(
        find.text('It brings 1 exercise you don’t have yet.'),
        findsOneWidget,
      );
      expect(await contents(services.database), before);

      await tap(tester, 'Add to my plans');
      expect(find.byType(OpenPage), findsNothing);
      // "Push" in a folder is there already.
      expect(await loose(), ['Push 2']);
      expect(find.text('“Push 2” is now in your plans'), findsOneWidget);
      await tap(tester, 'Undo');
      expect(await contents(services.database), before);
    });

    testWidgets('going back stores nothing', (tester) async {
      await start(tester);
      final before = await contents(services.database);
      await open(tester, 'b');
      await tester.pageBack();
      await lookAt(tester);
      expect(find.byType(OpenPage), findsNothing);
      expect(await contents(services.database), before);
    });

    testWidgets('the app was not running, and is new', (tester) async {
      await start(tester, fill: null, openedBefore: 'b');
      expect(find.text('Winter bulk'), findsOneWidget);
      await tap(tester, 'Add to my plans');
      expect(find.byType(FirstStartPage), findsNothing);
      expect(find.byType(TabsPage), findsOneWidget);
      expect(find.text('You’re now training “Winter bulk”'), findsOneWidget);
      expect((await library()).current!.name, 'Winter bulk');
      await tap(tester, 'Undo');
      expect((await library()).isEmpty, isTrue);
      expect(find.byType(FirstStartPage), findsOneWidget);
    });

    testWidgets('quick taps store it once', (tester) async {
      await start(tester);
      await open(tester, 'a');
      final button = tester.getCenter(find.text('Add to my plans'));
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(button);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await lookAt(tester);
      expect(await loose(), ['Push 2']);
    });

    testWidgets('the same file twice: the page says the new name', (
      tester,
    ) async {
      await start(tester);
      await open(tester, 'b');
      expect(find.textContaining('You already have'), findsNothing);
      await tap(tester, 'Add to my plans');
      await open(tester, 'b');
      // "Undo" for the first one is gone: its page is not the one shown.
      expect(find.text('Undo'), findsNothing);
      expect(
        find.text(
          'You already have “Winter bulk”, so this gets the name '
          '“Winter bulk 2”.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('It brings'), findsNothing);
      await tap(tester, 'Add to my plans');
      expect([
        for (final it in (await library()).others) it.name,
      ], containsAll(['Winter bulk', 'Winter bulk 2']));
      await tap(tester, 'Undo');
      expect(
        [
          for (final it in (await library()).others)
            if (it.name.startsWith('Winter')) it.name,
        ],
        ['Winter bulk'],
      );
    });

    testWidgets('the next file takes the place of the open one', (
      tester,
    ) async {
      await start(tester);
      await open(tester, 'a');
      await open(tester, 'b');
      expect(find.byType(OpenPage, skipOffstage: false), findsOneWidget);
      expect(find.text('Winter bulk'), findsOneWidget);
      await tester.pageBack();
      await lookAt(tester);
      expect(find.byType(OpenPage), findsNothing);
      expect(find.byType(TabsPage), findsOneWidget);
    });

    testWidgets('a slow file: the next one does not wait for it', (
      tester,
    ) async {
      await start(tester);
      final slow = files.slow = Completer();
      await open(tester, 'a');
      expect(find.text('Reading the file…'), findsOneWidget);
      files.slow = null;
      await open(tester, 'b');
      slow.complete();
      await lookAt(tester);
      expect(find.text('Winter bulk'), findsOneWidget);
    });

    testWidgets('a workout is running: it is there again afterwards, as it '
        'was', (tester) async {
      await start(tester);
      startWorkout(tester.element(find.byType(TabsPage)), 'push').ignore();
      await lookAt(tester);
      expect(find.byType(WorkoutPage), findsOneWidget);
      final workout = (await services.workouts.running())!.workout.id;
      await open(tester, 'b');
      await tap(tester, 'Add to my plans');
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect((await services.workouts.running())!.workout.id, workout);
      expect(find.text('Undo'), findsOneWidget);
      // "Training now" stays where it is.
      expect((await library()).current!.id, 'ppl');
    });

    testWidgets('a big file that is something else is not called too much', (
      tester,
    ) async {
      await start(tester);
      for (final (begin, words) in [
        ('', 'There are no plans from Jolokilo'),
        ('{"format": "jolokilo-plans", ', 'too much in this file'),
      ]) {
        files.files['x'] = Uint8List(ShareLimits.bytes + 1)
          ..setAll(0, begin.codeUnits);
        await open(tester, 'x');
        expect(find.textContaining(words), findsOneWidget);
        await tap(tester, 'Done');
      }
    });

    testWidgets('the button in German says what it does', (tester) async {
      await start(tester);
      setPhone(tester, language: 'de');
      await open(tester, 'a');
      expect(find.text('Zu meinen Plänen hinzufügen'), findsOneWidget);
    });

    testWidgets('each reason has its own words', (tester) async {
      await start(tester);
      for (final (content, words) in [
        ('hello', 'There are no plans from Jolokilo'),
        ('JOLOKILO-BACKUP 1', 'under “More”, “Backup”'),
        ('{"format": "jolokilo-export"}', '“Share with a friend”'),
        ('{"format": "jolokilo-plans", "format_ver', 'damaged'),
        ('{"format": "jolokilo-plans", "format_version": 2}', 'newer'),
        (null, 'can’t be read'),
      ]) {
        files.files.remove('x');
        if (content != null) {
          files.files['x'] = Uint8List.fromList(content.codeUnits);
        }
        await open(tester, 'x');
        expect(find.textContaining(words), findsOneWidget);
        expect(find.text('Add to my plans'), findsNothing);
        await tap(tester, 'Done');
        expect(find.byType(OpenPage), findsNothing);
      }
    });

    testWidgets('it can’t be stored: says so, and the page stays', (
      tester,
    ) async {
      await start(tester);
      await open(tester, 'a');
      final before = await contents(services.database);
      await services.database.write(
        (writer) => writer.sql(
          'CREATE TRIGGER full BEFORE INSERT ON plan_exercise '
          "BEGIN SELECT RAISE(ABORT, 'full'); END",
        ),
      );
      await tap(tester, 'Add to my plans');
      expect(find.byType(OpenPage), findsOneWidget);
      expect(find.textContaining('That didn’t work'), findsOneWidget);
      expect(await contents(services.database), before);
      await services.database.write((it) => it.sql('DROP TRIGGER full'));
      await tap(tester, 'Add to my plans');
      expect(await loose(), ['Push 2']);
    });
  });

  group('"Get a plan from a file"', () {
    Future<void> toPlans(WidgetTester tester) async {
      await start(tester);
      AppRoute.plans.open<void>(tester.element(find.byType(TabsPage))).ignore();
      await lookAt(tester);
      await tester.tap(find.byTooltip('New plan or folder'));
      await lookAt(tester);
    }

    testWidgets('leads back to the list with the plan in it', (tester) async {
      await toPlans(tester);
      files.picked = 'a';
      await tap(tester, 'Get a plan from a file');
      await tap(tester, 'Add to my plans');
      expect(find.byType(PlansPage), findsOneWidget);
      expect(find.text('Push 2'), findsOneWidget);
    });

    testWidgets('nothing picked: nothing happens', (tester) async {
      await toPlans(tester);
      await tap(tester, 'Get a plan from a file');
      expect(find.byType(PlansPage), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('no window on this phone: says what to do instead', (
      tester,
    ) async {
      await toPlans(tester);
      files.hasPicker = false;
      await tap(tester, 'Get a plan from a file');
      expect(find.textContaining('Tap the file in your chat'), findsOneWidget);
    });
  });

  test('the name of the file', () {
    String name(String of) =>
        shareFileName(SharedPlans(plans: [SharedPlan(of, const [])]));
    expect(name('Push'), 'Push.jolokiloplan');
    expect(name('A/B: 5.5 "x"'), 'A B 5 5 x.jolokiloplan');
    expect(name('../..'), 'Jolokilo.jolokiloplan');
    expect(name('Łydki 💪'), 'Łydki 💪.jolokiloplan');
    expect(name('💪' * 300).runes.length, 60 + shareFileEnding.length);
    expect(
      shareFileName(
        SharedPlans(folder: 'My split', plans: friendsFolder.plans),
      ),
      'My split.jolokiloplan',
    );
  });
}

final _made = DateTime.utc(2026, 10);
