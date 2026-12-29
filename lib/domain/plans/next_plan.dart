// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'plan_library.dart';

/// The newest finished workout of a plan, whichever way it was started.
final class PlanTrained {
  const PlanTrained({
    required this.planId,
    required this.folderId,
    required this.position,
    required this.started,
    required this.day,
  });

  final String planId;

  /// Where the plan is now, also if it is in the archive or in the bin.
  final String? folderId;
  final int position;
  final DateTime started;

  /// The day at the place where the workout started, as `2026-12-29`.
  final String day;
}

/// What the home screen offers: one plan to start and those beside it. The
/// rule in words is in `docs/WORKOUT_RULES.md`, "The next workout".
final class NextPlan {
  const NextPlan._(this.plan, this.others);

  /// Null if there is no plan to offer: the current folder is empty, or there
  /// are no plans outside the archive.
  static NextPlan? of(PlanLibrary library, List<PlanTrained> trained) {
    final current = library.current;
    return current == null
        ? _newest(library)
        : _inFolder(library.plansIn(current.id), [
            for (final it in trained)
              if (it.folderId == current.id) it,
          ]);
  }

  final PlanLine plan;

  /// The other plans of the same place, in their order.
  final List<PlanLine> others;

  static NextPlan? _inFolder(List<PlanLine> plans, List<PlanTrained> trained) {
    if (plans.isEmpty) return null;
    var first = 0;
    if (trained.isNotEmpty) {
      final last = trained.reduce(
        (a, b) => b.started.isAfter(a.started) ? b : a,
      );
      final index = plans.indexWhere((it) => it.plan.id == last.planId);
      // A plan that is in the archive or the bin still has its place.
      first = index >= 0
          ? index + 1
          : plans.indexWhere((it) => it.plan.position > last.position);
      if (first < 0) first = 0;
    }
    return _from([
      for (var i = 0; i < plans.length; i++) plans[(first + i) % plans.length],
    ], plans);
  }

  static NextPlan? _newest(PlanLibrary library) {
    final places = [
      library.withoutFolder,
      for (final folder in library.folders) library.plansIn(folder.id),
    ];
    final newestFirst = [for (final place in places) ...place]
      ..sort((a, b) => b.plan.created.compareTo(a.plan.created));
    final next = _from(newestFirst, newestFirst);
    return next == null
        ? null
        : _from([next.plan], places.firstWhere((it) => it.contains(next.plan)));
  }

  /// A plan without exercises can't be started, so it only comes if there is
  /// no other.
  static NextPlan? _from(List<PlanLine> inTurn, List<PlanLine> place) {
    if (inTurn.isEmpty) return null;
    final plan = inTurn.firstWhere(
      (it) => it.exercises > 0,
      orElse: () => inTurn.first,
    );
    return NextPlan._(plan, [
      for (final it in place)
        if (it != plan) it,
    ]);
  }
}
