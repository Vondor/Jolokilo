// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/records.dart';
import '../../domain/plans/plan_library.dart';
import '../columns.dart';
import '../database.dart';
import '../new_id.dart';
import '../tables.dart';

/// Takes one step back. It only touches what that step changed.
typedef Undo = Future<void> Function();

/// Folders, plans and the archive. Nothing here erases anything: what is
/// deleted goes to the bin.
///
/// Make one where it is needed: `PlanStore(context.services.database)`.
final class PlanStore {
  const PlanStore(this._database);

  final JolokiloDatabase _database;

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
    final now = DateTime.now();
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
    to: (_) => Plans.deletion(Deletion(DateTime.now())),
    back: (old) => Plans.deletion(old.deletion),
  );

  /// Puts the plan at the end of this folder.
  Future<Undo> movePlan(String id, {required String folderId}) =>
      _database.write((writer) async {
        final old = (await writer.one(Plans.table, id))!;
        await writer.change(Plans.table, id, [
          Plans.folderId(folderId),
          Plans.position(await _endOfPlans(writer, folderId)),
        ]);
        return () => _putBack(old);
      });

  Future<Undo> archivePlan(String id) => _changePlan(
    id,
    to: (_) => Plans.archived(DateTime.now()),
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
            Plans.position(await _endOfPlans(writer, null)),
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
          created: DateTime.now(),
        ),
      );
      for (final it in await writer.all(
        PlanExercises.table,
        where: [PlanExercises.planId(id)],
      )) {
        await writer.add(
          PlanExercises.table,
          PlanExercise(
            id: newId(),
            planId: copyId,
            exerciseId: it.exerciseId,
            position: it.position,
            sets: it.sets,
            target: it.target,
            restSeconds: it.restSeconds,
            weightInAllPlans: it.weightInAllPlans,
            weightChanged: it.weightChanged,
          ),
        );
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
    final old = (await writer.one(Plans.table, id))!;
    await writer.change(Plans.table, id, [to(old)]);
    return () => _database.write(
      (writer) => writer.change(Plans.table, id, [back(old)]),
    );
  });

  /// To the folder, the place and the archive it was in.
  Future<void> _putBack(Plan old) => _database.write(
    (writer) => writer.change(Plans.table, old.id, [
      Plans.folderId(old.folderId),
      Plans.position(old.position),
      Plans.archived(old.archived),
    ]),
  );

  static void _ignore(Undo _) {}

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
  (SELECT max(started_day) FROM workout
    WHERE plan_id = plan.id AND deleted_utc_ms IS NULL) AS last_done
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

  static Future<int> _endOfPlans(Reader reader, String? folderId) =>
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
