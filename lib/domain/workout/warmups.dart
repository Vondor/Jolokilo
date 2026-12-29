// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/records.dart';

/// A set is heavy from this share of the day's heaviest set on, in percent.
/// Our own choice, not a study result; one tap of the user corrects it.
const heavyFromPercent = 80;

extension WarmupOfSet on LoggedSet {
  /// What the user said wins over what the app computed.
  bool get countsAsWarmup => warmupByUser ?? isWarmup;
}

bool _isHeavy(LoggedSet set, int heaviest) =>
    (set.done.weightGrams ?? 0) * 100 >= heaviest * heavyFromPercent;

/// Which of [sets], all of one exercise in one workout and in their order, the
/// app takes for warm-ups: those before the first heavy one that are lighter
/// than heavy. A set the user called a warm-up is never the heavy one. Without
/// weight there are no warm-ups.
List<bool> computeWarmups(List<LoggedSet> sets) {
  final real = sets.where(
    (it) => it.warmupByUser != true && it.done.weightGrams != null,
  );
  final heaviest = real.fold(
    0,
    (most, it) => it.done.weightGrams! > most ? it.done.weightGrams! : most,
  );
  final firstHeavy = sets.indexWhere(
    (it) => it.warmupByUser != true && _isHeavy(it, heaviest),
  );
  return [
    for (final (index, set) in sets.indexed)
      set.done.weightGrams != null &&
          index < firstHeavy &&
          !_isHeavy(set, heaviest),
  ];
}

/// Whether the user is still warming up in the middle of an exercise: so far
/// every set is light compared with [expectedGrams], what the first real set
/// weighed last time or weighs in the changed plan, and the last one is
/// heavier than the one before. Whoever repeats a light weight or says that it
/// was no warm-up trains light today.
bool isStillWarmingUp(List<LoggedSet> sets, int? expectedGrams) {
  if (expectedGrams == null || expectedGrams == 0) return false;
  final open = [...sets.where((it) => it.warmupByUser != true)];
  if (open.isEmpty) return false;
  if (open.any(
    (it) =>
        it.warmupByUser == false ||
        it.done.weightGrams == null ||
        _isHeavy(it, expectedGrams),
  )) {
    return false;
  }
  return open.length == 1 ||
      open.last.done.weightGrams! > open[open.length - 2].done.weightGrams!;
}
