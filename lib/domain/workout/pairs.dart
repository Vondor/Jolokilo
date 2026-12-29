// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/records.dart';
import 'effort_rules.dart';
import 'warmups.dart';

/// For each of [today]'s sets the one of [lastTime] it is compared with, or
/// null. Both lists are in their order, with warm-ups.
///
/// 1. Sets with the same numbers belong together, best those at the same
///    place, whatever counts as a warm-up. So the same workout again is never
///    better, and after one raised set just that one and its old self are left.
/// 2. Every other set that counts is compared with the one of closest weight
///    among those left that counted; a warm-up only if it had the same place.
/// 3. What is left are today's warm-ups. Each is compared with a set that
///    counted at the same place, if that is still there.
///
/// Two warm-ups are never compared.
List<LoggedSet?> pairWithLastTime(
  List<LoggedSet> today,
  List<LoggedSet> lastTime,
) {
  final found = <int, LoggedSet>{};
  final left = lastTime.asMap().map(MapEntry.new);
  void pair(int index, int? before) {
    if (before != null) found[index] = left.remove(before)!;
  }

  void pairSame(int index, Iterable<int> places) => pair(
    index,
    places
        .where((it) => left[it]?.done.isSameAs(today[index].done) ?? false)
        .firstOrNull,
  );
  final places = [for (var index = 0; index < today.length; index++) index];
  for (final index in places) {
    pairSame(index, [index]);
  }
  for (final index in places) {
    if (!found.containsKey(index)) pairSame(index, [...left.keys]);
  }

  int weight(LoggedSet set) => set.done.weightGrams ?? 0;
  for (final index in places) {
    final set = today[index];
    if (found.containsKey(index) || set.countsAsWarmup) continue;
    int? closest;
    int distance(int place) => (weight(left[place]!) - weight(set)).abs();
    for (final MapEntry(key: place, value: before) in left.entries) {
      if (before.countsAsWarmup && place != index) continue;
      if (closest == null || distance(place) < distance(closest)) {
        closest = place;
      }
    }
    pair(index, closest);
  }
  for (final index in places) {
    if (!found.containsKey(index) && left.containsKey(index)) {
      pair(index, index);
    }
  }
  return [
    for (final index in places)
      if (today[index].countsAsWarmup && (found[index]?.countsAsWarmup ?? true))
        null
      else
        found[index],
  ];
}
