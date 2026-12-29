// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Trains in a process of its own, which `workout_killed_test.dart` kills:
/// `dart run test/workouts/child.dart <what to do> <folder> <where from>`.
library;

import 'dart:io';

import 'package:jolokilo/data/workouts/workout_service.dart';
import 'package:jolokilo/domain/model/choices.dart';

import '../data/support.dart';
import 'support.dart';

Future<void> main(List<String> arguments) async {
  final folder = Directory(arguments[1]);
  _say('pid $pid');
  switch (arguments[0]) {
    case 'train on and on':
      final service = WorkoutService(await openerFor(folder).open());
      final bench = (await service.running())!.exercises.first;
      for (var place = bench.next.place; ; place++) {
        await service.log(
          bench.exercise.id,
          place: place,
          entry: SetEntry(kilos(80, place), note: 'set $place'),
        );
        _say('stored $place');
      }
    case 'log the same sets':
      final from = LoggedFrom.values.byName(arguments[2]);
      final opener = openerFor(folder);
      final exercise = await WorkoutService.beside(
        opener,
        (it) async => (await it.running())!.exercises.first.exercise.id,
      );
      var stored = 0;
      for (var place = 1; place <= 40; place++) {
        final outcome = await WorkoutService.beside(
          opener,
          (it) => it.log(
            exercise,
            place: place,
            entry: SetEntry(kilos(80, 8)),
            from: from,
          ),
        );
        if (outcome is SetStored) stored++;
      }
      _say('stored $stored');
      _say('done');
  }
  exit(0);
}

// ignore: avoid_print
void _say(String text) => print(text);
