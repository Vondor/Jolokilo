// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/data/database.dart';

import 'sample_split.dart';
import 'sample_training.dart';

/// The plan "Push" for two years: it began small, got more sets, was left alone
/// for months, and lost and gained exercises.
Future<void> fillPlanHistory(Writer writer) async {
  await fillSplit(writer, plans: trainedPlans);
  for (final (days, exercises) in [
    (700, {'bench_press': 3}),
    (686, {'bench_press': 3}),
    (670, {'bench_press': 3, 'overhead_press': 2}),
    (400, {'bench_press': 4, 'overhead_press': 3}),
    (390, {'bench_press': 4, 'overhead_press': 3}),
    (85, {'bench_press': 4}),
    (78, {'bench_press': 4, 'overhead_press': 3}),
    (50, {'overhead_press': 3}),
    (43, {'bench_press': 4, 'overhead_press': 3}),
    (36, {'bench_press': 4, 'incline_press': 2, 'overhead_press': 3}),
    (22, push),
    (15, push),
    (8, push),
    (1, push),
  ]) {
    await logWorkout(writer, daysBefore(days), exercises, plan: 'push');
  }
}

/// "Push" for five years, twice a week with changing sets, and once five months
/// without it.
Future<void> fillYearsOfPlan(Writer writer) async {
  await fillSplit(writer, plans: trainedPlans);
  for (var (i, days) = (0, 1800); days > 0; days -= i++ % 2 == 0 ? 3 : 4) {
    if (days > 600 && days < 750) continue;
    await logWorkout(writer, daysBefore(days), {
      'bench_press': 2 + (1800 - days) ~/ 500 + i * 7 % 5 ~/ 2,
      if (i % 5 != 0) 'overhead_press': 1 + i * 5 % 4,
      if (days < 900) 'incline_press': 1 + i % 3,
    }, plan: 'push');
  }
}
