// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/bin/bin_content.dart';
import '../../domain/bin/bin_time.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../columns.dart';
import '../database.dart';
import '../plans/plan_store.dart';
import '../tables.dart';
import '../workouts/workout_service.dart';

/// Not a setting of the user: when the bin was looked at last, and how much
/// time each thing in it has had, see `lib/domain/bin/bin_time.dart`.
const binSetting = 'bin_time';

/// The bin, and the only place that erases what the user deleted. Whatever is
/// not in the bin is never changed here.
///
/// Body parts are never in it, only their measurements. One the user added goes
/// with the last of its measurements.
final class BinStore {
  BinStore(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// What the page shows.
  Future<BinContent> read() => _database.readTogether((reader) async {
    final all = await _everything(reader, await _timesOf(reader));
    return BinContent([
      for (final it in all.things)
        if (!all.hidden.contains(it.key)) it,
    ]);
  });

  /// Counts the time since the last look and erases what has had its four
  /// weeks, all in one step. For the start of the app and its return to the
  /// front.
  Future<void> look() async {
    final now = _now().utc;
    final isNeeded = await _database.readTogether((reader) async {
      final times = await _timesOf(reader);
      final things = (await _everything(reader, times)).things;
      if (things.isEmpty) return times.lastLook != null;
      final lastLook = times.lastLook;
      return lastLook == null ||
          now.difference(lastLook).abs() >= const Duration(hours: 1) ||
          things.any((it) => !times.has(it)) ||
          times.at(now, things).isAnyOver;
    });
    if (!isNeeded) return;
    await _database.write((writer) async {
      final before = await _timesOf(writer);
      final times = before.at(now, (await _everything(writer, before)).things);
      final all = await _everything(writer, times);
      final (gone: done, stays: stays) = _split(
        all.things,
        (it) => it.counted >= binTime,
      );
      await _erase(writer, done);
      await _store(writer, times, stays);
    });
  }

  /// "Empty the bin now": erases what the user was [asked] about, and nothing
  /// that came or changed since. An exercise that a plan still has stays.
  Future<void> empty(BinContent asked) {
    final wanted = {for (final it in asked.things) it.key: it.deletion.time};
    return _database.write((writer) async {
      final times = await _timesOf(writer);
      final all = await _everything(writer, times);
      final (gone: done, stays: stays) = _split(
        all.things,
        (it) => it.canGo && wanted[it.key] == it.deletion.time,
      );
      await _erase(writer, done);
      if (times.lastLook != null) await _store(writer, times, stays);
    });
  }

  /// Brings [thing] back with everything that was deleted together with it.
  /// `folder` is where a plan is now; null for one without a folder, also
  /// because its folder is gone or still in the bin. Null if the thing is not
  /// in the bin any more.
  Future<({Undo undo, Folder? folder})?> bringBack(BinThing thing) async {
    // The workouts have their own rules for sets.
    final workouts = WorkoutService(_database, now: _now);
    if (thing is BinSet) {
      final id = thing.set.id;
      final set = await _database.read.one(LoggedSets.table, id);
      if (set?.deletion == null) return null;
      if (!await workouts.restoreSet(id)) return null;
      return (undo: () async => workouts.removeSet(id), folder: null);
    }
    return _database.write((writer) async {
      final all = await _everything(writer, await _timesOf(writer));
      final it = all.things.where((it) => it.key == thing.key).firstOrNull;
      if (it == null) return null;
      Folder? folder;
      final back = <(RecordTable<Object?>, String, List<Columns>)>[];
      Future<void> take(
        RecordTable<Object?> table,
        String id,
        Deletion deletion, [
        List<Columns> changes = const [],
        List<Columns> before = const [],
      ]) async {
        await writer.change(table, id, [_deletion(null), ...changes]);
        back.add((table, id, [_deletion(deletion), ...before]));
      }

      switch (it) {
        case BinFolder(folder: Folder(:final id), :final plans):
          await take(Folders.table, id, it.deletion, const [], [
            Folders.isCurrent(false),
          ]);
          for (final plan in plans) {
            await take(Plans.table, plan.id, plan.deletion!);
          }
        case BinPlan(:final plan):
          final its = plan.folderId == null
              ? null
              : await writer.one(Folders.table, plan.folderId!);
          folder = its?.deletion == null ? its : null;
          await take(
            Plans.table,
            plan.id,
            it.deletion,
            [
              if (folder == null && plan.folderId != null) ...[
                Plans.folderId(null),
                Plans.position(await PlanStore.endOfPlans(writer, null)),
              ],
            ],
            [Plans.folderId(plan.folderId), Plans.position(plan.position)],
          );
        case BinExercise(:final exercise):
          await take(Exercises.table, exercise.id, it.deletion);
        case BinWorkout(:final workout):
          await take(Workouts.table, workout.id, it.deletion);
        case BinCardio(:final entry):
          await take(CardioEntries.table, entry.id, it.deletion);
        case BinMeasurement(:final entry):
          await take(Measurements.table, entry.id, it.deletion);
        case BinSet():
          throw StateError('Sets are brought back above');
      }
      return (
        undo: () => _database.write((writer) async {
          for (final (table, id, columns) in back) {
            // Only what is still where it was brought back to.
            final there = await writer.sql(
              'SELECT 1 FROM ${table.name} '
              'WHERE id = ? AND deleted_utc_ms IS NULL',
              [id],
            );
            if (there.isEmpty) continue;
            await writer.change(table, id, columns);
          }
        }),
        folder: folder,
      );
    });
  }

  static Columns _deletion(Deletion? value) => const DeletionField()(value);

  // What is in the bin

  static Future<_Everything> _everything(Reader reader, _Times times) async {
    final things = <BinThing>[];
    final hidden = <String>{};

    final folders = await reader.all(Folders.table, bin: Bin.only);
    final folderIds = {for (final it in folders) it.id};
    final plansWith = <String, List<Plan>>{};
    final plans = <Plan>[];
    for (final it in await reader.all(
      Plans.table,
      bin: Bin.only,
      orderBy: 'position, created_utc_ms, id',
    )) {
      final deletion = it.deletion!;
      if (deletion.isErased) continue;
      final withId = deletion.withId;
      // If the folder it went with is not there, the plan stands by itself, so
      // that nothing in the bin can become invisible.
      if (withId != null && folderIds.contains(withId)) {
        (plansWith[withId] ??= []).add(it);
      } else {
        plans.add(it);
      }
    }
    // When the plans in the bin go, for the exercises they have.
    final countedOfPlan = <String, Duration>{};
    for (final it in folders) {
      final its = plansWith[it.id] ?? const <Plan>[];
      final counted = times.of('folder ${it.id}', it.deletion!);
      for (final plan in its) {
        countedOfPlan[plan.id] = counted;
      }
      things.add(
        BinFolder(it, plans: its, deletion: it.deletion!, counted: counted),
      );
    }
    for (final it in plans) {
      final counted = times.of('plan ${it.id}', it.deletion!);
      countedOfPlan[it.id] = counted;
      things.add(BinPlan(it, deletion: it.deletion!, counted: counted));
    }

    for (final it in await reader.all(Exercises.table, bin: Bin.only)) {
      // The app's own exercises can't be deleted, and the next exercise list
      // needs them.
      if (!it.isOwn || it.deletion!.isErased) continue;
      final users = await reader.sql(
        'SELECT DISTINCT plan.* FROM plan JOIN plan_exercise '
        'ON plan_exercise.plan_id = plan.id WHERE exercise_id = ? '
        'ORDER BY plan.position, plan.id',
        [it.id],
      );
      final stillIn = <String>[];
      var counted = times.of('exercise ${it.id}', it.deletion!);
      for (final row in users) {
        final plan = Plans.table.recordOf(row);
        if (plan.deletion == null) stillIn.add(plan.name);
        // It can only go after the plans in the bin that have it.
        counted = _less(counted, countedOfPlan[plan.id] ?? Duration.zero);
      }
      things.add(
        BinExercise(
          it,
          stillIn: stillIn,
          deletion: it.deletion!,
          counted: counted,
        ),
      );
    }

    final exercises = <String, WorkoutExercise>{};
    final workouts = <String, Workout>{};
    final setsOf = <String, List<BinSet>>{};
    for (final it in await reader.all(LoggedSets.table, bin: Bin.only)) {
      final exercise = exercises[it.workoutExerciseId] ??= (await reader.one(
        WorkoutExercises.table,
        it.workoutExerciseId,
      ))!;
      final workout = workouts[exercise.workoutId] ??= (await reader.one(
        Workouts.table,
        exercise.workoutId,
      ))!;
      final set = BinSet(
        it,
        exercise: exercise,
        workout: workout,
        deletion: it.deletion!,
        counted: times.of('logged_set ${it.id}', it.deletion!),
      );
      (setsOf[workout.id] ??= []).add(set);
      things.add(set);
    }
    for (final it in await reader.all(Workouts.table, bin: Bin.only)) {
      final removed = setsOf[it.id] ?? const <BinSet>[];
      var counted = times.of('workout ${it.id}', it.deletion!);
      for (final set in removed) {
        // Whatever was removed on its own has its own four weeks.
        counted = _less(counted, set.counted);
      }
      final workout = BinWorkout(it, deletion: it.deletion!, counted: counted);
      things.add(workout);
      final hasSets = (await reader.sql(
        'SELECT 1 FROM logged_set s JOIN workout_exercise e '
        'ON e.id = s.workout_exercise_id '
        'WHERE e.workout_id = ? AND s.deleted_utc_ms IS NULL LIMIT 1',
        [it.id],
      )).isNotEmpty;
      if (hasSets) {
        // They come back with the workout, still removed as before.
        hidden.addAll([for (final set in removed) set.key]);
      } else {
        // It went to the bin because its last set did, and comes back with the
        // first one that does.
        hidden.add(workout.key);
      }
    }

    for (final it in await reader.all(CardioEntries.table, bin: Bin.only)) {
      things.add(
        BinCardio(
          it,
          deletion: it.deletion!,
          counted: times.of('cardio_entry ${it.id}', it.deletion!),
        ),
      );
    }

    final parts = {
      for (final it in await reader.all(BodyParts.table, bin: Bin.included))
        it.id: it,
    };
    for (final it in await reader.all(Measurements.table, bin: Bin.only)) {
      things.add(
        BinMeasurement(
          it,
          part: parts[it.bodyPartId]!,
          deletion: it.deletion!,
          counted: times.of('measurement ${it.id}', it.deletion!),
        ),
      );
    }

    // By the time that was counted first: the clock may have been wrong when
    // something was deleted.
    things.sort((a, b) {
      final byDays = b.daysLeft.compareTo(a.daysLeft);
      if (byDays != 0) return byDays;
      final byTime = b.deletion.time.compareTo(a.deletion.time);
      return byTime != 0 ? byTime : a.key.compareTo(b.key);
    });
    return (things: things, hidden: hidden);
  }

  static Duration _less(Duration a, Duration b) => a < b ? a : b;

  static ({List<BinThing> gone, List<BinThing> stays}) _split(
    List<BinThing> things,
    bool Function(BinThing thing) goes,
  ) => (
    gone: [
      for (final it in things)
        if (goes(it)) it,
    ],
    stays: [
      for (final it in things)
        if (!goes(it)) it,
    ],
  );

  // Erasing

  /// Past workouts keep everything: names, muscles and planned numbers are
  /// copies. Only the ids of plan and exercise lead out of them, and "last
  /// time" needs those; so what a workout still has keeps an empty row.
  static Future<void> _erase(Writer writer, List<BinThing> gone) async {
    for (final it in gone) {
      switch (it) {
        case BinFolder(:final folder, :final plans):
          for (final plan in plans) {
            await _erasePlan(writer, plan.id);
          }
          await writer.erase(Folders.table, folder.id);
        case BinPlan(:final plan):
          await _erasePlan(writer, plan.id);
        case BinSet(:final set):
          await writer.erase(LoggedSets.table, set.id);
        case BinWorkout(:final workout):
          await writer.erase(Workouts.table, workout.id);
        case BinCardio(:final entry):
          await writer.erase(CardioEntries.table, entry.id);
        case BinMeasurement(:final entry):
          await writer.erase(Measurements.table, entry.id);
        case BinExercise():
      }
    }
    // A finished workout that lost all its sets is shown nowhere, whether it
    // went to the bin with them or not. Without them nothing of it is left.
    if (gone.any((it) => it is BinSet)) {
      await writer.run(
        'DELETE FROM workout WHERE ended_utc_ms IS NOT NULL '
        'AND NOT EXISTS (SELECT 1 FROM logged_set s JOIN workout_exercise e '
        'ON e.id = s.workout_exercise_id WHERE e.workout_id = workout.id)',
      );
    }
    // A name the user typed must not stay behind for ever.
    if (gone.any((it) => it is BinMeasurement)) {
      await writer.run(
        'DELETE FROM body_part WHERE own_name IS NOT NULL AND NOT EXISTS '
        '(SELECT 1 FROM measurement m WHERE m.body_part_id = body_part.id)',
      );
    }
    // After the plans, which may have been the last to have them.
    for (final it in gone.whereType<BinExercise>()) {
      await _eraseExercise(writer, it.exercise.id);
    }
    if (gone.isEmpty) return;
    // Empty rows that no workout needs any more.
    for (final (table, column, user) in const [
      ('plan', 'plan_id', 'workout'),
      ('exercise', 'exercise_id', 'workout_exercise'),
    ]) {
      await writer.run(
        'DELETE FROM $table WHERE deleted_with = ? '
        'AND NOT EXISTS (SELECT 1 FROM $user u WHERE u.$column = $table.id)',
        [Deletion.erased],
      );
    }
  }

  /// Its place in its folder stays with the empty row, so that the plan after
  /// it still comes next.
  static Future<void> _erasePlan(Writer writer, String id) async {
    await writer.run('DELETE FROM plan_exercise WHERE plan_id = ?', [id]);
    await writer.run(
      "UPDATE plan SET name = '-', deleted_with = ? WHERE id = ?",
      [Deletion.erased, id],
    );
  }

  static Future<void> _eraseExercise(Writer writer, String id) async {
    final users = await writer.sql(
      'SELECT 1 FROM plan_exercise WHERE exercise_id = ? LIMIT 1',
      [id],
    );
    if (users.isNotEmpty) return;
    for (final table in [
      'exercise_muscle',
      'progress_test',
      'progress_answer',
    ]) {
      await writer.run('DELETE FROM $table WHERE exercise_id = ?', [id]);
    }
    await writer.run(
      "UPDATE exercise SET own_name = '-', equipment = NULL, deleted_with = ? "
      'WHERE id = ?',
      [Deletion.erased, id],
    );
  }

  // The time

  static Future<_Times> _timesOf(Reader reader) async {
    try {
      return _Times.read(await reader.setting(binSetting));
    } on FormatException {
      // No JSON.
      return const _Times(null, {});
    }
  }

  static Future<void> _store(
    Writer writer,
    _Times times,
    List<BinThing> things,
  ) =>
      writer.setSetting(binSetting, things.isEmpty ? null : times.keep(things));
}

typedef _Everything = ({
  List<BinThing> things,

  /// The keys of those that belong to another line of the page.
  Set<String> hidden,
});

/// The stored time of everything in the bin. What is not in here, or was
/// deleted again since, is counted from when it was deleted, as if that had
/// been its last look: no more than a week of it is believed either.
final class _Times {
  const _Times(this.lastLook, this._counted);

  /// Anything that can't be read counts as not stored.
  factory _Times.read(Object? stored) => switch (stored) {
    {
      // The first and the last date there is.
      'last_look_utc_ms':
          final int look && >= -8640000000000000 && <= 8640000000000000,
      'things': final Map<String, Object?> it,
    } =>
      _Times(DateTime.fromMillisecondsSinceEpoch(look, isUtc: true), {
        for (final MapEntry(:key, :value) in it.entries)
          if (value case [final int deleted, final int counted])
            key: (deleted, Duration(milliseconds: counted)),
      }),
    _ => const _Times(null, {}),
  };

  final DateTime? lastLook;
  final Map<String, (int deleted, Duration counted)> _counted;

  bool get isAnyOver => _counted.values.any((it) => it.$2 >= binTime);

  bool has(BinThing thing) => _known(thing.key, thing.deletion) != null;

  Duration of(String key, Deletion deletion) =>
      _known(key, deletion) ?? Duration.zero;

  Duration? _known(String key, Deletion deletion) => switch (_counted[key]) {
    (final deleted, final counted)
        when deleted == deletion.time.millisecondsSinceEpoch =>
      counted,
    _ => null,
  };

  /// After a look at [now].
  _Times at(DateTime now, List<BinThing> things) => _Times(now, {
    for (final it in things)
      it.key: (
        it.deletion.time.millisecondsSinceEpoch,
        switch (_known(it.key, it.deletion)) {
          _ when !it.canGo => Duration.zero,
          null => countedNow(
            Duration.zero,
            lastLook: it.deletion.time,
            now: now,
          ),
          final counted => countedNow(counted, lastLook: lastLook!, now: now),
        },
      ),
  });

  Map<String, Object?> keep(List<BinThing> things) => {
    'last_look_utc_ms': lastLook!.millisecondsSinceEpoch,
    'things': {
      for (final it in things)
        if (_counted[it.key] case (final deleted, final counted))
          it.key: [deleted, counted.inMilliseconds],
    },
  };
}
