// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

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
///    among those left that counted. A warm-up only if it had the same place
///    and today is at least as heavy: a light day has nothing to do with the
///    warm-ups of a heavy one.
/// 3. What is left are today's warm-ups. Each is compared with a set that
///    counted at the same place, if that is still there.
///
/// Two warm-ups are never compared.
///
/// If the planned sets differ, [belong] says for a set of today and one of
/// last time, by their indexes, whether both are the same set of the plan with
/// the same goal. After those with the same numbers at the same place, such
/// sets go together.
List<LoggedSet?> pairWithLastTime(
  List<LoggedSet> today,
  List<LoggedSet> lastTime, {
  bool Function(int index, int before)? belong,
}) {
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
  if (belong != null) {
    for (final index in places) {
      if (found.containsKey(index)) continue;
      pair(index, left.keys.where((it) => belong(index, it)).firstOrNull);
    }
  }
  for (final index in places) {
    if (!found.containsKey(index)) pairSame(index, [...left.keys]);
  }

  int weight(LoggedSet set) => set.done.weightGrams ?? 0;
  int heaviest(List<LoggedSet> sets) => sets.map(weight).fold(0, max);
  final isAsHeavy = heaviest(today) >= heaviest(lastTime);
  for (final index in places) {
    final set = today[index];
    if (found.containsKey(index) || set.countsAsWarmup) continue;
    int? closest;
    int distance(int place) => (weight(left[place]!) - weight(set)).abs();
    for (final MapEntry(key: place, value: before) in left.entries) {
      if (before.countsAsWarmup && !(isAsHeavy && place == index)) continue;
      if (closest == null || distance(place) < distance(closest)) {
        closest = place;
      }
    }
    pair(index, closest);
  }
  for (final index in places) {
    if (found.containsKey(index) || !today[index].countsAsWarmup) continue;
    if (left.containsKey(index)) pair(index, index);
  }
  return [
    for (final index in places)
      if (today[index].countsAsWarmup && (found[index]?.countsAsWarmup ?? true))
        null
      else
        found[index],
  ];
}
