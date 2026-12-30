// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/body/body_history.dart';
import 'package:jolokilo/domain/body/body_measure.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/exercise_progress.dart';

/// The oldest first, as people write it down.
BodyHistory historyOf(List<(String, int)> entries) => BodyHistory(
  BodyMeasure.weight.part,
  [
    for (final (i, (day, grams)) in entries.indexed)
      Measurement(
        id: '$i',
        bodyPartId: 'weight',
        value: grams,
        when: Moment(DateTime.parse('${day}T07:00:00Z'), offsetMinutes: 60),
      ),
  ].reversed.toList(),
);

void main() {
  test('every measurement is there, also an outlier and two on one day', () {
    final history = historyOf([
      ('2025-06-01', 90000),
      ('2026-12-01', 81000),
      ('2026-12-02', 95000),
      ('2026-12-02', 81100),
    ]);
    List<int> shown(ProgressSpan span) => [
      for (final it in history.shownIn(span, today: '2026-12-29')) it.value,
    ];
    expect(shown(ProgressSpan.months), [81000, 95000, 81100]);
    expect(shown(ProgressSpan.all), [90000, 81000, 95000, 81100]);
    // A year shows nothing that three months don't.
    expect(history.spans(today: '2026-12-29'), [
      ProgressSpan.months,
      ProgressSpan.all,
    ]);
  });

  test('evened out: the average of a day and the six before it', () {
    final line = historyOf([
      ('2026-11-01', 90000),
      ('2026-12-01', 81000),
      ('2026-12-02', 82000),
      ('2026-12-02', 83000),
      ('2026-12-07', 80000),
      ('2026-12-08', 79000),
    ]).evened;
    expect(line, [
      // Nothing from before a gap, and one point for each day.
      (day: '2026-11-01', value: 90000.0),
      (day: '2026-12-01', value: 81000.0),
      (day: '2026-12-02', value: 82000.0),
      (day: '2026-12-07', value: 81500.0),
      (day: '2026-12-08', value: 81000.0),
    ]);
  });

  test('nothing to even out with one measurement a week or on one day', () {
    expect(
      historyOf([
        ('2026-12-01', 81000),
        ('2026-12-08', 82000),
        ('2026-12-15', 81000),
      ]).evened,
      isEmpty,
    );
    expect(
      historyOf([
        ('2026-12-01', 81000),
        ('2026-12-01', 82000),
        ('2026-12-01', 81000),
      ]).evened,
      isEmpty,
    );
  });
}
