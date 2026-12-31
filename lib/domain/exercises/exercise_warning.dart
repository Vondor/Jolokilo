// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// One line of care on the page of an exercise. To warn at one more exercise,
/// add its id here; what the line says needs a source in docs/RESEARCH.md.
enum ExerciseWarning {
  /// Lying under a bar that comes down to the throat.
  barToThroat({'barbell_guillotine_bench_press', 'neck_press'});

  const ExerciseWarning(this.exercises);

  /// Ids from the app's list.
  final Set<String> exercises;

  /// Null for almost all exercises.
  static ExerciseWarning? of(String exerciseId) =>
      values.where((it) => it.exercises.contains(exerciseId)).firstOrNull;
}
