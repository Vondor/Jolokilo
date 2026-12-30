// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/muscles/trained_sets.dart';
import 'package:jolokilo/features/muscles/muscle_texts.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';

PlanTimes _times(String name, int done, int wanted) => PlanTimes(
  Plan(
    id: name,
    folderId: null,
    name: name,
    position: 0,
    created: DateTime.utc(2026),
  ),
  done: done,
  wanted: wanted,
);

void main() {
  for (final (language, expected) in [
    (
      'en',
      'In 14 days: A not at all instead of once, B once instead of twice, '
          'C twice instead of 4 times, D 3 instead of 4 times.',
    ),
    (
      'de',
      'In 14 Tagen: A gar nicht statt einmal, B einmal statt zweimal, '
          'C zweimal statt 4-mal, D 3- statt 4-mal.',
    ),
    (
      'pl',
      'W ciągu 14 dni: A ani razu zamiast jednego razu, '
          'B raz zamiast dwóch razy, C dwa razy zamiast 4 razy, '
          'D 3 zamiast 4 razy.',
    ),
  ]) {
    test('how often each plan was done, $language', () {
      final (_, line) = lookupAppLocalizations(Locale(language)).doneLess([
        _times('A', 0, 1),
        _times('B', 1, 2),
        _times('C', 2, 4),
        _times('D', 3, 4),
        _times('E', 4, 4),
      ], TrainedPeriod.fourteenDays)!;
      expect(line, expected);
    });
  }
}
