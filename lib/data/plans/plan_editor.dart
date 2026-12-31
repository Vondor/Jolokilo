// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import '../../domain/exercises/known_exercise.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/plan_content.dart';
import '../../domain/plans/set_goals.dart';
import '../../domain/plans/starter_plans.dart';
import '../columns.dart';
import '../database.dart';
import '../exercises/exercise_library.dart';
import '../exercises/exercise_list.dart';
import '../new_id.dart';
import '../tables.dart';
import 'plan_goals.dart';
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
        [
          for (final row in await _exercisesOf(reader, planId))
            await reader.withGoals(row),
        ],
      ),
    );
    if (plan == null || plan.deletion != null) return null;
    final known = <String, KnownExercise>{};
    for (final id in {for (final it in rows) it.row.exerciseId}) {
      known[id] = (await _database.knownExercise(id, list))!;
    }
    return PlanContent(plan, [
      for (final (:row, :goals) in rows)
        PlannedExercise(row, known[row.exerciseId]!, goals: goals),
    ]);
  }

  /// One exercise of a plan and the names of the other plans that have it too,
  /// without those in the archive. Null if it is not in the plan any more.
  Future<({PlannedExercise it, List<String> otherPlans})?> readExercise(
    String id,
    ExerciseList list,
  ) async {
    final (found, others) = await _database.readTogether((reader) async {
      final row = await reader.one(PlanExercises.table, id);
      return row == null
          ? (null, <_Other>[])
          : (await reader.withGoals(row), await _others(reader, row));
    });
    if (found == null) return null;
    final (:row, :goals) = found;
    final exercise = await _database.knownExercise(row.exerciseId, list);
    return (
      it: PlannedExercise(row, exercise!, goals: goals),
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
    final putBack = await _take(writer, id);
    return () => _database.write(putBack);
  });

  /// Puts another exercise in the places [ids], with as many sets and as much
  /// rest. The repetitions or seconds stay if it logs the same kind of numbers.
  /// The weight does not: that of the old one says nothing about the new one.
  /// A place that is gone by now is left out. Null if none is left.
  Future<Undo?> swapExercise(List<String> ids, String exerciseId) =>
      _database.write((writer) async {
        final exercise = await writer.one(Exercises.table, exerciseId);
        if (exercise == null || exercise.deletion != null) return null;
        final undo = <Future<void> Function(Writer writer)>[];
        for (final id in ids) {
          final old = await writer.one(PlanExercises.table, id);
          if (old == null || old.exerciseId == exerciseId) continue;
          final was = await writer.one(Exercises.table, old.exerciseId);
          final putBack = await _take(writer, id);
          final added = newId();
          await addPlanExercise(
            writer,
            id: added,
            planId: old.planId,
            exerciseId: exerciseId,
            position: old.position,
            sets: old.sets,
            target: was?.kind == exercise.kind
                ? Effort(reps: old.target.reps, seconds: old.target.seconds)
                : firstNumbers(exercise.kind).target,
            restSeconds: old.restSeconds,
          );
          undo.add((Writer writer) async {
            await writer.erase(PlanExercises.table, added);
            await putBack(writer);
          });
        }
        if (undo.isEmpty) return null;
        return () => _database.write((writer) async {
          for (final it in undo) {
            await it(writer);
          }
        });
      });

  /// Takes a place out of its plan. The answer puts it back.
  static Future<Future<void> Function(Writer writer)> _take(
    Writer writer,
    String id,
  ) async {
    final old = await writer.one(PlanExercises.table, id);
    final goals = await writer.goalRowsOf(id);
    // Erasing takes the way back to this place from a test.
    final tests = await writer.all(
      ProgressTests.table,
      where: [ProgressTests.planExerciseId(id)],
    );
    await writer.erase(PlanExercises.table, id);
    return (Writer writer) async {
      if (old == null) return;
      if (await writer.one(PlanExercises.table, id) != null) return;
      final exercise = await writer.one(Exercises.table, old.exerciseId);
      if (exercise == null || (exercise.deletion?.isErased ?? false)) {
        throw StateError('The exercise was erased');
      }
      // The switch may have been changed meanwhile.
      final others = await _rowsOf(writer, old.exerciseId);
      await writer.add(PlanExercises.table, old);
      for (final it in goals) {
        await writer.add(SetGoalRows.ofPlans, it);
      }
      for (final test in tests) {
        if (await writer.one(ProgressTests.table, test.id) == null) continue;
        await writer.change(ProgressTests.table, test.id, [
          ProgressTests.planExerciseId(id),
        ]);
      }
      if (others.firstOrNull case final other?) {
        await _switchAll(writer, old.exerciseId, on: other.weightInAllPlans);
      }
    };
  }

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
  /// [goals] says what each set asks for and then counts instead of the sets
  /// and the target of [wanted]. Without it these two are all that is new: if
  /// the sets differ, see [SetGoals.changedTo] for what happens to the others.
  ///
  /// The switch for the weight belongs to the exercise, so all its rows say the
  /// same, also a second one in the plan and those in the archive and the bin.
  /// When it is on, a weight that went up, or the weight at the moment it is switched on,
  /// goes into every other plan with a lower one. It never lowers one, and
  /// the weights in the archive and the bin stay as they are. If another plan has the
  /// exercise twice, only the heavier one follows: the lighter one is meant to
  /// be light.
  ///
  /// An exercise whose sets differ has no single weight, so its weights neither
  /// go into other plans nor are they changed from there. Beside it in a plan,
  /// a lighter one is still the lighter one. It takes part again as soon as all
  /// its sets are the same; that is like switching it on.
  ///
  /// Returns every changed row as it was. Give them to [putBack] to undo, or as
  /// [startFrom] to store again as if the last time had not happened.
  Future<List<PlanRow>> changeExercise(
    PlanExercise wanted, {
    SetGoals? goals,
    List<PlanRow> startFrom = const [],
  }) {
    final now = _now().utc;
    return _database.write((writer) async {
      await _putBack(writer, startFrom);
      final old = await writer.one(PlanExercises.table, wanted.id);
      if (old == null) return const [];
      final oldGoals = (await writer.withGoals(old)).goals;
      final before = [(row: old, goals: oldGoals)];
      final newGoals =
          goals ?? oldGoals.changedTo(sets: wanted.sets, target: wanted.target);
      final weight = newGoals.target.weightGrams;
      final oldWeight = old.target.weightGrams;
      final inAll = wanted.weightInAllPlans;
      final takesPart = inAll && !newGoals.differ;
      final tookPart = old.weightInAllPlans && !oldGoals.differ;
      final goesUp = weight != null && weight > (oldWeight ?? -1);
      await writer.setGoals(old.id, newGoals);
      await writer.change(PlanExercises.table, old.id, [
        PlanExercises.restSeconds(wanted.restSeconds),
        // One set more or less alone changes no goal. Whoever wants the weight
        // of somebody else's plan in all plans makes it his own.
        if (!newGoals.isSameAs(oldGoals.withSets(newGoals.sets)) ||
            takesPart && !tookPart && old.hasFriendsWeight)
          PlanExercises.numbersChanged(now),
      ]);

      final others = await _others(writer, old);
      final heaviest = _heaviest(others);
      for (final (:planId, planName: _, :row) in others) {
        final its = row.target.weightGrams ?? -1;
        final follows =
            takesPart &&
            weight != null &&
            (goesUp || !tookPart) &&
            its == heaviest[planId] &&
            its < weight;
        if (!follows) continue;
        final other = await writer.withGoals(row);
        if (other.goals.differ) continue;
        before.add(other);
        // Not only the target, so that no row of a single set is left over.
        await writer.setGoals(
          row.id,
          SetGoals.same(
            row.sets,
            Effort(
              weightGrams: weight,
              reps: row.target.reps,
              seconds: row.target.seconds,
            ),
          ),
        );
        await writer.change(PlanExercises.table, row.id, [
          PlanExercises.numbersChanged(now),
        ]);
      }
      await _switchAll(writer, old.exerciseId, on: inAll);
      return before;
    });
  }

  /// Takes a [changeExercise] back.
  Future<void> putBack(List<PlanRow> rows) =>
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

  static Future<void> _putBack(Writer writer, List<PlanRow> rows) async {
    for (final (:row, :goals) in rows) {
      if (await writer.one(PlanExercises.table, row.id) == null) continue;
      await writer.setGoals(row.id, goals);
      await writer.change(PlanExercises.table, row.id, [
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

/// The heaviest weight of the exercise by the id of the plan, -1 for none.
Map<String, int> _heaviest(List<_Other> others) {
  final heaviest = <String, int>{};
  for (final (:planId, planName: _, :row) in others) {
    heaviest[planId] = max(
      heaviest[planId] ?? -1,
      row.target.weightGrams ?? -1,
    );
  }
  return heaviest;
}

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

/// What "Use this weight in all my plans" means for a new place of an exercise:
/// whether it is on, and the weight the place gets.
typedef WeightForNew = ({bool isOn, int? grams});

/// The heaviest weight so far, outside the plan [notIn]. As in
/// [PlanEditor.changeExercise], only the heaviest place in each plan counts,
/// and where its sets differ there is no such weight: a lighter place beside a
/// pyramid is meant to be light.
///
/// A weight that came with a file from somebody else counts for nothing here,
/// see [PlanExercise.byFriend].
Future<WeightForNew> weightForNew(
  Reader reader,
  String exerciseId, {
  String notIn = '',
}) async {
  final isOn = (await _rowsOf(
    reader,
    exerciseId,
  )).any((it) => it.weightInAllPlans);
  if (!isOn) return (isOn: false, grams: null);
  final others = [
    for (final it in await _elsewhere(reader, exerciseId, notIn: notIn))
      if (!it.row.hasFriendsWeight) it,
  ];
  final heaviest = _heaviest(others);
  int? grams;
  for (final (:planId, planName: _, :row) in others) {
    final its = row.target.weightGrams;
    if (its == null || its <= (grams ?? -1) || its != heaviest[planId]) {
      continue;
    }
    if ((await reader.withGoals(row)).goals.differ) continue;
    grams = its;
  }
  return (isOn: true, grams: grams);
}

/// Adds one row to a plan. If the user has "Use this weight in all my plans" on
/// for the exercise, this plan takes part, see [weightForNew].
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
  final (:isOn, :grams) = await weightForNew(writer, exerciseId, notIn: planId);
  await writer.add(
    PlanExercises.table,
    PlanExercise(
      id: id,
      planId: planId,
      exerciseId: exerciseId,
      position: position,
      sets: sets,
      target: Effort(
        weightGrams: grams,
        reps: target.reps,
        seconds: target.seconds,
      ),
      restSeconds: restSeconds,
      weightInAllPlans: isOn,
    ),
  );
}
