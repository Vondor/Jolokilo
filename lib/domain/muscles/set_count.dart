// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';

/// Half sets that one set gives a muscle in this [role]. The half for a
/// helping muscle fits the study data best (`docs/RESEARCH.md`, [2]).
int halfSetsFor(MuscleRole role) => switch (role) {
  MuscleRole.main => 2,
  MuscleRole.helping => 1,
  MuscleRole.light => 0,
};

/// How many sets a week. Always exact: sets are added up in halves, and the
/// average of two weeks is at most a quarter finer. Nothing is ever rounded,
/// so the number on the screen and its level can't contradict each other.
final class SetCount {
  /// [halves] counted in one week.
  const SetCount.halves(int halves) : _quarters = halves * 2;

  /// The average per week of [halves] counted in two weeks.
  const SetCount.halvesInTwoWeeks(int halves) : _quarters = halves;

  final int _quarters;

  /// 10.5 sets are 1050, for `Formats.decimal(it, decimals: 2)`.
  int get hundredths => _quarters * 25;

  bool get isNone => _quarters == 0;

  /// Compared with a whole number of sets: below zero if this is less.
  int compareToSets(int sets) => _quarters.compareTo(sets * 4);

  @override
  bool operator ==(Object other) =>
      other is SetCount && other._quarters == _quarters;

  @override
  int get hashCode => _quarters.hashCode;

  @override
  String toString() => '${_quarters / 4} sets a week';
}
