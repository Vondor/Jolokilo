// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/exercises/exercise_search.dart';
import '../../domain/exercises/known_exercise.dart';
import '../../domain/exercises/results.dart';
import '../../domain/model/choices.dart';
import '../../domain/model/records.dart';
import '../columns.dart';
import '../database.dart';
import '../new_id.dart';
import '../tables.dart';
import 'exercise_list.dart';

/// Reads and writes for the pages about exercises. The database has the
/// exercises, [ExerciseList] the names of the app's.
extension ExerciseLibrary on JolokiloDatabase {
  /// Every exercise that is not in the bin, in the order they are offered: the
  /// user's own by name, the basic movements, the others by name.
  Future<List<KnownExercise>> knownExercises(ExerciseList list) async {
    final (stored, uses) = await readTogether(
      (reader) async => (
        await reader.all(Exercises.table),
        await reader.all(MuscleUses.ofExercises),
      ),
    );
    final byId = knownFrom(stored, uses, list);
    final own = [
      for (final it in byId.values)
        if (it.isOwn) it,
    ]..sort((a, b) => _inOrder(a.nameIn(''), b.nameIn('')));
    return [
      ...own,
      for (final listed in list.exercises)
        if (byId[listed.key] case final it? when !it.isOwn) it,
    ];
  }

  /// One exercise, also from the bin or no longer in the app's list, because a
  /// plan or a workout may still have it. Null if it was erased for good.
  Future<KnownExercise?> knownExercise(String id, ExerciseList list) =>
      readTogether((reader) async {
        final stored = await reader.one(Exercises.table, id);
        if (stored == null || (stored.deletion?.isErased ?? false)) return null;
        final uses = await reader.all(MuscleUses.ofExercises, where: [_of(id)]);
        return _known(stored, list, _byOwner(uses)[id]);
      });

  /// Every set of finished workouts, without warm-ups and without the bin.
  Future<List<DoneSet>> doneSets(String exerciseId) async => [
    for (final row in await read.sql(
      'SELECT s.weight_g, s.reps, s.duration_s, w.id, w.started_utc_ms, '
      'w.started_offset_min, w.started_day '
      'FROM logged_set s '
      'JOIN workout_exercise e ON e.id = s.workout_exercise_id '
      'JOIN workout w ON w.id = e.workout_id '
      "WHERE e.exercise_id = ? AND w.state = 'finished' "
      'AND w.deleted_utc_ms IS NULL AND s.deleted_utc_ms IS NULL '
      'AND COALESCE(s.warmup_by_user, s.is_warmup) = 0',
      [exerciseId],
    ))
      (
        done: row.effort(LoggedSets.done),
        workoutId: row.value(Workouts.id),
        workoutStarted: row.moment(Workouts.started),
      ),
  ];

  /// Whether a plan or a workout has the exercise. Then what is logged for it
  /// (its kind) stays: planned and logged numbers would no longer fit.
  Future<bool> isInUse(String exerciseId) => _isInUse(read, exerciseId);

  Future<String> addOwnExercise({
    required String name,
    required ExerciseKind kind,
    required Map<TrainedMuscle, MuscleRole> muscles,
  }) async {
    final id = newId();
    await write((writer) async {
      await writer.add(
        Exercises.table,
        Exercise(id: id, ownName: name, kind: kind),
      );
      await _addMuscles(writer, id, muscles);
    });
    return id;
  }

  /// Changes one of the user's own. Past workouts keep their copies. [kind] is
  /// left as it is once the exercise is in use, see [isInUse].
  Future<void> changeOwnExercise(
    String id, {
    required String name,
    required ExerciseKind kind,
    required Map<TrainedMuscle, MuscleRole> muscles,
  }) => write((writer) async {
    final old = await writer.one(Exercises.table, id);
    if (old == null || !old.isOwn) throw StateError('"$id" is no own exercise');
    await writer.change(Exercises.table, id, [
      Exercises.ownName(name),
      if (!await _isInUse(writer, id)) Exercises.kind(kind),
    ]);
    await writer.erase(MuscleUses.ofExercises, id);
    await _addMuscles(writer, id, muscles);
  });

  /// Moves one of the user's own to the bin. Plans that have it keep it.
  Future<void> binOwnExercise(String id, {required DateTime now}) =>
      _setDeletion(id, Deletion(now));

  /// The undo of [binOwnExercise].
  Future<void> restoreOwnExercise(String id) => _setDeletion(id, null);

  Future<void> _setDeletion(String id, Deletion? deletion) => write((
    writer,
  ) async {
    final old = await writer.one(Exercises.table, id);
    if (old == null || !old.isOwn || (old.deletion?.isErased ?? false)) {
      throw StateError('"$id" is no own exercise');
    }
    await writer.change(Exercises.table, id, [Exercises.deletion(deletion)]);
  });
}

Columns _of(String exerciseId) => {MuscleUses.ofExercises.key: exerciseId};

Future<bool> _isInUse(Reader reader, String id) async => (await reader.sql(
  'SELECT 1 FROM plan_exercise WHERE exercise_id = ?1 '
  'UNION ALL SELECT 1 FROM workout_exercise WHERE exercise_id = ?1 LIMIT 1',
  [id],
)).isNotEmpty;

Future<void> _addMuscles(
  Writer writer,
  String id,
  Map<TrainedMuscle, MuscleRole> muscles,
) async {
  for (final MapEntry(:key, :value) in muscles.entries) {
    await writer.add(MuscleUses.ofExercises, MuscleUse(id, key, value));
  }
}

int _inOrder(String a, String b) =>
    plainWords(a).join(' ').compareTo(plainWords(b).join(' '));

Map<String, Map<TrainedMuscle, MuscleRole>> _byOwner(List<MuscleUse> uses) {
  final sorted = [...uses]
    ..sort((a, b) {
      final byRole = a.role.index.compareTo(b.role.index);
      return byRole != 0 ? byRole : a.muscle.index.compareTo(b.muscle.index);
    });
  final byOwner = <String, Map<TrainedMuscle, MuscleRole>>{};
  for (final use in sorted) {
    (byOwner[use.ownerId] ??= {})[use.muscle] = use.role;
  }
  return byOwner;
}

/// Stored exercises with their muscles and names, by id. For a question that
/// has to read them together with something else.
Map<String, KnownExercise> knownFrom(
  List<Exercise> stored,
  List<MuscleUse> uses,
  ExerciseList list,
) {
  final muscles = _byOwner(uses);
  return {for (final it in stored) it.id: _known(it, list, muscles[it.id])};
}

KnownExercise _known(
  Exercise stored,
  ExerciseList list,
  Map<TrainedMuscle, MuscleRole>? muscles,
) {
  final checkState = stored.checkState;
  if (checkState == null) {
    return KnownExercise.own(
      id: stored.id,
      name: stored.ownName!,
      kind: stored.kind,
      muscles: muscles ?? const {},
    );
  }
  final listed = list.byKey[stored.id];
  return KnownExercise(
    id: stored.id,
    // No longer in the list: its key still says what it was.
    names: listed?.names ?? {'en': stored.id.replaceAll('_', ' ')},
    kind: stored.kind,
    muscles: muscles ?? const {},
    checkState: checkState,
    equipment: stored.equipment,
    isBasic: listed?.isBasic ?? false,
    variationOf: listed?.variationOf,
  );
}
