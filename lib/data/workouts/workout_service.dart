// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/choices.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/workout/effort_rules.dart';
import '../../domain/workout/times.dart';
import '../../domain/workout/workout_view.dart';
import '../database.dart';
import '../database_opener.dart';
import '../new_id.dart';
import '../plans/plan_goals.dart';
import '../tables.dart';
import 'workout_queries.dart';

/// What the user says about a set, in the app, on the notification or on the
/// watch.
final class SetEntry {
  const SetEntry(this.done, {this.warmupByUser, this.note});

  /// The entry behind a stored set. `change(old.id, SetEntry.of(old))` takes a
  /// correction back.
  SetEntry.of(LoggedSet set)
    : this(set.done, warmupByUser: set.warmupByUser, note: set.note);

  final Effort done;

  /// Null if the user didn't say; then the app computes it.
  final bool? warmupByUser;
  final String? note;
}

sealed class StartOutcome {
  const StartOutcome();
}

final class WorkoutStarted extends StartOutcome {
  const WorkoutStarted(this.workoutId);
  final String workoutId;
}

/// A workout with sets isn't finished; nothing was started. It has to be
/// continued or finished first.
final class AlreadyRunning extends StartOutcome {
  const AlreadyRunning(this.workoutId);
  final String workoutId;
}

/// The plan has no exercises, or it is in the bin.
final class NothingToStart extends StartOutcome {
  const NothingToStart();
}

sealed class LogOutcome {
  const LogOutcome();
}

final class SetStored extends LogOutcome {
  const SetStored(this.set, {this.rest});
  final LoggedSet set;

  /// The rest that started with it.
  final RunningRest? rest;
}

/// This place was used before, so nothing was stored: the same set was already
/// logged, for example by the notification. Read the workout again and show
/// it. [stored] is what is there, perhaps with other numbers, or in the bin if
/// the user removed it since.
final class SetWasThere extends LogOutcome {
  const SetWasThere(this.stored);
  final LoggedSet stored;
}

/// The workout is finished or gone, so nothing was stored. Say so.
final class WorkoutIsOver extends LogOutcome {
  const WorkoutIsOver();
}

/// What the notification said is not what comes next any more, so nothing was
/// stored.
final class NotNextAnyMore extends LogOutcome {
  const NotNextAnyMore();
}

enum FinishOutcome {
  saved,

  /// No set was done, so there is no workout to keep.
  nothingToSave,
}

/// Everything that happens to a workout, for the screens, the notification and
/// the watch alike. Each call is one write: when it comes back, it is stored
/// for good, also if the app is killed right after.
///
/// Show a workout from [running] or [workout], and read it again whenever
/// `database.changes` says so. The rules are in `lib/domain/workout/`, in
/// words in `docs/WORKOUT_RULES.md`.
final class WorkoutService {
  WorkoutService(this._database, {this._now = Moment.now});

  /// For a part that runs beside the app, such as the buttons of the
  /// notification: opens a connection of its own and closes it at once.
  static Future<R> beside<R>(
    DatabaseOpener opener,
    Future<R> Function(WorkoutService service) action, {
    Moment Function() now = Moment.now,
  }) async {
    final database = await opener.openBeside();
    try {
      return await action(WorkoutService(database, now: now));
    } finally {
      await database.close();
    }
  }

  final JolokiloDatabase _database;

  /// Always asked before a write, never inside: a write can run twice.
  final Moment Function() _now;

  // Reading

  /// The workout that isn't finished, also after the app was killed.
  Future<WorkoutView?> running() => _database.readTogether((reader) async {
    final workout = await reader.runningWorkout();
    return workout == null ? null : reader.view(workout);
  });

  /// Any workout, finished or not, compared with the one before it.
  Future<WorkoutView?> workout(String id) =>
      _database.readTogether((reader) async {
        final workout = await reader.one(Workouts.table, id);
        return workout == null ? null : reader.view(workout);
      });

  /// Finished workouts with at least one set, newest first.
  Future<List<PastWorkout>> past({int? limit, DateTime? before}) =>
      _database.readTogether(
        (reader) => reader.pastWorkouts(limit: limit, before: before),
      );

  // The workout

  /// Copies the plan as it is now. [nameOf] gives the name of an exercise in
  /// the language of the app.
  ///
  /// An unfinished workout without a set is dropped, also one of the same plan:
  /// it could be days old and have the plan of then. One with sets is only
  /// finished if [finishRunning] says so.
  Future<StartOutcome> start(
    String planId, {
    required String Function(Exercise exercise) nameOf,
    bool finishRunning = false,
  }) {
    final now = _now();
    return _database.write((writer) async {
      final running = await writer.runningWorkout();
      if (running != null &&
          !finishRunning &&
          (await writer.keptSetsOf(running.id)).isNotEmpty) {
        return AlreadyRunning(running.id);
      }
      final plan = await writer.one(Plans.table, planId);
      final planned = await writer.all(
        PlanExercises.table,
        where: [PlanExercises.planId(planId)],
        orderBy: 'position, rowid',
      );
      if (plan == null || plan.deletion != null || planned.isEmpty) {
        return const NothingToStart();
      }
      if (running != null) await _finish(writer, running, now);
      final folder = plan.folderId == null
          ? null
          : await writer.one(Folders.table, plan.folderId!);
      final workoutId = newId();
      await writer.add(
        Workouts.table,
        Workout(
          id: workoutId,
          planId: plan.id,
          folderId: folder?.id,
          planName: plan.name,
          folderName: folder?.name,
          started: now,
        ),
      );
      for (final (position, it) in planned.indexed) {
        final id = await _addExercise(
          writer,
          workoutId,
          (await writer.one(Exercises.table, it.exerciseId))!,
          nameOf: nameOf,
          position: position,
          planned: PlannedCopy(
            sets: it.sets,
            target: it.target,
            restSeconds: it.restSeconds,
            // Past workouts don't need to know whose weight it was.
            numbersChanged: it.hasFriendsWeight ? null : it.numbersChanged,
          ),
        );
        for (final SetGoal(position: place, :goal) in await writer.goalRowsOf(
          it.id,
        )) {
          await writer.add(SetGoalRows.ofWorkouts, SetGoal(id, place, goal));
        }
        if (position == 0) await writer.setSetting(openExerciseSetting, id);
      }
      return WorkoutStarted(workoutId);
    });
  }

  /// Adds an exercise that isn't in the plan at the end of the running
  /// workout and goes to it. Returns its id in the workout, or null if the
  /// workout is over.
  Future<String?> addExercise(
    String workoutId,
    String exerciseId, {
    required String Function(Exercise exercise) nameOf,
  }) => _database.write((writer) async {
    if (!await _isRunning(writer, workoutId)) return null;
    final exercise = await writer.one(Exercises.table, exerciseId);
    if (exercise == null) return null;
    final others = await writer.exercisesOf(workoutId);
    final id = await _addExercise(
      writer,
      workoutId,
      exercise,
      nameOf: nameOf,
      position: others.isEmpty ? 0 : others.last.position + 1,
    );
    await writer.setSetting(openExerciseSetting, id);
    return id;
  });

  Future<String> _addExercise(
    Writer writer,
    String workoutId,
    Exercise exercise, {
    required String Function(Exercise exercise) nameOf,
    required int position,
    PlannedCopy? planned,
  }) async {
    final id = newId();
    await writer.add(
      WorkoutExercises.table,
      WorkoutExercise(
        id: id,
        workoutId: workoutId,
        exerciseId: exercise.id,
        exerciseName: exercise.ownName ?? nameOf(exercise),
        kind: exercise.kind,
        position: position,
        planned: planned,
      ),
    );
    for (final use in await writer.all(
      MuscleUses.ofExercises,
      where: [
        {MuscleUses.ofExercises.key: exercise.id},
      ],
      orderBy: 'rowid',
    )) {
      await writer.add(
        MuscleUses.ofWorkouts,
        MuscleUse(id, use.muscle, use.role),
      );
    }
    return id;
  }

  /// Remembers which exercise of the running workout the user is at. Any order
  /// is fine. False if the workout is over; then nothing is stored.
  Future<bool> openExercise(String workoutExerciseId) =>
      _database.write((writer) async {
        final exercise = await writer.one(
          WorkoutExercises.table,
          workoutExerciseId,
        );
        if (exercise == null || !await _isRunning(writer, exercise.workoutId)) {
          return false;
        }
        await _open(writer, workoutExerciseId);
        return true;
      });

  /// Also for leaving early: every set is kept. The exercises that were not
  /// done stay in the workout without sets. Finishing twice does no harm.
  Future<FinishOutcome> finish(String workoutId) {
    final now = _now();
    return _database.write((writer) async {
      final workout = await writer.one(Workouts.table, workoutId);
      if (workout == null) return FinishOutcome.nothingToSave;
      if (workout.ended != null) {
        return workout.deletion == null
            ? FinishOutcome.saved
            : FinishOutcome.nothingToSave;
      }
      return _finish(writer, workout, now);
    });
  }

  static Future<FinishOutcome> _finish(
    Writer writer,
    Workout workout,
    Moment now,
  ) async {
    final workoutId = workout.id;
    final exercises = await writer.exercisesOf(workoutId);
    final sets = [
      for (final exercise in exercises) ...await writer.setsOf(exercise.id),
    ];
    await writer.erase(RunningRests.table, workoutId);
    await writer.setSetting(openExerciseSetting, null);
    await writer.setSetting(replacedRestSetting, null);
    if (sets.isEmpty) {
      await writer.erase(Workouts.table, workoutId);
      return FinishOutcome.nothingToSave;
    }
    final kept = [...sets.where((it) => it.deletion == null)];
    final last = (kept.isEmpty ? sets : kept)
        .map((it) => it.logged)
        .reduce((a, b) => b.utc.isAfter(a.utc) ? b : a);
    await writer.change(Workouts.table, workoutId, [
      Workouts.ended(
        endOfWorkout(started: workout.started, lastSet: last, now: now),
      ),
      // The user removed every set. They can still be found in the bin.
      if (kept.isEmpty) Workouts.deletion(Deletion(now.utc)),
    ]);
    for (final exercise in exercises) {
      await _computeWarmups(writer, exercise.id);
    }
    return kept.isEmpty ? FinishOutcome.nothingToSave : FinishOutcome.saved;
  }

  /// Moves a finished workout to the bin. False if it is still running.
  Future<bool> remove(String workoutId) {
    final now = _now();
    return _database.write((writer) async {
      final workout = await writer.one(Workouts.table, workoutId);
      if (workout == null || workout.ended == null) return false;
      if (workout.deletion == null) {
        await writer.change(Workouts.table, workoutId, [
          Workouts.deletion(Deletion(now.utc)),
        ]);
      }
      return true;
    });
  }

  /// The undo of [remove]. False if it was erased for good.
  Future<bool> restore(String workoutId) => _database.write((writer) async {
    if (await writer.one(Workouts.table, workoutId) == null) return false;
    await writer.change(Workouts.table, workoutId, [Workouts.deletion(null)]);
    return true;
  });

  // Sets

  /// Stores one set of the running workout and starts the rest after it,
  /// unless the user switched that off or no set is left. [place] is the one
  /// [NextSet.place] had when the numbers were shown: whoever comes second with
  /// the same place gets [SetWasThere].
  ///
  /// With [onlyIfNext] it is stored only if exactly this set comes next at this
  /// moment. For the notification, whose text can be older.
  Future<LogOutcome> log(
    String workoutExerciseId, {
    required int place,
    required SetEntry entry,
    LoggedFrom from = LoggedFrom.app,
    bool onlyIfNext = false,
  }) {
    final now = _now();
    return _database.write((writer) async {
      final exercise = await writer.one(
        WorkoutExercises.table,
        workoutExerciseId,
      );
      if (exercise == null || !await _isRunning(writer, exercise.workoutId)) {
        return const WorkoutIsOver();
      }
      final sets = await writer.setsOf(workoutExerciseId);
      final there = [...sets.where((it) => it.position == place)];
      if (there.isNotEmpty) {
        return SetWasThere(
          there.firstWhere(
            (it) => it.deletion == null,
            orElse: () => there.last,
          ),
        );
      }
      if (onlyIfNext) {
        final workout = await writer.one(Workouts.table, exercise.workoutId);
        final view = await writer.view(workout!);
        final next = view.upNext;
        if (next?.exercise.id != workoutExerciseId ||
            next!.next.place != place ||
            !next.next.numbers.isSameAs(entry.done) ||
            view.isLeftBehind(now)) {
          return const NotNextAnyMore();
        }
      }
      _check(entry, exercise.kind);
      final id = newId();
      await writer.add(
        LoggedSets.table,
        LoggedSet(
          id: id,
          workoutExerciseId: workoutExerciseId,
          position: place,
          done: entry.done,
          logged: now,
          warmupByUser: entry.warmupByUser,
          note: _noteOf(entry),
          from: from,
        ),
      );
      await _computeWarmups(writer, workoutExerciseId);
      await _open(writer, workoutExerciseId);
      // A new set ends the rest before it, until the set is taken back.
      await _keepRest(writer, exercise.workoutId, replacedBy: id);
      await writer.erase(RunningRests.table, exercise.workoutId);
      var rest = await writer.setting(restStartsSetting) == 'false'
          ? null
          : _restAfter(id, exercise, now.utc);
      if (rest != null) {
        final workout = await writer.one(Workouts.table, exercise.workoutId);
        if ((await writer.view(workout!)).upNext == null) rest = null;
      }
      if (rest != null) await writer.add(RunningRests.table, rest);
      return SetStored((await writer.one(LoggedSets.table, id))!, rest: rest);
    });
  }

  /// Corrects a set, during or after the workout. Its time and place stay.
  /// Returns it as it was before, for the undo with [SetEntry.of]; null if it
  /// is gone or in the bin.
  Future<LoggedSet?> change(String setId, SetEntry entry) =>
      _database.write((writer) async {
        final set = await writer.one(LoggedSets.table, setId);
        if (set == null || set.deletion != null) return null;
        final exercise = await writer.one(
          WorkoutExercises.table,
          set.workoutExerciseId,
        );
        _check(entry, exercise!.kind);
        await writer.change(LoggedSets.table, setId, [
          LoggedSets.done(entry.done),
          LoggedSets.warmupByUser(entry.warmupByUser),
          LoggedSets.note(_noteOf(entry)),
        ]);
        await _computeWarmups(writer, set.workoutExerciseId);
        return set;
      });

  /// Moves a set to the bin, during or after the workout. The other sets keep
  /// their places, and nobody else gets this one, so [restoreSet] always
  /// works. The rest after it isn't shown until it comes back; if it is the
  /// newest set, the rest before it runs on as if nothing had been logged.
  Future<bool> removeSet(String setId) {
    final now = _now();
    return _database.write((writer) async {
      final set = await writer.one(LoggedSets.table, setId);
      if (set == null) return false;
      if (set.deletion != null) return true;
      await writer.change(LoggedSets.table, setId, [
        LoggedSets.deletion(Deletion(now.utc)),
      ]);
      await _swapRest(writer, set);
      await _computeWarmups(writer, set.workoutExerciseId);
      return true;
    });
  }

  /// The undo of [removeSet]. If all sets of a workout were removed and it
  /// went to the bin with them, it comes back with the first one. False if the set was erased for good.
  Future<bool> restoreSet(String setId) => _database.write((writer) async {
    final set = await writer.one(LoggedSets.table, setId);
    if (set == null) return false;
    if (set.deletion == null) return true;
    // This service never gives a place away twice. Should the place be taken
    // all the same, the set goes to the end instead of getting lost.
    final sets = await writer.setsOf(set.workoutExerciseId);
    final isTaken = sets.any(
      (it) => it.deletion == null && it.position == set.position,
    );
    await writer.change(LoggedSets.table, setId, [
      LoggedSets.deletion(null),
      if (isTaken) LoggedSets.position(sets.last.position + 1),
    ]);
    await _swapRest(writer, set);
    final exercise = (await writer.one(
      WorkoutExercises.table,
      set.workoutExerciseId,
    ))!;
    final workout = (await writer.one(Workouts.table, exercise.workoutId))!;
    if (workout.deletion != null) {
      if ((await writer.keptSetsOf(workout.id)).length == 1) {
        await writer.change(Workouts.table, workout.id, [
          Workouts.deletion(null),
        ]);
      }
    }
    await _computeWarmups(writer, set.workoutExerciseId);
    return true;
  });

  // The rest

  /// Starts the rest after a set by hand, for a user who switched off that it
  /// starts by itself. Null if the workout is over or there is no rest.
  Future<RunningRest?> startRest(String setId) {
    final now = _now().utc;
    return _database.write((writer) async {
      final set = await writer.one(LoggedSets.table, setId);
      if (set == null || set.deletion != null) return null;
      final exercise = (await writer.one(
        WorkoutExercises.table,
        set.workoutExerciseId,
      ))!;
      if (!await _isRunning(writer, exercise.workoutId)) return null;
      await writer.erase(RunningRests.table, exercise.workoutId);
      final rest = _restAfter(setId, exercise, now);
      if (rest != null) await writer.add(RunningRests.table, rest);
      return rest;
    });
  }

  /// "+ 30 s" and "- 30 s"; null if there is no rest, for example because the
  /// next set was logged since. See [RestRules.changed].
  Future<RunningRest?> changeRest(String workoutId, Duration by) {
    final now = _now().utc;
    return _database.write((writer) async {
      final rest = await writer.restOf(workoutId);
      if (rest == null) return null;
      final changed = rest.changed(by, now);
      await writer.change(RunningRests.table, workoutId, [
        RunningRests.started(changed.started),
        RunningRests.ends(changed.ends),
      ]);
      return changed;
    });
  }

  /// "Start the next set", also when the rest is over.
  Future<void> endRest(String workoutId) =>
      _database.write((writer) => writer.erase(RunningRests.table, workoutId));

  // Inside a write

  static Future<bool> _isRunning(Writer writer, String workoutId) async =>
      (await writer.runningWorkout())?.id == workoutId;

  static Future<void> _open(Writer writer, String workoutExerciseId) async {
    if (await writer.setting(openExerciseSetting) != workoutExerciseId) {
      await writer.setSetting(openExerciseSetting, workoutExerciseId);
    }
  }

  static RunningRest? _restAfter(
    String setId,
    WorkoutExercise exercise,
    DateTime now,
  ) {
    final seconds = exercise.planned?.restSeconds ?? restWithoutPlanSeconds;
    return seconds == 0
        ? null
        : RunningRest(
            workoutId: exercise.workoutId,
            setId: setId,
            started: now,
            ends: now.add(Duration(seconds: seconds)),
          );
  }

  /// Remembers the rest of now, or that there is none, in case the set
  /// [replacedBy] is taken back.
  static Future<void> _keepRest(
    Writer writer,
    String workoutId, {
    required String replacedBy,
  }) async {
    final rest = await writer.one(RunningRests.table, workoutId);
    await writer.setSetting(replacedRestSetting, {
      'replaced_by': replacedBy,
      if (rest != null) ...{
        'set': rest.setId,
        'started_utc_ms': rest.started.millisecondsSinceEpoch,
        'ends_utc_ms': rest.ends.millisecondsSinceEpoch,
      },
    });
  }

  /// The newest set was removed or came back: the rest before it and its own
  /// one change places. For any other set nothing happens.
  static Future<void> _swapRest(Writer writer, LoggedSet newest) async {
    final kept = await writer.setting(replacedRestSetting);
    if (kept is! Map || kept['replaced_by'] != newest.id) return;
    final workoutId = (await writer.one(
      WorkoutExercises.table,
      newest.workoutExerciseId,
    ))!.workoutId;
    await _keepRest(writer, workoutId, replacedBy: newest.id);
    await writer.erase(RunningRests.table, workoutId);
    if (kept
        case {
          'set': final String setId,
          'started_utc_ms': final int started,
          'ends_utc_ms': final int ends,
        }
        when await writer.one(LoggedSets.table, setId) != null) {
      DateTime time(int ms) =>
          DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
      await writer.add(
        RunningRests.table,
        RunningRest(
          workoutId: workoutId,
          setId: setId,
          started: time(started),
          ends: time(ends),
        ),
      );
    }
  }

  /// One heavy set can turn those before it into warm-ups, and removing it
  /// turns them back.
  static Future<void> _computeWarmups(
    Writer writer,
    String workoutExerciseId,
  ) async {
    final sets = [
      ...(await writer.setsOf(workoutExerciseId))
          .where((it) => it.deletion == null),
    ];
    if (sets.isEmpty) return;
    final exercise = (await writer.one(
      WorkoutExercises.table,
      workoutExerciseId,
    ))!;
    final workout = (await writer.one(Workouts.table, exercise.workoutId))!;
    final warmups = warmupsOf(
      sets,
      exercise: exercise,
      lastTime: await writer.lastTimeOf(exercise, workout),
      goals: await writer.goalsOf(exercise),
      isFinished: workout.ended != null,
    );
    for (final (index, isWarmup) in warmups.indexed) {
      if (sets[index].isWarmup != isWarmup) {
        await writer.change(LoggedSets.table, sets[index].id, [
          LoggedSets.isWarmup(isWarmup),
        ]);
      }
    }
  }

  static String? _noteOf(SetEntry entry) {
    final note = entry.note?.trim() ?? '';
    return note.isEmpty ? null : note;
  }

  /// A screen offers no button for numbers that are not whole.
  static void _check(SetEntry entry, ExerciseKind kind) {
    if (!entry.done.isWholeSetOf(kind)) {
      throw ArgumentError('Not a set of the kind ${kind.stored}');
    }
  }
}
