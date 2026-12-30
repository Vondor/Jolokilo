// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/exercises/known_exercise.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/plan_content.dart';
import '../../domain/plans/starter_plans.dart';
import '../../domain/workout/effort_rules.dart';
import '../columns.dart';
import '../database.dart';
import '../exercises/exercise_library.dart';
import '../exercises/exercise_list.dart';
import '../new_id.dart';
import '../tables.dart';
import 'plan_store.dart';

/// The exercises inside a plan. Workouts have their own copies, so nothing here
/// touches one, not even the one that is running.
final class PlanEditor {
  const PlanEditor(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// Null if there is no such plan or it is in the bin.
  Future<PlanContent?> read(String planId, ExerciseList list) async {
    final (plan, rows) = await _database.readTogether(
      (reader) async => (
        await reader.one(Plans.table, planId),
        await _exercisesOf(reader, planId),
      ),
    );
    if (plan == null || plan.deletion != null) return null;
    final known = <String, KnownExercise>{};
    for (final id in {for (final row in rows) row.exerciseId}) {
      known[id] = (await _database.knownExercise(id, list))!;
    }
    return PlanContent(plan, [
      for (final row in rows) PlannedExercise(row, known[row.exerciseId]!),
    ]);
  }

  /// One exercise of a plan and the names of the other plans that have it too,
  /// without those in the archive. Null if it is not in the plan any more.
  Future<({PlannedExercise it, List<String> otherPlans})?> readExercise(
    String id,
    ExerciseList list,
  ) async {
    final (row, others) = await _database.readTogether((reader) async {
      final row = await reader.one(PlanExercises.table, id);
      return (row, row == null ? <_Other>[] : await _others(reader, row));
    });
    if (row == null) return null;
    final exercise = await _database.knownExercise(row.exerciseId, list);
    return (
      it: PlannedExercise(row, exercise!),
      otherPlans: [
        ...{for (final it in others) it.planId: it.planName}.values,
      ],
    );
  }

  /// Puts the exercise at the end of the plan. [id] is a new one from [newId].
  Future<void> addExercise(
    String planId,
    String exerciseId, {
    required String id,
  }) => _database.write((writer) async {
    final exercise = (await writer.one(Exercises.table, exerciseId))!;
    final first = firstNumbers(exercise.kind);
    await addPlanExercise(
      writer,
      id: id,
      planId: planId,
      exerciseId: exerciseId,
      position: (await writer.sql(
        'SELECT coalesce(max(position) + 1, 0) AS place '
        'FROM plan_exercise WHERE plan_id = ?',
        [planId],
      )).single.value(const Field('place')),
      sets: first.sets,
      target: first.target,
      restSeconds: first.restSeconds,
    );
  });

  Future<Undo> removeExercise(String id) => _database.write((writer) async {
    final old = await writer.one(PlanExercises.table, id);
    // Erasing takes the way back to this place from a test.
    final tests = await writer.all(
      ProgressTests.table,
      where: [ProgressTests.planExerciseId(id)],
    );
    await writer.erase(PlanExercises.table, id);
    return () async {
      if (old == null) return;
      await _database.write((writer) async {
        if (await writer.one(PlanExercises.table, id) != null) return;
        final exercise = await writer.one(Exercises.table, old.exerciseId);
        if (exercise == null || (exercise.deletion?.isErased ?? false)) {
          throw StateError('The exercise was erased');
        }
        // The switch may have been changed meanwhile.
        final others = await _rowsOf(writer, old.exerciseId);
        await writer.add(PlanExercises.table, old);
        for (final test in tests) {
          if (await writer.one(ProgressTests.table, test.id) == null) continue;
          await writer.change(ProgressTests.table, test.id, [
            ProgressTests.planExerciseId(id),
          ]);
        }
        if (others.firstOrNull case final other?) {
          await _switchAll(writer, old.exerciseId, on: other.weightInAllPlans);
        }
      });
    };
  });

  /// Puts the exercises of a plan in the order of [ids].
  Future<void> sortExercises(String planId, List<String> ids) =>
      _database.write((writer) async {
        final rows = await _exercisesOf(writer, planId);
        final order = [
          for (final id in ids)
            if (rows.any((it) => it.id == id)) id,
          // One that came in the meantime.
          for (final it in rows)
            if (!ids.contains(it.id)) it.id,
        ];
        for (final (position, id) in order.indexed) {
          await writer.change(PlanExercises.table, id, [
            PlanExercises.position(position),
          ]);
        }
      });

  /// Stores the numbers of [wanted]; its place and its times are left alone.
  ///
  /// The switch for the weight belongs to the exercise, so all its rows say the
  /// same, also a second one in the plan and those in the archive and the bin.
  /// When it is on, a weight that went up, or the weight at the moment it is switched on,
  /// goes into every other plan with a lower one. It never lowers one, and
  /// the weights in the archive and the bin stay as they are. If another plan has the
  /// exercise twice, only the heavier one follows: the lighter one is meant to
  /// be light.
  ///
  /// Returns every changed row as it was. Give them to [putBack] to undo, or as
  /// [startFrom] to store again as if the last time had not happened.
  Future<List<PlanExercise>> changeExercise(
    PlanExercise wanted, {
    List<PlanExercise> startFrom = const [],
  }) {
    final now = _now().utc;
    return _database.write((writer) async {
      await _putBack(writer, startFrom);
      final old = await writer.one(PlanExercises.table, wanted.id);
      if (old == null) return const [];
      final before = [old];
      final weight = wanted.target.weightGrams;
      final oldWeight = old.target.weightGrams;
      final inAll = wanted.weightInAllPlans;
      final isSwitched = inAll != old.weightInAllPlans;
      final goesUp = weight != null && weight > (oldWeight ?? -1);
      await writer.change(PlanExercises.table, old.id, [
        PlanExercises.sets(wanted.sets),
        PlanExercises.target(wanted.target),
        PlanExercises.restSeconds(wanted.restSeconds),
        if (!wanted.target.isSameAs(old.target))
          PlanExercises.numbersChanged(now),
      ]);

      final others = await _others(writer, old);
      final heaviest = <String, int>{};
      for (final (:planId, planName: _, :row) in others) {
        final its = row.target.weightGrams ?? -1;
        if (its >= (heaviest[planId] ?? -1)) heaviest[planId] = its;
      }
      for (final (:planId, planName: _, :row) in others) {
        final its = row.target.weightGrams ?? -1;
        final follows =
            inAll &&
            weight != null &&
            (goesUp || isSwitched) &&
            its == heaviest[planId] &&
            its < weight;
        if (!follows) continue;
        before.add(row);
        await writer.change(PlanExercises.table, row.id, [
          PlanExercises.target(
            Effort(
              weightGrams: weight,
              reps: row.target.reps,
              seconds: row.target.seconds,
            ),
          ),
          PlanExercises.numbersChanged(now),
        ]);
      }
      await _switchAll(writer, old.exerciseId, on: inAll);
      return before;
    });
  }

  /// Takes a [changeExercise] back.
  Future<void> putBack(List<PlanExercise> rows) =>
      _database.write((writer) => _putBack(writer, rows));

  /// Every row of the exercise, wherever its plan is.
  static Future<void> _switchAll(
    Writer writer,
    String exerciseId, {
    required bool on,
  }) async {
    for (final row in await _rowsOf(writer, exerciseId)) {
      if (row.weightInAllPlans == on) continue;
      await writer.change(PlanExercises.table, row.id, [
        PlanExercises.weightInAllPlans(on),
      ]);
    }
  }

  static Future<void> _putBack(Writer writer, List<PlanExercise> rows) async {
    for (final row in rows) {
      if (await writer.one(PlanExercises.table, row.id) == null) continue;
      await writer.change(PlanExercises.table, row.id, [
        PlanExercises.sets(row.sets),
        PlanExercises.target(row.target),
        PlanExercises.restSeconds(row.restSeconds),
        PlanExercises.numbersChanged(row.numbersChanged),
      ]);
      await _switchAll(writer, row.exerciseId, on: row.weightInAllPlans);
    }
  }

  static Future<List<PlanExercise>> _exercisesOf(
    Reader reader,
    String planId,
  ) => reader.all(
    PlanExercises.table,
    where: [PlanExercises.planId(planId)],
    // The same order as when a workout starts.
    orderBy: 'position, rowid',
  );

  static Future<List<_Other>> _others(Reader reader, PlanExercise row) =>
      _elsewhere(reader, row.exerciseId, notIn: row.planId);
}

Future<List<PlanExercise>> _rowsOf(Reader reader, String exerciseId) => reader
    .all(PlanExercises.table, where: [PlanExercises.exerciseId(exerciseId)]);

typedef _Other = ({String planId, String planName, PlanExercise row});

/// The exercise in every plan that is in use, except [notIn].
Future<List<_Other>> _elsewhere(
  Reader reader,
  String exerciseId, {
  required String notIn,
}) async => [
  for (final row in await reader.sql(
    'SELECT plan_exercise.*, plan.name AS plan_name '
    'FROM plan_exercise JOIN plan ON plan.id = plan_exercise.plan_id '
    'WHERE exercise_id = ? AND plan.id != ? '
    'AND archived_utc_ms IS NULL AND deleted_utc_ms IS NULL '
    'ORDER BY plan.position, plan.created_utc_ms, plan.id',
    [exerciseId, notIn],
  ))
    (
      planId: row.value(PlanExercises.planId),
      planName: row.value(const Field('plan_name')),
      row: PlanExercises.table.recordOf(row),
    ),
];

/// Adds one row to a plan. If the user has "Use this weight in all my plans" on
/// for the exercise, this plan takes part with the heaviest weight so far.
Future<void> addPlanExercise(
  Writer writer, {
  required String id,
  required String planId,
  required String exerciseId,
  required int position,
  required int sets,
  required Effort target,
  required int restSeconds,
}) async {
  final isOn = (await _rowsOf(
    writer,
    exerciseId,
  )).any((it) => it.weightInAllPlans);
  final shared = [
    if (isOn)
      for (final it in await _elsewhere(writer, exerciseId, notIn: planId))
        it.row.target.weightGrams,
  ];
  final weights = [...shared.nonNulls]..sort();
  await writer.add(
    PlanExercises.table,
    PlanExercise(
      id: id,
      planId: planId,
      exerciseId: exerciseId,
      position: position,
      sets: sets,
      target: Effort(
        weightGrams: weights.lastOrNull,
        reps: target.reps,
        seconds: target.seconds,
      ),
      restSeconds: restSeconds,
      weightInAllPlans: isOn,
    ),
  );
}
