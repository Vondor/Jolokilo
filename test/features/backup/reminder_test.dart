// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// "No backup for a week" on the first page (6.5): when it is there, when it
/// stays away, and that every tap says what came of it.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/home/home_queries.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/backup/backup_page.dart';
import 'package:jolokilo/features/backup/backup_warning.dart';
import 'package:jolokilo/features/home/home_page.dart';
import 'package:jolokilo/features/workout/workout_page.dart';

import '../../support/looks.dart';
import '../workout/samples.dart';
import 'samples.dart';

const _later = 'Remind me in a week';

void main() {
  late FoldersOfTest folders;
  late Clock clock;
  late AppServices services;
  setUp(() => folders = FoldersOfTest()..isThere = false);

  /// Lets the app end what it does with files and database.
  Future<void> rest(WidgetTester tester) async {
    await waitUntil(
      tester,
      () => services.backup.isRead && !services.backup.isRunning,
    );
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 1));
    }
    await lookAt(tester);
  }

  /// Something with the database of the app that is open. It may be writing
  /// itself, in the made-up time of the test, which has to go on for that.
  Future<T> beside<T>(WidgetTester tester, Future<T> action) async {
    var isDone = false;
    action.whenComplete(() => isDone = true).ignore();
    await waitUntil(tester, () => isDone);
    return action;
  }

  Future<void> start(WidgetTester tester) async {
    await startApp(tester, services: services);
    await rest(tester);
  }

  /// 29 December, 18:00; the last good backup was on the 20th, and something
  /// waits since the 21st.
  Future<void> open(WidgetTester tester, {bool upToDate = false}) async {
    setPhone(tester);
    services = await openWithBackup(
      tester,
      folders,
      runs: [(at(20, 18, 42), null)],
      upToDate: upToDate,
      waitingSince: upToDate ? null : at(21, 18, 0),
      clock: (it) => clock = it,
    );
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await rest(tester);
  }

  Finder box() => find.byType(BackupWarning);

  testWidgets('says for how long and why, and its title leads to the backup', (
    tester,
  ) async {
    await open(tester);
    await start(tester);
    expect(find.text('No backup for 9 days'), findsOneWidget);
    expect(find.textContaining('can’t get in any more'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('No backup for 9 days')),
      isSemantics(isHeader: true, hasTapAction: true),
    );
    await tap(tester, 'No backup for 9 days');
    expect(find.byType(BackupPage), findsOneWidget);
  });

  testWidgets('midnight is noticed while the page is open', (tester) async {
    await open(tester);
    clock.now = at(29, 23, 59);
    await start(tester);
    expect(find.text('No backup for 9 days'), findsOneWidget);
    clock.now = at(30, 0, 1);
    await tester.pump(const Duration(minutes: 2));
    await tester.pump();
    expect(find.text('No backup for 10 days'), findsOneWidget);
    await rest(tester);
  });

  testWidgets('put off: away at once and after a restart, there again on the '
      'same day of the next week', (tester) async {
    await open(tester);
    await start(tester);
    await tap(tester, _later);
    expect(box(), findsNothing);
    expect(find.text('Start workout'), findsOneWidget);

    clock.now = Moment(DateTime.utc(2027, 1, 4, 22, 59), offsetMinutes: 60);
    await start(tester);
    // The app has tried once more and there is something to say.
    await waitUntil(tester, () => services.backup.daysWithout == 15);
    await rest(tester);
    expect(box(), findsNothing);
    clock.now = Moment(DateTime.utc(2027, 1, 4, 23, 1), offsetMinutes: 60);
    await tester.pump(const Duration(minutes: 2));
    await tester.pump();
    expect(find.text('No backup for 16 days'), findsOneWidget);
    await rest(tester);
  });

  testWidgets('a password that is lost is said although "No backup" was put '
      'off, and has a week of its own', (tester) async {
    setPhone(tester);
    folders.isThere = true;
    services = await openWithBackup(
      tester,
      folders,
      runs: [(at(28, 18, 42), null)],
      password: BackupPasswordState.gone,
      clock: (it) => clock = it,
    );
    await services.database.write(
      (writer) => writer.setSetting(backupReminderSetting, '2026-12-28'),
    );
    await start(tester);
    expect(find.text('No backups without your password'), findsOneWidget);
    await tap(tester, _later);
    expect(box(), findsNothing);
    clock.now = Moment(DateTime.utc(2027, 1, 4, 22, 59), offsetMinutes: 60);
    await start(tester);
    expect(box(), findsNothing);
    clock.now = Moment(DateTime.utc(2027, 1, 4, 23, 1), offsetMinutes: 60);
    await tester.pump(const Duration(minutes: 2));
    await tester.pump();
    expect(find.text('No backups without your password'), findsOneWidget);
    await rest(tester);
    await tap(tester, _later);
    expect(box(), findsNothing);

    // Entered again, and lost again the next day: that is new.
    await beside(tester, services.backup.setPassword('three green lamps'));
    await rest(tester);
    expect(
      await beside(
        tester,
        services.database.read.setting(Backups.passwordPutOffSetting),
      ),
      isNull,
    );
  });

  testWidgets('a quick second tap on it starts no workout', (tester) async {
    await open(tester);
    await start(tester);
    final place = tester.getCenter(find.text(_later));
    await tester.tapAt(place);
    for (var i = 0; box().evaluate().isNotEmpty; i++) {
      expect(i, lessThan(100));
      await tester.pump(const Duration(milliseconds: 5));
    }
    final button = find.text('Start workout');
    await tester.tapAt(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 600));
    await rest(tester);
    expect(find.byType(WorkoutPage), findsNothing);
    // It is a guard for a moment, not for good.
    await tap(tester, 'Start workout');
    expect(find.byType(WorkoutPage), findsOneWidget);
  });

  testWidgets('what is stored about it can be anything', (tester) async {
    await open(tester);
    await services.database.write(
      (writer) => writer.run('INSERT INTO setting VALUES (?, ?)', [
        backupReminderSetting,
        'no JSON',
      ]),
    );
    await start(tester);
    expect(box(), findsOneWidget);
  });

  testWidgets('"Try again" says what it does and that it worked', (
    tester,
  ) async {
    await open(tester);
    await start(tester);
    folders.isThere = true;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.text('Backing up\u00A0…'), findsOneWidget);
    await waitUntil(tester, () => box().evaluate().isEmpty);
    await waitForText(tester, 'Backed up');
    await rest(tester);
    expect(services.backup.failure, isNull);
  });

  testWidgets('"Try again" also says that it did not work', (tester) async {
    await open(tester);
    await start(tester);
    expect(find.text('The last backup didn’t work'), findsNothing);
    await tester.tap(find.text('Try again'));
    await waitForText(tester, 'The last backup didn’t work');
    await rest(tester);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('picking the folder again helps, and says so', (tester) async {
    await open(tester);
    await start(tester);
    await tester.tap(find.text('Pick the folder again'));
    await waitForText(tester, 'Backed up');
    await rest(tester);
    expect((folders.choices, box().evaluate().length), (1, 0));
  });

  testWidgets('never during a workout, and there again after it', (
    tester,
  ) async {
    await open(tester);
    await start(tester);
    expect(box(), findsOneWidget);
    final view = await beside(tester, startPlan(services, 'legs'));
    await beside(tester, services.workouts.next(0, kilos(100, 8)));
    await rest(tester);
    expect(find.text('Continue'), findsOneWidget);
    expect(box(), findsNothing);
    await beside(tester, services.workouts.finish(view.workout.id));
    await rest(tester);
    expect(box(), findsOneWidget);
  });

  testWidgets('not without anything new, however long ago the last one was', (
    tester,
  ) async {
    await open(tester, upToDate: true);
    clock.now = Moment(DateTime.utc(2027, 3, 1, 17), offsetMinutes: 60);
    await start(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(box(), findsNothing);
    // What is new now has not waited for a week yet.
    await beside(
      tester,
      services.database.write(
        (writer) => writer.add(
          Folders.table,
          const Folder(id: 'new', name: 'New', position: 7),
        ),
      ),
    );
    await rest(tester);
    expect(services.backup.isWaiting, isTrue);
    expect(box(), findsNothing);
  });

  testWidgets('never if the backup is off', (tester) async {
    await open(tester);
    await services.database.write(
      (writer) => writer.setSetting('backup', null),
    );
    await start(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(box(), findsNothing);
  });
}
