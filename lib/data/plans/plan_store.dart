// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/plan_library.dart';
import '../../domain/plans/starter_plans.dart';
import '../columns.dart';
import '../database.dart';
import '../new_id.dart';
import '../tables.dart';
import 'plan_editor.dart';
import 'plan_goals.dart';

/// Takes one step back. It only touches what that step changed.
typedef Undo = Future<void> Function();

/// Folders, plans and the archive. Nothing here erases anything: what is
/// deleted goes to the bin, and `BinStore` does the rest.
///
/// Make one where it is needed: `PlanStore(context.services.database)`.
final class PlanStore {
  const PlanStore(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  Future<PlanLibrary> read() => _database.readTogether(
    (reader) async => PlanLibrary(
      folders: await _folders(reader),
      plans: await _lines(reader),
    ),
  );

  Future<String> addFolder(String name, {bool current = false}) async {
    final id = newId();
    await _database.write((writer) async {
      await writer.add(
        Folders.table,
        Folder(id: id, name: name, position: await _endOf(writer, 'folder')),
      );
      if (current) await _setCurrent(writer, id);
    });
    return id;
  }

  /// Makes an empty plan at the end of this folder and returns its id. Without
  /// a folder it goes into the one the user trains now, if there is one. If the
  /// name is taken it gets a number.
  Future<String> addPlan(String name, {String? folderId}) async {
    final id = newId();
    await _database.write((writer) async {
      await _addPlan(
        writer,
        id: id,
        name: _freeName(name, [
          for (final it in await writer.all(Plans.table)) it.name,
        ]),
        folderId: folderId ?? (await _current(writer))?.id,
      );
    });
    return id;
  }

  /// Makes the plans of [choice]. Without [folderId] they get a folder of their
  /// own, which becomes the current one. A folder the user chose is marked only
  /// if no other one is; [current] says whether it now is. "Undo" moves what was
  /// made to the bin.
  Future<({Undo undo, String folder, bool current})> addStarterPlans(
    StarterChoice choice, {
    required String folderName,
    required String Function(StarterPlan plan) nameOf,
    String? folderId,
  }) async {
    final newFolderId = newId();
    final ids = {for (final plan in choice.plans) plan: newId()};
    final (name, old, isMarked) = await _database.write((writer) async {
      final old = await _current(writer);
      final folders = await _folders(writer);
      final given = folders.where((it) => it.id == folderId).firstOrNull;
      final folder =
          given ??
          Folder(
            id: newFolderId,
            name: _freeName(folderName, [for (final it in folders) it.name]),
            position: await _endOf(writer, 'folder'),
          );
      if (given == null) await writer.add(Folders.table, folder);
      final isMarked = given == null || old == null;
      if (isMarked) await _setCurrent(writer, folder.id);
      for (final MapEntry(key: plan, value: id) in ids.entries) {
        await _addPlan(writer, id: id, name: nameOf(plan), folderId: folder.id);
        for (final (position, it) in plan.exercises.indexed) {
          await addPlanExercise(
            writer,
            id: newId(),
            planId: id,
            exerciseId: it.id,
            position: position,
            sets: it.sets,
            target: it.target,
            restSeconds: it.restSeconds,
          );
        }
      }
      return (folder.name, old, isMarked);
    });
    Future<void> undo() => _database.write((writer) async {
      final made = await writer.one(Folders.table, newFolderId);
      final inFolder = await writer.all(
        Plans.table,
        where: [Plans.folderId(newFolderId)],
      );
      // Not if the user has put something else into it.
      final withFolder =
          made != null && inFolder.every((it) => ids.containsValue(it.id));
      final now = _now().utc;
      for (final id in ids.values) {
        await _notErased(writer, id);
        await writer.change(Plans.table, id, [
          Plans.deletion(
            Deletion(now, withId: withFolder ? newFolderId : null),
          ),
        ]);
      }
      final current = (await _current(writer))?.id;
      if (isMarked && current == (made?.id ?? folderId)) {
        final back = old == null
            ? null
            : await writer.one(Folders.table, old.id);
        await _setCurrent(writer, back?.deletion == null ? back?.id : null);
      }
      if (withFolder) {
        await writer.change(Folders.table, newFolderId, [
          Folders.isCurrent(false),
          Folders.deletion(Deletion(now)),
        ]);
      }
    });

    return (undo: undo, folder: name, current: isMarked);
  }

  Future<void> renameFolder(String id, String name) => _database.write(
    (writer) => writer.change(Folders.table, id, [Folders.name(name)]),
  );

  Future<void> renamePlan(String id, String name) => _database.write(
    (writer) => writer.change(Plans.table, id, [Plans.name(name)]),
  );

  /// Marks this folder "Training now" and takes the mark from the other one.
  Future<Undo> trainNow(String folderId) => _database.write((writer) async {
    final old = await _current(writer);
    await _setCurrent(writer, folderId);
    return () => _database.write((writer) async {
      final folder = old == null
          ? null
          : await writer.one(Folders.table, old.id);
      await _setCurrent(writer, folder?.deletion == null ? folder?.id : null);
    });
  });

  /// One place up or down among the folders that are not current; the current
  /// one stands above them anyway.
  Future<void> moveFolder(String id, {required bool up}) =>
      _database.write((writer) async {
        final folders = await _folders(writer);
        final current = folders.where((it) => it.isCurrent).firstOrNull;
        final order = movedOnePlace(
          [
            for (final it in folders)
              if (!it.isCurrent) it.id,
          ],
          id,
          up: up,
        );
        if (current != null) order.insert(folders.indexOf(current), current.id);
        for (final (position, id) in order.indexed) {
          await writer.change(Folders.table, id, [Folders.position(position)]);
        }
      });

  /// Moves the folder to the bin, and with it the plans in it. Those in the
  /// archive stay there: they are "never gone".
  Future<Undo> binFolder(String id) => _database.write((writer) async {
    final wasCurrent = (await _current(writer))?.id == id;
    final now = _now().utc;
    await writer.change(Folders.table, id, [
      Folders.isCurrent(false),
      Folders.deletion(Deletion(now)),
    ]);
    for (final plan in await writer.all(
      Plans.table,
      where: [Plans.folderId(id), Plans.archived(null)],
    )) {
      await writer.change(Plans.table, plan.id, [
        Plans.deletion(Deletion(now, withId: id)),
      ]);
    }
    return () => _database.write((writer) async {
      await writer.change(Folders.table, id, [Folders.deletion(null)]);
      if (wasCurrent && await _current(writer) == null) {
        await _setCurrent(writer, id);
      }
      for (final plan in await writer.all(
        Plans.table,
        where: [Plans.folderId(id)],
        bin: Bin.only,
      )) {
        // A plan that was in the bin before stays there.
        if (plan.deletion!.withId != id) continue;
        await writer.change(Plans.table, plan.id, [Plans.deletion(null)]);
      }
    });
  });

  Future<Undo> binPlan(String id) => _changePlan(
    id,
    to: (_) => Plans.deletion(Deletion(_now().utc)),
    back: (old) => Plans.deletion(old.deletion),
  );

  /// Puts the plan at the end of this folder.
  Future<Undo> movePlan(String id, {required String folderId}) =>
      _database.write((writer) async {
        final old = (await writer.one(Plans.table, id))!;
        await writer.change(Plans.table, id, [
          Plans.folderId(folderId),
          Plans.position(await endOfPlans(writer, folderId)),
        ]);
        return () => _putBack(old);
      });

  Future<Undo> archivePlan(String id) => _changePlan(
    id,
    to: (_) => Plans.archived(_now().utc),
    back: (old) => Plans.archived(old.archived),
  );

  /// Takes the plan out of the archive, as it was, to its place in its folder.
  /// If that folder is gone it goes to the end of the plans without a folder,
  /// and `folder` is null.
  Future<({Undo undo, Folder? folder})> bringBack(String id) =>
      _database.write((writer) async {
        final old = (await writer.one(Plans.table, id))!;
        final folder = old.folderId == null
            ? null
            : await writer.one(Folders.table, old.folderId!);
        final isThere = folder != null && folder.deletion == null;
        await writer.change(Plans.table, id, [
          Plans.archived(null),
          if (!isThere) ...[
            Plans.folderId(null),
            Plans.position(await endOfPlans(writer, null)),
          ],
        ]);
        return (undo: () => _putBack(old), folder: isThere ? folder : null);
      });

  /// Puts a copy with the same exercises right below the plan. [nameOf] makes
  /// a name for the first copy, the second one and so on; the first name that
  /// no plan has yet is taken.
  Future<({Undo undo, String name})> copyPlan(
    String id, {
    required String Function(String name, int number) nameOf,
  }) async {
    final copyId = newId();
    final name = await _database.write((writer) async {
      final plan = (await writer.one(Plans.table, id))!;
      final names = {for (final it in await writer.all(Plans.table)) it.name};
      var number = 1;
      while (names.contains(nameOf(plan.name, number))) {
        number++;
      }
      final name = nameOf(plan.name, number);
      // Also those in the archive and in the bin move on, so that they come
      // back to their place.
      await writer.run(
        'UPDATE plan SET position = position + 1 '
        "WHERE coalesce(folder_id, '') = ? AND position > ?",
        [plan.folderId ?? '', plan.position],
      );
      await writer.add(
        Plans.table,
        Plan(
          id: copyId,
          folderId: plan.folderId,
          name: name,
          position: plan.position + 1,
          timesPerWeek: plan.timesPerWeek,
          created: _now().utc,
        ),
      );
      for (final it in await writer.all(
        PlanExercises.table,
        where: [PlanExercises.planId(id)],
      )) {
        final itsCopy = newId();
        await writer.add(
          PlanExercises.table,
          PlanExercise(
            id: itsCopy,
            planId: copyId,
            exerciseId: it.exerciseId,
            position: it.position,
            sets: it.sets,
            target: it.target,
            restSeconds: it.restSeconds,
            weightInAllPlans: it.weightInAllPlans,
            numbersChanged: it.numbersChanged,
          ),
        );
        for (final SetGoal(:position, :goal) in await writer.goalRowsOf(
          it.id,
        )) {
          await writer.add(
            SetGoalRows.ofPlans,
            SetGoal(itsCopy, position, goal),
          );
        }
      }
      return name;
    });
    return (undo: () async => _ignore(await binPlan(copyId)), name: name);
  }

  Future<Undo> _changePlan(
    String id, {
    required Columns Function(Plan old) to,
    required Columns Function(Plan old) back,
  }) => _database.write((writer) async {
    final old = await _notErased(writer, id);
    await writer.change(Plans.table, id, [to(old)]);
    return () => _database.write((writer) async {
      await _notErased(writer, id);
      await writer.change(Plans.table, id, [back(old)]);
    });
  });

  /// Throws if the plan was erased for good: an "Undo" can come too late.
  static Future<Plan> _notErased(Writer writer, String id) async {
    final plan = await writer.one(Plans.table, id);
    if (plan == null || (plan.deletion?.isErased ?? false)) {
      throw StateError('The plan "$id" was erased');
    }
    return plan;
  }

  /// To the folder, the place and the archive it was in.
  Future<void> _putBack(Plan old) => _database.write(
    (writer) => writer.change(Plans.table, old.id, [
      Plans.folderId(old.folderId),
      Plans.position(old.position),
      Plans.archived(old.archived),
    ]),
  );

  static void _ignore(Undo _) {}

  Future<void> _addPlan(
    Writer writer, {
    required String id,
    required String name,
    required String? folderId,
  }) async => writer.add(
    Plans.table,
    Plan(
      id: id,
      folderId: folderId,
      name: name,
      position: await endOfPlans(writer, folderId),
      created: _now().utc,
    ),
  );

  /// [name], or the first of "name 2", "name 3" and so on that is not taken.
  static String _freeName(String name, List<String> taken) {
    var free = name;
    for (var number = 2; taken.contains(free); number++) {
      free = '$name $number';
    }
    return free;
  }

  static Future<Folder?> _current(Reader reader) async => (await reader.all(
    Folders.table,
    where: [Folders.isCurrent(true)],
  )).firstOrNull;

  /// Null takes the mark away.
  static Future<void> _setCurrent(Writer writer, String? id) async {
    final old = await _current(writer);
    if (old?.id == id) return;
    if (old != null) {
      await writer.change(Folders.table, old.id, [Folders.isCurrent(false)]);
    }
    if (id != null) {
      await writer.change(Folders.table, id, [Folders.isCurrent(true)]);
    }
  }

  static Future<List<Folder>> _folders(Reader reader) =>
      reader.all(Folders.table, orderBy: 'position, id');

  static Future<List<PlanLine>> _lines(Reader reader) async => [
    for (final row in await reader.sql('''
SELECT plan.*,
  (SELECT count(*) FROM plan_exercise WHERE plan_id = plan.id) AS exercises,
  (SELECT coalesce(sum(sets), 0) FROM plan_exercise
    WHERE plan_id = plan.id) AS sets,
  (SELECT max(started_day) FROM workout w
    WHERE plan_id = plan.id AND deleted_utc_ms IS NULL AND EXISTS (
      SELECT 1 FROM workout_exercise e JOIN logged_set s
      ON s.workout_exercise_id = e.id
      WHERE e.workout_id = w.id AND s.deleted_utc_ms IS NULL)) AS last_done
FROM plan
WHERE deleted_utc_ms IS NULL
ORDER BY position, created_utc_ms, id'''))
      PlanLine(
        Plans.table.recordOf(row),
        exercises: row.value(const Field('exercises')),
        sets: row.value(const Field('sets')),
        lastDone: row.value(const Field('last_done')),
      ),
  ];

  static Future<int> endOfPlans(Reader reader, String? folderId) =>
      _endOf(reader, 'plan', "coalesce(folder_id, '') = ?", [folderId ?? '']);

  /// The place after the last one. Also counts what is in the bin or in the
  /// archive, which comes back to its old place.
  static Future<int> _endOf(
    Reader reader,
    String table, [
    String where = '1',
    List<Object?> values = const [],
  ]) async => (await reader.sql(
    'SELECT coalesce(max(position) + 1, 0) AS place FROM $table WHERE $where',
    values,
  )).single.value(const Field('place'));
}
