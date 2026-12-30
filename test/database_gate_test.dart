// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/app.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/database_gate.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/tabs_page.dart';
import 'package:jolokilo/app/theme.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/database_opener.dart';
import 'package:jolokilo/data/database_problem.dart';
import 'package:jolokilo/data/plans/plan_store.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:material_ui/material_ui.dart';

import 'data/support.dart';
import 'support/looks.dart';
import 'support/services.dart';

void main() {
  const shown = {
    DatabaseProblemKind.newer,
    DatabaseProblemKind.phoneFull,
    DatabaseProblemKind.copyFailed,
    DatabaseProblemKind.updateFailed,
    DatabaseProblemKind.damaged,
    DatabaseProblemKind.missing,
    DatabaseProblemKind.busy,
  };

  Future<void> showProblem(
    WidgetTester tester,
    DatabaseProblemKind kind, {
    String language = 'en',
  }) async {
    tester.platformDispatcher.localesTestValue = [Locale(language)];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      DatabaseGate(
        key: UniqueKey(),
        open: () async => throw DatabaseProblem(kind, 'secret'),
        app: (_, _) => const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('every problem has its own words in every language', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      final pages = <String>{};
      for (final kind in shown) {
        await showProblem(tester, kind, language: locale.languageCode);
        pages.add(
          [
            for (final text in tester.widgetList<Text>(find.byType(Text)))
              text.data,
          ].join('\n'),
        );
        expect(find.textContaining('secret'), findsNothing);
      }
      expect(pages, hasLength(shown.length), reason: '$locale');
    }
  });

  testLooks(
    'database_problem',
    page: () =>
        DatabaseProblemPage(DatabaseProblemKind.damaged, onTryAgain: () {}),
  );

  testLooks(
    'database_missing',
    page: () => DatabaseProblemPage(
      DatabaseProblemKind.missing,
      copyMade: DateTime(2026, 12, 12, 18, 5),
      onTryAgain: () {},
      onTakeCopy: () {},
      onRescue: () {},
    ),
  );

  testLooks(
    'database_damaged_copy',
    page: () => DatabaseProblemPage(
      DatabaseProblemKind.damaged,
      copyMade: DateTime(2026, 12, 12, 18, 5),
      onTryAgain: () {},
      onTakeCopy: () {},
      onRescue: () {},
    ),
  );

  testLooks(
    'database_backup_not_used',
    page: () => DatabaseProblemPage(
      DatabaseProblemKind.damaged,
      note: RestoreNote(
        made: Moment(DateTime.utc(2026, 12, 12, 17, 5), offsetMinutes: 60),
        plans: 3,
        workouts: 12,
        isFromFolder: true,
        problem: RestoreProblemKind.phoneFull,
      ),
      onTryAgain: () {},
      onRescue: () {},
    ),
  );

  testWidgets('the problem page follows the look of the phone', (tester) async {
    for (final (brightness, colors) in [
      (Brightness.light, AppColors.light),
      (Brightness.dark, AppColors.dark),
    ]) {
      setPhone(tester, brightness: brightness);
      await showProblem(tester, DatabaseProblemKind.newer);
      expect(pageColour(tester), colors.background);
    }
  });

  group('with a real file', () {
    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync('jolokilo'));
    tearDown(() => folder.deleteSync(recursive: true));

    /// The app as `main` starts it.
    Future<void> start(
      WidgetTester tester, {
      Future<AppServices> Function()? open,
    }) => tester.pumpWidget(
      DatabaseGate(
        key: UniqueKey(),
        open: open ?? () => servicesIn(folder),
        app: (services, settings) =>
            JolokiloApp(services: services, settings: settings),
      ),
    );

    /// Until something was made, the app opens with its first page and has no
    /// tabs yet.
    Future<void> makeSomething(DatabaseOpener opener) async {
      final database = await opener.open();
      await database.write((writer) async {
        await writer.add(
          Folders.table,
          const Folder(id: 'f', name: 'Split', position: 0, isCurrent: true),
        );
        await writer.setSetting('look', 'dark');
      });
      await database.close();
    }

    /// The database works outside the made-up time of the test.
    Future<void> waitFor(WidgetTester tester, bool Function() condition) async {
      for (var i = 0; i < 500 && !condition(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 1));
      }
      expect(condition(), isTrue, reason: 'waited 5 seconds');
      await tester.pumpAndSettle();
    }

    Future<void> waitForText(WidgetTester tester, String text) =>
        waitFor(tester, () => find.text(text).evaluate().isNotEmpty);

    /// Until the first tab has read what it shows: the offer to add a plan.
    /// Closing the database earlier would leave it waiting.
    Future<void> waitForHome(WidgetTester tester) => waitFor(
      tester,
      () => find
          .descendant(
            of: find.byType(TabsPage),
            matching: find.byType(AppButton),
          )
          .evaluate()
          .isNotEmpty,
    );

    /// What is stored, read on a connection of its own as the next start does.
    Future<Object?> stored(WidgetTester tester, String key) =>
        tester.runAsync<Object?>(() async {
          final database = await openerFor(folder).openBeside();
          final value = await database.read.setting(key);
          await database.close();
          return value;
        });

    Future<void> tapThrough(WidgetTester tester, List<String> texts) async {
      for (final text in texts) {
        await tester.tap(find.text(text).last);
        await tester.pumpAndSettle();
      }
    }

    Future<void> waitForStored(
      WidgetTester tester,
      String key,
      String value,
    ) async {
      for (var i = 0; i < 100 && await stored(tester, key) != value; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      expect(await stored(tester, key), value);
    }

    testWidgets('language and look are still there after a restart', (
      tester,
    ) async {
      setPhone(tester);
      await tester.runAsync(() => makeSomething(openerFor(folder)));
      await start(tester);
      await waitForHome(tester);
      await tapThrough(tester, ['More', 'Settings', 'Look', 'Light']);
      await waitForStored(tester, 'look', 'light');
      await tester.tap(find.byTooltip('Back').last);
      await tester.pumpAndSettle();
      await tapThrough(tester, ['Language', 'Polski']);
      await waitForStored(tester, 'language', 'polish');

      // Closes the app and its connection, then opens the same file again.
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await start(tester);
      await waitForHome(tester);
      expect(find.text('Trening'), findsWidgets);
      expect(pageColour(tester), AppColors.light.background);

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    });

    testWidgets('trying again opens the app', (tester) async {
      setPhone(tester);
      var tries = 0;
      await start(
        tester,
        open: () async => ++tries == 1
            ? throw const DatabaseProblem(DatabaseProblemKind.phoneFull)
            : servicesIn(folder),
      );
      await waitForText(tester, 'Try again');
      await tester.tap(find.text('Try again'));
      await waitForText(tester, 'Make my first plan');
      expect(tries, 2);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    });

    testWidgets('a missing file: the copy is offered and opens', (
      tester,
    ) async {
      setPhone(tester);
      final opener = openerFor(folder);
      await tester.runAsync(() async {
        await makeSomething(opener);
        await opener.files.makeCopy(1);
        await opener.files.database.delete();
      });
      await tester.pumpWidget(
        DatabaseGate(
          open: () => servicesIn(folder),
          takeCopy: opener.takeNewestCopy,
          app: (services, settings) =>
              JolokiloApp(services: services, settings: settings),
        ),
      );
      await waitForText(tester, 'Your training is missing');
      expect(opener.files.database.existsSync(), isFalse);
      await tester.tap(find.text('Use this copy'));
      await waitForHome(tester);
      expect(pageColour(tester), AppColors.dark.background);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    });

    testWidgets('at the start and back in front the bin is looked at, and a '
        'bin that can not be read stops nobody', (tester) async {
      setPhone(tester);
      var now = Moment(DateTime.utc(2026, 12, 1, 9), offsetMinutes: 60);
      await tester.runAsync(() async {
        await makeSomething(openerFor(folder));
        final database = await openerFor(folder).open();
        await PlanStore(database).addFolder('Winter');
        final winter = (await database.read.all(Folders.table)).last;
        expect(winter.name, 'Winter');
        await PlanStore(database, now: () => now).binFolder(winter.id);
        await database.close();
      });
      late AppServices services;
      await start(
        tester,
        open: () async => services = await servicesIn(folder, now: () => now),
      );
      await waitForHome(tester);

      Future<Object?> time() => stored(tester, binSetting);
      Future<void> waitForLook(Moment at) async {
        for (var i = 0; i < 200; i++) {
          if (await time() case {'last_look_utc_ms': final int look}
              when look == at.utc.millisecondsSinceEpoch) {
            return;
          }
          await tester.pump(const Duration(milliseconds: 1));
        }
        fail('No look at ${at.utc}: ${await time()}');
      }

      Future<void> comeBack() async {
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump();
      }

      await waitForLook(now);
      now = Moment(DateTime.utc(2026, 12, 3, 9), offsetMinutes: 60);
      await comeBack();
      await waitForLook(now);

      await tester.runAsync(
        () => services.database.write(
          (writer) => writer.run('DROP TABLE cardio_entry'),
        ),
      );
      now = Moment(DateTime.utc(2026, 12, 5, 9), offsetMinutes: 60);
      await comeBack();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TabsPage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    });

    testWidgets('settings that cannot be read are a problem of the database', (
      tester,
    ) async {
      setPhone(tester);
      await start(
        tester,
        open: () async {
          final services = await servicesIn(folder);
          await services.database.write(
            (writer) => writer.run('DROP TABLE setting'),
          );
          return services;
        },
      );
      await waitForText(tester, 'Try again');
      expect(find.text('Your training can’t be opened'), findsOneWidget);
    });
  });
}
