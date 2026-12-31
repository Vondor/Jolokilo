// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/share/share_file.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/plans/set_goals.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';

import '../../plans/sample_plans.dart';
import '../../support/services.dart';

/// The other apps on the phone.
final class FakeFiles implements NoSharedFiles {
  /// What was handed to Android's share window.
  final shared = <({Uint8List content, String name})>[];
  var canShare = true;
  var hasPicker = true;

  /// What can be read, by address.
  final files = <String, Uint8List>{};

  /// Reading waits for it, as for a slow place.
  Completer<void>? slow;

  /// What the user picks; null closes the window.
  String? picked;

  String? _waiting;
  void Function()? _onFile;

  /// "Open with Jolokilo" in another app.
  void open(String address) {
    _waiting = address;
    _onFile?.call();
  }

  @override
  Future<bool> share(
    Uint8List content, {
    required String name,
    required String title,
  }) async {
    if (canShare) shared.add((content: content, name: name));
    return canShare;
  }

  @override
  void listen(void Function()? onFile) => _onFile = onFile;

  @override
  Future<String?> waiting() async {
    final address = _waiting;
    _waiting = null;
    return address;
  }

  @override
  Future<Uint8List?> read(String address, {required int most}) async {
    await slow?.future;
    return files[address];
  }

  @override
  Future<bool> pick() async {
    if (hasPicker && picked != null) open(picked!);
    return hasPicker;
  }
}

/// The plans of the other tests, and an own exercise in "Push".
Future<void> fillWithOwn(Writer writer, {bool longNames = false}) async {
  await fillPlans(writer, longNames: longNames);
  await addOwn(writer, id: 'own', longNames: longNames);
  await writer.add(
    PlanExercises.table,
    const PlanExercise(
      id: 'pushOwn',
      planId: 'push',
      exerciseId: 'own',
      position: 9,
      sets: 3,
      target: Effort(weightGrams: 20000, reps: 12),
      restSeconds: 90,
    ),
  );
}

Future<void> addOwn(
  Writer writer, {
  required String id,
  bool longNames = false,
}) async {
  await writer.add(
    Exercises.table,
    Exercise(
      id: id,
      ownName: longNames
          ? 'Kabelzugschulterdrücken einarmig sitzend'
          : 'Cable press, one arm',
      kind: ExerciseKind.weightAndReps,
    ),
  );
  await writer.add(
    MuscleUses.ofExercises,
    MuscleUse(id, TrainedMuscle.chest, MuscleRole.main),
  );
}

const _own = OwnShared(
  name: 'Landmine press',
  kind: ExerciseKind.weightAndReps,
  muscles: {TrainedMuscle.chest: MuscleRole.main},
);

final _pyramid = SharedPlan('Push', [
  SharedExercise(
    const ListedShared('bench_press'),
    goals: SetGoals.each(const [
      Effort(weightGrams: 60000, reps: 12),
      Effort(weightGrams: 70000, reps: 10),
      Effort(weightGrams: 80000, reps: 8),
    ]),
    restSeconds: 120,
  ),
  const SharedExercise(
    _own,
    goals: SetGoals.same(3, Effort(weightGrams: 40000, reps: 10)),
    restSeconds: 90,
  ),
]);

const _legs = SharedPlan('Leg day', [
  SharedExercise(
    ListedShared('squat'),
    goals: SetGoals.same(5, Effort(weightGrams: 100000, reps: 5)),
    restSeconds: 180,
  ),
  SharedExercise(
    ListedShared('plank'),
    goals: SetGoals.same(3, Effort(seconds: 45)),
    restSeconds: 60,
  ),
]);

/// What a friend has shared: a single plan, or a folder.
final friendsPlan = SharedPlans(plans: [_pyramid]);
final friendsFolder = SharedPlans(
  folder: 'Winter bulk',
  plans: [_pyramid, _legs],
);
const friendsLongNames = SharedPlans(
  folder: 'Push Pull Legs, Ganzkörpertraining Fitnessstudio Winterhalbjahr',
  plans: [
    SharedPlan('Oberkörperkräftigung mit Schulterdrücken am Morgen', [
      SharedExercise(
        OwnShared(
          name: 'Kabelzugschulterdrücken einarmig sitzend',
          kind: ExerciseKind.weightAndReps,
          muscles: {TrainedMuscle.chest: MuscleRole.main},
        ),
        goals: SetGoals.same(3, Effort(weightGrams: 142500, reps: 12)),
        restSeconds: 150,
      ),
    ]),
  ],
);

final _bytes = Expando<Uint8List>();

/// As the file that holds them.
Uint8List fileOf(SharedPlans plans) => _bytes[plans] ??= writeShared(plans);

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}
