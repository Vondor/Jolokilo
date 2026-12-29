// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/choices.dart';
import '../database.dart';
import '../database_opener.dart';
import '../database_problem.dart';
import '../tables.dart';
import 'exercise_list.dart';
import 'exercise_list_version.g.dart';

const _versionSetting = 'exercise_list_version';

/// Opens the database for the app and brings its exercises up to date.
///
/// [loadList] gives the text of [ExerciseList.asset]; it is only asked for
/// after an update of the app, or at the first start. If storing the list
/// fails, the app starts with the exercises it had, [onListProblem] is told,
/// and the next start tries again. Only a full phone is a [DatabaseProblem].
Future<JolokiloDatabase> openWithExercises(
  DatabaseOpener opener, {
  required Future<String> Function() loadList,
  required void Function(Object error, StackTrace trace) onListProblem,
  String version = exerciseListVersion,
}) async {
  final database = await opener.open();
  try {
    if (await database.read.setting(_versionSetting) != version) {
      await storeExerciseList(
        database,
        ExerciseList.parse(await loadList()),
        version,
      );
    }
  } catch (error, trace) {
    if (isPhoneFull(error)) {
      await database.close();
      throw DatabaseProblem(DatabaseProblemKind.phoneFull, error);
    }
    onListProblem(error, trace);
  }
  return database;
}

/// Adds the exercises of [list] the database does not have yet and corrects
/// those it has. All or nothing.
///
/// Never touched: the user's own exercises, plans, workouts and what is in the
/// bin. An exercise that is not in [list] stays, because a plan may use it. So
/// does the kind, because sets were logged with it.
Future<void> storeExerciseList(
  JolokiloDatabase database,
  ExerciseList list,
  String version,
) => database.write((writer) async {
  final stored = {
    for (final it in await writer.all(Exercises.table, bin: Bin.included))
      it.id: it,
  };
  final muscles = <String, Map<TrainedMuscle, MuscleRole>>{};
  for (final use in await writer.all(MuscleUses.ofExercises)) {
    (muscles[use.ownerId] ??= {})[use.muscle] = use.role;
  }

  final added = <List<Object?>>[];
  final newMuscles = <ListedExercise>[];
  for (final listed in list.exercises) {
    final old = stored[listed.key];
    if (old == null) {
      added.add([
        listed.key,
        listed.kind.stored,
        listed.equipment,
        listed.checkState.stored,
      ]);
      newMuscles.add(listed);
      continue;
    }
    if (old.isOwn) continue;
    if (old.equipment != listed.equipment ||
        old.checkState != listed.checkState) {
      await writer.change(Exercises.table, listed.key, [
        Exercises.equipment(listed.equipment),
        Exercises.checkState(listed.checkState),
      ]);
    }
    if (!_isSame(muscles[listed.key] ?? const {}, listed.muscles)) {
      await writer.erase(MuscleUses.ofExercises, listed.key);
      newMuscles.add(listed);
    }
  }

  await _addMany(writer, 'exercise (id, kind, equipment, check_state)', added);
  await _addMany(writer, 'exercise_muscle (exercise_id, muscle, role)', [
    for (final listed in newMuscles)
      for (final MapEntry(:key, :value) in listed.muscles.entries)
        [listed.key, key.stored, value.stored],
  ]);
  await writer.setSetting(_versionSetting, version);
});

bool _isSame(
  Map<TrainedMuscle, MuscleRole> one,
  Map<TrainedMuscle, MuscleRole> other,
) =>
    one.length == other.length &&
    one.entries.every((entry) => other[entry.key] == entry.value);

/// Many rows with few statements: each one is a trip to Android's side, and
/// two thousand of them would make the first start slow.
Future<void> _addMany(
  Writer writer,
  String into,
  List<List<Object?>> rows,
) async {
  // Android's SQLite takes at most 999 values in one statement.
  const atOnce = 200;
  for (var start = 0; start < rows.length; start += atOnce) {
    final some = rows.skip(start).take(atOnce).toList();
    final marks = '(${List.filled(some.first.length, '?').join(', ')})';
    await writer.run(
      'INSERT INTO $into VALUES ${List.filled(some.length, marks).join(', ')}',
      [for (final row in some) ...row],
    );
  }
}
