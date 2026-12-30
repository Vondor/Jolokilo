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
///
/// From [least] to [most] a value is believed. This only catches slips such as
/// a forgotten comma, and says nothing about anybody's body. Our own choice.
enum BodyMeasure {
  weight(
    'weight',
    BodyUnit.grams,
    position: 0,
    least: 20 * 1000,
    most: 500 * 1000,
  ),
  bodyFat(
    'body_fat',
    BodyUnit.hundredthPercent,
    position: 1,
    least: 1 * 100,
    most: 80 * 100,
  ),
  muscleMass(
    'muscle_mass',
    BodyUnit.grams,
    position: 2,
    least: 5 * 1000,
    most: 250 * 1000,
  ),
  waist(
    'waist',
    BodyUnit.millimetres,
    position: 3,
    least: 30 * 10,
    most: 300 * 10,
  ),
  upperArm(
    'upper_arm',
    BodyUnit.millimetres,
    position: 4,
    least: 10 * 10,
    most: 100 * 10,
  );

  const BodyMeasure(
    this.id,
    this.unit, {
    required this.position,
    required this.least,
    required this.most,
  });

  /// The one with this key; null for a body part the user added.
  static BodyMeasure? of(String id) =>
      values.where((it) => it.id == id).firstOrNull;

  final String id;
  final BodyUnit unit;
  final int position;

  /// In [unit], as [most].
  final int least;
  final int most;

  BodyPart get part => BodyPart(id: id, unit: unit, position: position);
}

/// Those with a chart in the tab itself (picture 4.7). The others have a row
/// there and a page of their own.
const measuresInTab = [
  BodyMeasure.weight,
  BodyMeasure.bodyFat,
  BodyMeasure.muscleMass,
];

/// One the user added is measured in centimetres, from 1 to 300.
const _leastOwn = 1 * 10;
const _mostOwn = 300 * 10;

extension BodyPartValues on BodyPart {
  int get least => BodyMeasure.of(id)?.least ?? _leastOwn;
  int get most => BodyMeasure.of(id)?.most ?? _mostOwn;

  bool believes(int value) => value >= least && value <= most;

  /// What a typed number means in the unit of this body part, with a comma or
  /// a point; null if it is no number or outside the limits. Nothing is
  /// rounded.
  int? valueFrom(String text) {
    final value = switch (unit) {
      BodyUnit.grams => gramsFromKilos(text),
      _ => _wholeFrom(text, decimals: unit.decimals),
    };
    return value != null && believes(value) ? value : null;
  }
}

extension BodyUnitDecimals on BodyUnit {
  /// How many places a kilo, centimetre or percent has behind the comma.
  int get decimals => switch (this) {
    BodyUnit.grams => 3,
    BodyUnit.millimetres => 1,
    BodyUnit.hundredthPercent => 2,
  };

  /// One kilo, centimetre or percent.
  int get one => switch (this) {
    BodyUnit.grams => 1000,
    BodyUnit.millimetres => 10,
    BodyUnit.hundredthPercent => 100,
  };
}

/// `17,5` with 2 decimals is 1750. No floating point, as in `kilos.dart`.
int? _wholeFrom(String text, {required int decimals}) {
  final match = RegExp('^(\\d{1,6})(?:[.,](\\d{0,$decimals}))?\$')
      .firstMatch(text.trim());
  return match == null
      ? null
      : int.parse(match[1]! + (match[2] ?? '').padRight(decimals, '0'));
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
