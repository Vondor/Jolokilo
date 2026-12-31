// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/model/records.dart';
import '../../domain/plans/plan_content.dart';
import '../../domain/plans/set_goals.dart';
import '../database.dart';
import '../exercises/exercise_library.dart';
import '../exercises/exercise_list.dart';
import '../tables.dart';

/// The folder marked "Training now" with its plans, in their order there.
final class CurrentSplit {
  const CurrentSplit(this.folder, this.plans, {required this.hasPlans});

  /// Null if no folder is marked.
  final Folder? folder;

  /// Those that are neither in the archive nor in the bin.
  final List<PlanContent> plans;

  /// Whether there is any folder or plan at all.
  final bool hasPlans;
}

extension CurrentSplitStore on JolokiloDatabase {
  Future<CurrentSplit> currentSplit(ExerciseList list) => readTogether((
    reader,
  ) async {
    final folders = await reader.all(Folders.table);
    final folder = folders.where((it) => it.isCurrent).firstOrNull;
    if (folder == null) {
      final anyPlan = await reader.all(Plans.table, limit: 1);
      return CurrentSplit(
        null,
        const [],
        hasPlans: folders.isNotEmpty || anyPlan.isNotEmpty,
      );
    }
    final plans = await reader.all(
      Plans.table,
      where: [Plans.folderId(folder.id), Plans.archived(null)],
      orderBy: 'position, created_utc_ms, id',
    );
    const inFolder =
        'plan_id IN (SELECT id FROM plan WHERE folder_id = ? '
        'AND archived_utc_ms IS NULL AND deleted_utc_ms IS NULL)';
    const exercises = '(SELECT exercise_id FROM plan_exercise WHERE $inFolder)';
    final rows = [
      for (final row in await reader.sql(
        'SELECT * FROM plan_exercise WHERE $inFolder '
        'ORDER BY position, rowid',
        [folder.id],
      ))
        PlanExercises.table.recordOf(row),
    ];
    final goals = [
      for (final row in await reader.sql(
        'SELECT * FROM plan_set_goal WHERE plan_exercise_id IN '
        '(SELECT id FROM plan_exercise WHERE $inFolder)',
        [folder.id],
      ))
        SetGoalRows.ofPlans.recordOf(row),
    ];
    final known = knownFrom(
      [
        // Also from the bin: a plan that has it would still train it.
        for (final row in await reader.sql(
          'SELECT * FROM exercise WHERE id IN $exercises',
          [folder.id],
        ))
          Exercises.table.recordOf(row),
      ],
      [
        for (final row in await reader.sql(
          'SELECT * FROM exercise_muscle WHERE exercise_id IN $exercises',
          [folder.id],
        ))
          MuscleUses.ofExercises.recordOf(row),
      ],
      list,
    );
    return CurrentSplit(folder, [
      for (final plan in plans)
        PlanContent(plan, [
          for (final row in rows)
            if (row.planId == plan.id)
              PlannedExercise(
                row,
                known[row.exerciseId]!,
                goals: SetGoals.stored(
                  row.sets,
                  row.target,
                  goals.where((it) => it.ownerId == row.id),
                ),
              ),
        ]),
    ], hasPlans: true);
  });

  /// Stores for each plan id how often a week the plan is done. A plan that was
  /// erased in the meantime is left out.
  Future<void> setTimesPerWeek(Map<String, int> times) => write((writer) async {
    for (final MapEntry(key: id, value: count) in times.entries) {
      await writer.run('UPDATE plan SET times_per_week = ? WHERE id = ?', [
        count,
        id,
      ]);
    }
  });
}
