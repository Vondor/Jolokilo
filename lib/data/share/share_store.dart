// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/choices.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/set_goals.dart';
import '../../domain/plans/starter_plans.dart';
import '../../domain/share/shared_plans.dart';
import '../columns.dart';
import '../database.dart';
import '../new_id.dart';
import '../plans/plan_editor.dart';
import '../plans/plan_goals.dart';
import '../plans/plan_store.dart';
import '../tables.dart';

/// Takes plans out of the database for a file, and puts those of a file in.
final class ShareStore {
  const ShareStore(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// Null if there is no such plan or it is in the bin.
  Future<SharedPlans?> plan(String id) =>
      _database.readTogether((reader) async {
        final plan = await reader.one(Plans.table, id);
        if (plan == null || plan.deletion != null) return null;
        return SharedPlans(plans: await _plansOf(reader, [plan]));
      });

  /// With its plans in their order, without those in the archive. Null if there
  /// is no such folder or it is in the bin.
  Future<SharedPlans?> folder(String id) =>
      _database.readTogether((reader) async {
        final folder = await reader.one(Folders.table, id);
        if (folder == null || folder.deletion != null) return null;
        return SharedPlans(
          folder: folder.name,
          plans: await _plansOf(
            reader,
            await reader.all(
              Plans.table,
              where: [Plans.folderId(id), Plans.archived(null)],
              orderBy: 'position, created_utc_ms, id',
            ),
          ),
        );
      });

  /// The app's exercises on this phone by their key, for `readShared`.
  Future<Map<String, ExerciseKind>> kinds() async => {
    for (final it in await _database.read.all(Exercises.table))
      if (!it.isOwn) it.id: it.kind,
  };

  /// What [add] would do now: the name the folder or the single plan gets, and
  /// the exercises that would be new.
  Future<({String name, List<OwnShared> newExercises})> look(
    SharedPlans plans,
  ) => _database.readTogether((reader) async {
    final there = await _ownExercises(reader);
    return (
      name: await _nameFor(reader, plans),
      newExercises: [
        for (final it in plans.ownExercises)
          if (!there.containsKey(it)) it,
      ],
    );
  });

  /// Stores [plans] beside what is there: all of it or nothing. A folder comes
  /// at the end of the folders and is marked "Training now" only if no other
  /// one is, which `current` says. A single plan goes to those without a
  /// folder. Nothing that was there changes; a name that is taken gets a
  /// number.
  ///
  /// `undo` takes exactly this back, see [_takeBack].
  Future<({Undo undo, String name, bool current})> add(
    SharedPlans plans,
  ) async {
    final now = _now().utc;
    final (added, name, current) = await _database.write((writer) async {
      final name = await _nameFor(writer, plans);
      final there = await _ownExercises(writer);
      final newExercises = <String>[];
      for (final it in plans.ownExercises) {
        if (there.containsKey(it)) continue;
        final id = there[it] = newId();
        newExercises.add(id);
        await writer.add(
          Exercises.table,
          Exercise(id: id, ownName: it.name, kind: it.kind),
        );
        await writer.addAll(MuscleUses.ofExercises, [
          for (final MapEntry(:key, :value) in it.muscles.entries)
            MuscleUse(id, key, value),
        ]);
      }

      // As for every new exercise in a plan: if the user has "Use this weight in
      // all my plans" on, it comes with that weight. Asked once for each
      // exercise and before anything is added: a file can have the same one a
      // thousand times.
      final weights = {
        for (final id in {
          for (final plan in plans.plans)
            for (final it in plan.exercises)
              switch (it.exercise) {
                ListedShared(:final key) => key,
                final OwnShared own => there[own]!,
              },
        })
          id: await weightForNew(writer, id),
      };

      final folderId = plans.folder == null ? null : newId();
      final isCurrent =
          folderId != null &&
          (await writer.all(
            Folders.table,
            where: [Folders.isCurrent(true)],
          )).isEmpty;
      if (folderId != null) {
        await writer.add(
          Folders.table,
          Folder(
            id: folderId,
            name: name,
            isCurrent: isCurrent,
            position: await PlanStore.endOf(writer, 'folder'),
          ),
        );
      }
      final first = await PlanStore.endOfPlans(writer, folderId);
      final planIds = <String>[];
      for (final (index, plan) in plans.plans.indexed) {
        final planId = newId();
        planIds.add(planId);
        await writer.add(
          Plans.table,
          Plan(
            id: planId,
            folderId: folderId,
            name: folderId == null ? name : plan.name,
            position: first + index,
            created: now,
          ),
        );
        for (final (position, it) in plan.exercises.indexed) {
          final exerciseId = switch (it.exercise) {
            ListedShared(:final key) => key,
            final OwnShared own => there[own]!,
          };
          final (:isOn, :grams) = weights[exerciseId]!;
          final goals = it.goals;
          // Weights of the sender, or sets that differ, say what they mean.
          final isMine =
              grams != null &&
              !goals.differ &&
              goals.target.weightGrams == null;
          await writer.addWithGoals(
            PlanExercise(
              id: newId(),
              planId: planId,
              exerciseId: exerciseId,
              position: position,
              sets: goals.sets,
              target: goals.target,
              restSeconds: it.restSeconds,
              weightInAllPlans: isOn,
              // By this the app knows that a weight is not the user's, see
              // [weightForNew].
              numbersChanged: goals.each.any((it) => it.weightGrams != null)
                  ? PlanExercise.byFriend
                  : null,
            ),
            isMine
                ? SetGoals.same(
                    goals.sets,
                    Effort(
                      weightGrams: grams,
                      reps: goals.target.reps,
                      seconds: goals.target.seconds,
                    ),
                  )
                : goals,
          );
        }
      }
      final added = _Added(folderId, planIds, newExercises);
      await added.remember(writer);
      return (added, name, isCurrent);
    });
    return (
      undo: () => _database.write((writer) => _takeBack(writer, added)),
      name: name,
      current: current,
    );
  }

  /// If the user has done nothing with it since, everything is erased, as if
  /// it had never come; the file is still where it was. Otherwise the plans go
  /// to the bin, where they can be found for four weeks. A folder that has
  /// something else in it by then stays, and so does an exercise that a plan
  /// or a workout uses.
  Future<void> _takeBack(Writer writer, _Added added) async {
    final deletion = Deletion(_now().utc);
    final plans = [
      for (final id in added.plans)
        if (await writer.one(Plans.table, id) case final plan?
            when plan.deletion == null)
          plan,
    ];
    final isUntouched =
        plans.length == added.plans.length && await added.isAsAdded(writer);
    final folderId = added.folder;
    final folder = folderId == null
        ? null
        : await writer.one(Folders.table, folderId);
    final hasOthers =
        folder != null &&
        (await writer.all(
          Plans.table,
          where: [Plans.folderId(folderId)],
          bin: Bin.included,
        )).any((it) => !added.plans.contains(it.id));
    final withFolder = folder != null && folder.deletion == null && !hasOthers;

    for (final Plan(:id, folderId: itsFolder) in plans) {
      if (isUntouched) {
        await writer.erase(Plans.table, id);
      } else {
        await writer.change(Plans.table, id, [
          Plans.deletion(
            withFolder && itsFolder == folderId
                ? Deletion(deletion.time, withId: folderId)
                : deletion,
          ),
        ]);
      }
    }
    if (withFolder) {
      if (isUntouched) {
        await writer.erase(Folders.table, folderId!);
      } else {
        await writer.change(Folders.table, folderId!, [
          Folders.isCurrent(false),
          Folders.deletion(deletion),
        ]);
      }
    }
    for (final id in added.exercises) {
      final exercise = await writer.one(Exercises.table, id);
      if (exercise == null || exercise.deletion != null) continue;
      final Row(:columns) = (await writer.sql(
        '''
SELECT
  (SELECT count(*) FROM workout_exercise WHERE exercise_id = ?1)
    + (SELECT count(*) FROM plan_exercise e JOIN plan p ON p.id = e.plan_id
      WHERE e.exercise_id = ?1 AND p.deleted_utc_ms IS NULL) AS used,
  (SELECT count(*) FROM plan_exercise WHERE exercise_id = ?1) AS in_plans''',
        [id],
      )).single;
      if (columns['used'] != 0) continue;
      if (columns['in_plans'] == 0 &&
          await added.isExerciseAsAdded(writer, id)) {
        await writer.erase(Exercises.table, id);
      } else {
        await writer.change(Exercises.table, id, [
          Exercises.deletion(deletion),
        ]);
      }
    }
  }

  static Future<List<SharedPlan>> _plansOf(
    Reader reader,
    List<Plan> plans,
  ) async {
    final exercises = <String, (ExerciseShared, ExerciseKind)>{};
    Future<(ExerciseShared, ExerciseKind)> exerciseOf(String id) async {
      final it = (await reader.one(Exercises.table, id))!;
      return (it.isOwn ? await _own(reader, it) : ListedShared(it.id), it.kind);
    }

    Future<SharedExercise> shared(PlanExercise row) async {
      final (exercise, kind) = exercises[row.exerciseId] ??= await exerciseOf(
        row.exerciseId,
      );
      final (row: _, :goals) = await reader.withGoals(row);
      return SharedExercise(
        exercise,
        goals: SetGoals.each([for (final it in goals.each) _fit(it, kind)]),
        restSeconds: row.restSeconds,
      );
    }

    return [
      for (final plan in plans)
        SharedPlan(plan.name, [
          for (final row in await reader.all(
            PlanExercises.table,
            where: [PlanExercises.planId(plan.id)],
            orderBy: 'position, rowid',
          ))
            await shared(row),
        ]),
    ];
  }

  /// The database takes any numbers for any exercise, and a new list of the app
  /// can change how one is counted. A file only takes those that fit.
  static Effort _fit(Effort goal, ExerciseKind kind) {
    final first = firstNumbers(kind).target;
    return switch (kind) {
      ExerciseKind.weightAndReps => Effort(
        weightGrams: goal.weightGrams,
        reps: goal.reps ?? first.reps,
      ),
      ExerciseKind.reps => Effort(reps: goal.reps ?? first.reps),
      ExerciseKind.seconds => Effort(seconds: goal.seconds ?? first.seconds),
    };
  }

  /// With the name as a file has it, so that one that went out and came back
  /// is known again.
  static Future<OwnShared> _own(Reader reader, Exercise exercise) async =>
      OwnShared(
        name: shareableName(exercise.ownName!),
        kind: exercise.kind,
        muscles: {
          for (final it in await reader.all(
            MuscleUses.ofExercises,
            where: [
              {MuscleUses.ofExercises.key: exercise.id},
            ],
          ))
            it.muscle: it.role,
        },
      );

  /// The user's own exercises outside the bin, with their ids.
  static Future<Map<OwnShared, String>> _ownExercises(Reader reader) async => {
    for (final it in await reader.all(Exercises.table))
      if (it.isOwn) await _own(reader, it): it.id,
  };

  static Future<String> _nameFor(Reader reader, SharedPlans plans) async =>
      switch (plans.folder) {
        final folder? => PlanStore.freeName(folder, [
          for (final it in await reader.all(Folders.table)) it.name,
        ]),
        null => PlanStore.freeName(plans.plans.single.name, [
          for (final it in await reader.all(Plans.table)) it.name,
        ]),
      };
}

/// What one [ShareStore.add] stored.
final class _Added {
  _Added(this.folder, this.plans, this.exercises);

  final String? folder;
  final List<String> plans;

  /// Only those that are new.
  final List<String> exercises;

  final _content = <String, String>{};

  Future<void> remember(Reader reader) async {
    if (folder case final id?) _content[id] = await _folderOf(reader, id);
    for (final id in plans) {
      _content[id] = await _contentOf(reader, id);
    }
    for (final id in exercises) {
      _content[id] = await _exerciseOf(reader, id);
    }
  }

  Future<bool> isAsAdded(Reader reader) async {
    if (folder case final id?) {
      if (await _folderOf(reader, id) != _content[id]) return false;
    }
    for (final id in plans) {
      if (await _contentOf(reader, id) != _content[id]) return false;
    }
    return true;
  }

  Future<bool> isExerciseAsAdded(Reader reader, String id) async =>
      await _exerciseOf(reader, id) == _content[id];

  static Future<String> _folderOf(Reader reader, String id) => _lines(reader, [
    'SELECT name, is_current, deleted_utc_ms FROM folder WHERE id = ?',
    // Also those with a plan that is no longer in it: erasing the folder would
    // take the way back to it from them.
    'SELECT count(*) FROM workout WHERE folder_id = ?',
  ], id);

  /// Everything of a plan but its place in the list, which moves along with
  /// others, and whether a workout was made with it.
  static Future<String> _contentOf(Reader reader, String id) => _lines(reader, [
    'SELECT folder_id, name, times_per_week, archived_utc_ms FROM plan '
        'WHERE id = ?',
    'SELECT * FROM plan_exercise WHERE plan_id = ? ORDER BY id',
    'SELECT g.* FROM plan_set_goal g JOIN plan_exercise e '
        'ON e.id = g.plan_exercise_id WHERE e.plan_id = ? '
        'ORDER BY g.plan_exercise_id, g.position',
    'SELECT count(*) FROM workout WHERE plan_id = ?',
  ], id);

  static Future<String> _exerciseOf(Reader reader, String id) =>
      _lines(reader, [
        'SELECT own_name, kind FROM exercise WHERE id = ?',
        'SELECT muscle, role FROM exercise_muscle WHERE exercise_id = ? '
            'ORDER BY muscle',
      ], id);

  static Future<String> _lines(
    Reader reader,
    List<String> questions,
    String id,
  ) async => [
    for (final question in questions)
      for (final row in await reader.sql(question, [id])) '${row.columns}',
  ].join('\n');
}
