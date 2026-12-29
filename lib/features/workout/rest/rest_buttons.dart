// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import '../../../app/stored.dart';
import '../../../data/database_opener.dart';
import '../../../data/workouts/workout_service.dart';
import '../../../domain/model/choices.dart';
import '../../../domain/model/moment.dart';
import '../../../domain/workout/effort_rules.dart';
import '../../../domain/workout/times.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../platform/rest/rest_notice.dart';
import '../../../platform/rest/rest_signal.dart';
import 'rest_texts.dart';

/// Where Android starts Dart when a button of the notification was tapped, in
/// an engine without a screen, whether the app runs or not. The other half is
/// `RestButtons.kt`; it asks for nothing else and ends the engine.
@pragma('vm:entry-point')
Future<void> restButtons() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  const presses = MethodChannel('jolokilo/rest_buttons');
  while (true) {
    final press = await presses.invokeMapMethod<String, String>('next');
    if (press == null) return;
    var worked = true;
    try {
      await pressRestButton(
        press['kind']!,
        RestNotice.parse(press['rest']!),
        opener: DatabaseOpener(databaseFactory, await getDatabasesPath()),
        signal: const RestSignal(),
      );
    } catch (error, trace) {
      reportToConsole(error, trace);
      worked = false;
    }
    await presses.invokeMethod<void>('done', worked);
  }
}

/// "Done, same again" stores the set of [notice] and "+ 30 s" adds time. Then
/// shows the rest that runs now, or nothing.
///
/// Whatever happened since the notification came stays as it is: a finished
/// workout stays finished, and only the rest that was shown gets longer. "Done"
/// stores exactly the set in the text, and only if that one still comes next.
/// If not, nothing is stored and the notification says to open the app; Android
/// does not let a button open it by itself afterwards.
Future<void> pressRestButton(
  String kind,
  RestNotice notice, {
  required DatabaseOpener opener,
  required RestSignal signal,
  Moment Function() now = Moment.now,
}) async {
  final (view, isSaved) = await WorkoutService.beside(opener, (workouts) async {
    var isSaved = true;
    if (kind == 'done') {
      final done = notice.done!;
      final outcome = await workouts.log(
        done.workoutExerciseId,
        place: done.place,
        entry: SetEntry(done.effort),
        from: LoggedFrom.notification,
        onlyIfNext: true,
      );
      isSaved = switch (outcome) {
        SetStored() => true,
        // The same set from a second tap, or from the app at the same time.
        SetWasThere(:final stored) =>
          stored.deletion == null && stored.done.isSameAs(done.effort),
        WorkoutIsOver() || NotNextAnyMore() => false,
      };
    } else if ((await workouts.running())?.rest?.setId == notice.setId) {
      await workouts.changeRest(notice.workoutId, restStep);
    }
    return (await workouts.running(), isSaved);
  }, now: now);
  final texts = lookupAppLocalizations(Locale(notice.language));
  if (!isSaved) return signal.show(notice.notSaved(texts));
  final next = view == null
      ? null
      : restNoticeOf(view, texts, vibrates: notice.vibrates);
  if (next == null || view!.rest!.isOver(now().utc)) {
    await signal.clear();
  } else {
    await signal.show(next);
  }
}
