// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/choices.dart';
import '../model/kilos.dart';
import '../model/moment.dart';
import '../model/records.dart';

/// What the app itself can measure on a body. Each one is a row of `body_part`
/// whose id is [id]; `BodyStore` makes that row together with the first entry.
/// Another one is only another line here. A line that was in a build a person
/// used never changes its id or unit.
enum BodyMeasure {
  weight('weight', BodyUnit.grams, position: 0);

  const BodyMeasure(this.id, this.unit, {required this.position});

  /// The one with this key; null for a body part the user added.
  static BodyMeasure? of(String id) =>
      values.where((it) => it.id == id).firstOrNull;

  final String id;
  final BodyUnit unit;
  final int position;

  BodyPart get part => BodyPart(id: id, unit: unit, position: position);
}

/// From here to there a body weight is believed, in grams. It only catches
/// slips such as a forgotten comma, and says nothing about anybody's weight.
/// Our own choice.
const leastBodyGrams = 20 * 1000;
const mostBodyGrams = 500 * 1000;

bool isBodyWeight(int grams) =>
    grams >= leastBodyGrams && grams <= mostBodyGrams;

/// The grams a typed body weight means, with a comma or a point; null if it is
/// no number or outside the limits. Nothing is rounded.
int? bodyGramsFrom(String text) {
  final grams = gramsFromKilos(text);
  return grams != null && isBodyWeight(grams) ? grams : null;
}

/// When something was measured of which the user only says the [day].
///
/// The day an entry already had keeps its time, and today is [now]. Nobody
/// knows the time on another day: it counts as noon, so that it is never more
/// than half a day off. Lists show the day alone.
Moment measuredOn(String day, {required Moment now, Moment? before}) {
  if (before != null && before.day == day) return before;
  if (now.day == day) return now;
  return Moment.here(DateTime.parse('${day}T12:00:00'));
}
