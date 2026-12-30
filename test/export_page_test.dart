// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/export_job.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/features/data/export_page.dart';
import 'package:jolokilo/platform/files/save_window.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:material_ui/material_ui.dart';

import 'data/support.dart' show AndroidLikeFactory;
import 'support/looks.dart';
import 'support/services.dart';

/// Android's window with a user who gives [answer].
class _Window implements SaveWindow {
  _Window(this.answer);

  FutureOr<SaveResult> Function(File file) answer;
  final folder = Directory.systemTemp.createTempSync('jolokilo');
  var opened = 0;

  /// What was in the file when the window opened.
  Map<String, Object?>? content;
  String? name;

  File get file => File('${folder.path}/file');

  @override
  Future<File> newFile() async => file;

  @override
  Future<SaveResult> save(
    File file, {
    required String name,
    required String mimeType,
  }) async {
    opened++;
    this.name = name;
    content = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final result = await answer(file);
    file.deleteSync();
    return result;
  }
}

/// 17 plans, 412 workouts since March 2023 and 96 measurements, as in the
/// approved picture, and one of each in the bin.
Future<void> _fill(Writer writer) async {
  final deleted = Deletion(DateTime.utc(2026, 12, 20));
  for (var i = 0; i < 18; i++) {
    await writer.add(
      Plans.table,
      Plan(
        id: 'p$i',
        folderId: null,
        name: 'Plan $i',
        position: i,
        created: DateTime.utc(2023),
        deletion: i == 17 ? deleted : null,
      ),
    );
  }
  for (var i = 0; i < 413; i++) {
    final start = DateTime.utc(2023, 3, 14, 17).add(Duration(days: 3 * i));
    await writer.add(
      Workouts.table,
      Workout(
        id: 'w$i',
        planId: null,
        folderId: null,
        planName: 'Push',
        folderName: null,
        started: Moment(start, offsetMinutes: 60),
        ended: Moment(start, offsetMinutes: 60),
        deletion: i == 412 ? deleted : null,
      ),
    );
  }
  await writer.add(
    BodyParts.table,
    const BodyPart(id: 'weight', unit: BodyUnit.grams, position: 0),
  );
  for (var i = 0; i < 97; i++) {
    await writer.add(
      Measurements.table,
      Measurement(
        id: 'm$i',
        bodyPartId: 'weight',
        value: 80000,
        when: Moment(DateTime.utc(2024, 1, 1 + i), offsetMinutes: 60),
        deletion: i == 96 ? deleted : null,
      ),
    );
  }
}

const _name = 'Jolokilo-2026-12-29.json';

Future<AppServices> _services(
  WidgetTester tester,
  _Window window, {
  bool isEmpty = false,
}) async {
  final services = await openServices(
    tester,
    fill: isEmpty ? null : _fill,
    saveWindow: window,
  );
  addTearDown(() => window.folder.deleteSync(recursive: true));
  return services;
}

/// Writing a file needs real time, which `pump` alone does not give.
Future<void> _wait(WidgetTester tester, bool Function() until) async {
  for (var i = 0; i < 500 && !until(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
  }
  expect(until(), isTrue, reason: 'waited too long');
}

AppServices _of(WidgetTester tester) =>
    tester.element(find.byType(Scaffold).first).services;

Future<void> _tapSave(WidgetTester tester) async {
  // With large text the button is below everything else.
  await tester.scrollUntilVisible(
    find.byType(AppButton),
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byType(AppButton));
  await tester.pump();
}

Future<void> _save(WidgetTester tester) async {
  await _tapSave(tester);
  await _wait(tester, () => !_of(tester).export.isRunning);
  await tester.pumpAndSettle();
}

void main() {
  _Window answering(SaveOutcome outcome, {bool isLeftBehind = false}) =>
      _Window(
        (_) => SaveResult(outcome, name: _name, isLeftBehind: isLeftBehind),
      );

  testLooks(
    'export',
    page: ExportPage.new,
    services: (tester) => _services(tester, answering(SaveOutcome.saved)),
  );
  testLooks(
    'export_empty',
    page: ExportPage.new,
    services: (tester) =>
        _services(tester, answering(SaveOutcome.saved), isEmpty: true),
  );
  testLooks(
    'export_saved',
    page: ExportPage.new,
    services: (tester) => _services(tester, answering(SaveOutcome.saved)),
    prepare: _save,
  );
  testLooks(
    'export_not_checked',
    page: ExportPage.new,
    services: (tester) => _services(tester, answering(SaveOutcome.notChecked)),
    prepare: _save,
  );
  testLooks(
    'export_failed',
    page: ExportPage.new,
    services: (tester) =>
        _services(tester, answering(SaveOutcome.failed, isLeftBehind: true)),
    prepare: _save,
  );

  Future<void> open(WidgetTester tester, _Window window) async {
    setPhone(tester);
    await startApp(tester, services: await _services(tester, window));
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My data'));
    await tester.pumpAndSettle();
  }

  testWidgets('a damaged database: says so, and the file stays as it is', (
    tester,
  ) async {
    final android = AndroidLikeFactory(const QuickFactory());
    final window = answering(SaveOutcome.saved);
    addTearDown(() => window.folder.deleteSync(recursive: true));
    final services = await openServices(
      tester,
      fill: _fill,
      saveWindow: window,
      factory: android,
    );
    final file = File(
      (await services.database.read.sql('PRAGMA database_list'))
              .single
              .columns['file']!
          as String,
    );
    setPhone(tester);
    await startApp(tester, services: services);
    await openPage(tester, const ExportPage());
    final damaged = file.readAsBytesSync()
      ..fillRange(4096, file.lengthSync(), 0x55);
    file.writeAsBytesSync(damaged);

    await _save(tester);
    expect('${tester.takeException()}', startsWith('Saving as a file: '));
    expect(find.text('Not saved'), findsOneWidget);
    expect(find.textContaining('could not be made'), findsOneWidget);
    expect(window.opened, 0);
    expect(android.deleted, isEmpty);
    expect(file.readAsBytesSync(), damaged);
  });

  testWidgets('from More to a saved file that holds what the page says', (
    tester,
  ) async {
    final window = answering(SaveOutcome.saved);
    await open(tester, window);
    expect(find.text('17'), findsOneWidget);
    expect(find.text('412, since March 2023'), findsOneWidget);
    expect(find.text('96 measurements'), findsOneWidget);
    expect(find.text('The file has no password'), findsOneWidget);

    await _save(tester);
    final counts = window.content!['counts']! as Map<String, Object?>;
    expect(counts['plans'], 17);
    expect(counts['workouts'], 412);
    expect(counts['measurements'], 96);
    expect(window.name, exportFileName(DateTime.now()));
    expect(window.content!['language'], 'en');
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text(_name), findsOneWidget);
    expect(window.file.existsSync(), isFalse);
  });

  for (final (outcome, title, text) in [
    (SaveOutcome.cancelled, 'Not saved', 'You didn’t choose a place'),
    (SaveOutcome.full, 'Not saved', 'not enough room at the place'),
    (SaveOutcome.failed, 'Not saved', 'did not take the whole file'),
    (SaveOutcome.noWindow, 'Not saved', 'no window'),
    (SaveOutcome.notChecked, 'Please check the file', 'could not check'),
  ]) {
    testWidgets('${outcome.name}: says so and can be tried again', (
      tester,
    ) async {
      final window = answering(outcome);
      await open(tester, window);
      await _save(tester);
      expect(find.text(title), findsOneWidget);
      expect(find.textContaining(text), findsOneWidget);
      expect(find.text('Saved'), findsNothing);

      window.answer = (_) => const SaveResult(SaveOutcome.saved, name: _name);
      await _save(tester);
      expect(find.text(title), findsNothing);
      expect(find.text('Saved'), findsOneWidget);
    });
  }

  testWidgets('an unfinished file that stayed there is named', (tester) async {
    await open(tester, answering(SaveOutcome.failed, isLeftBehind: true));
    await _save(tester);
    expect(find.textContaining('unfinished file'), findsOneWidget);
  });

  testWidgets('an error from Android is never a success', (tester) async {
    await open(tester, _Window((_) => throw StateError('gone')));
    await _save(tester);
    expect(tester.takeException(), isNotNull);
    expect(find.text('Not saved'), findsOneWidget);
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('a full phone is named, and no window opens', (tester) async {
    final window = _FullWindow();
    await open(tester, window);
    await _save(tester);
    expect(find.textContaining('Your phone is full'), findsOneWidget);
    expect(window.opened, 0);
  });

  testWidgets('while it runs: no second time, and the page can be left', (
    tester,
  ) async {
    final chosen = Completer<SaveResult>();
    final window = _Window((_) => chosen.future);
    await open(tester, window);
    await _tapSave(tester);
    expect(find.text('Saving …'), findsOneWidget);
    expect(tester.widget<AppButton>(find.byType(AppButton)).onPressed, isNull);
    await _wait(tester, () => window.opened == 1);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My data'));
    await tester.pumpAndSettle();
    expect(tester.widget<AppButton>(find.byType(AppButton)).onPressed, isNull);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    chosen.complete(const SaveResult(SaveOutcome.full, name: _name));
    await _wait(tester, () => !_of(tester).export.isRunning);
    await tester.pumpAndSettle();
    expect(find.textContaining('Not saved. There is not'), findsOneWidget);
    expect(window.opened, 1);
  });

  testWidgets('"Everything is in it" is only said as long as it is true', (
    tester,
  ) async {
    await open(tester, answering(SaveOutcome.saved));
    await _save(tester);
    expect(find.textContaining('Everything is in it'), findsOneWidget);
    final database = _of(tester).database;
    Future<void> erase(String plan) => tester.runAsync(
      () => database.write((writer) => writer.erase(Plans.table, plan)),
    );
    await erase('p0');
    await tester.pumpAndSettle();
    expect(find.textContaining('Everything is in it'), findsNothing);
    expect(find.textContaining('has changed since'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);

    await _save(tester);
    expect(find.textContaining('Everything is in it'), findsOneWidget);
  });

  testWidgets('what is stored while the window is open is not in the file', (
    tester,
  ) async {
    final chosen = Completer<SaveResult>();
    final window = _Window((_) => chosen.future);
    await open(tester, window);
    await _tapSave(tester);
    await _wait(tester, () => window.opened == 1);
    await tester.runAsync(
      () =>
          _of(tester).database
              .write((writer) => writer.erase(Plans.table, 'p0')),
    );
    chosen.complete(const SaveResult(SaveOutcome.saved, name: _name));
    await _wait(tester, () => !_of(tester).export.isRunning);
    await tester.pumpAndSettle();
    expect(find.textContaining('has changed since'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
  });

  for (final (result, text) in [
    (const SaveResult(SaveOutcome.taken), 'under a new name'),
    (
      const SaveResult(SaveOutcome.failed, olderFile: OlderFile.kept),
      'still there, unchanged',
    ),
    (const SaveResult(SaveOutcome.full, olderFile: OlderFile.lost), 'was lost'),
    (
      const SaveResult(SaveOutcome.failed, olderFile: OlderFile.notChecked),
      'open it once',
    ),
  ]) {
    testWidgets('saving over an older file: $text', (tester) async {
      await open(tester, _Window((_) => result));
      await _save(tester);
      expect(find.text('Not saved'), findsOneWidget);
      expect(find.textContaining(text), findsOneWidget);
    });
  }

  testWidgets('leaving before the window opens calls it off', (tester) async {
    final window = answering(SaveOutcome.saved);
    await open(tester, window);
    await _tapSave(tester);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await _wait(tester, () => !_of(tester).export.isRunning);
    expect(window.opened, 0);
    expect(window.file.existsSync(), isFalse);
  });

  testWidgets('the numbers follow what is stored', (tester) async {
    await open(tester, answering(SaveOutcome.saved));
    final database = _of(tester).database;
    await tester.runAsync(
      () => database.write((writer) => writer.erase(Plans.table, 'p0')),
    );
    await tester.pumpAndSettle();
    expect(find.text('16'), findsOneWidget);
  });

  testWidgets('cardio is one of the workouts', (tester) async {
    await open(tester, answering(SaveOutcome.saved));
    final database = _of(tester).database;
    await tester.runAsync(
      () => database.write(
        (writer) => writer.add(
          CardioEntries.table,
          CardioEntry(
            id: 'run',
            activity: 'running',
            when: Moment(DateTime.utc(2023, 2, 3, 9), offsetMinutes: 60),
            durationSeconds: 1800,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('413, since February 2023'), findsOneWidget);
  });

  for (final language in languages) {
    testWidgets('no broken word on the smallest phone, $language', (
      tester,
    ) async {
      setPhone(
        tester,
        size: const Size(320, 568),
        language: language,
        textScale: 2,
      );
      await startApp(
        tester,
        services: await _services(tester, answering(SaveOutcome.saved)),
      );
      await openPage(tester, const ExportPage());
      expectNothingCutOff(tester);
    });
  }
}

/// Its file lies on a disk that is always full.
class _FullWindow extends _Window {
  _FullWindow() : super((_) => const SaveResult(SaveOutcome.saved));

  @override
  File get file => File('/dev/full');
}
