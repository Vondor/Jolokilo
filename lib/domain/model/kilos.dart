// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Weights are whole grams everywhere in the app. These two functions are the
/// only way to and from kilos; they never use floating point numbers, so 82.5
/// stays 82.5.
library;

final _kilos = RegExp(r'^(\d{1,6})(?:[.,](\d{0,3}))?$');

/// `82.5` or `82,5` as 82500; null if this is no weight in kilos.
int? gramsFromKilos(String text) {
  final match = _kilos.firstMatch(text.trim());
  if (match == null) return null;
  return int.parse(match[1]!) * 1000 +
      int.parse((match[2] ?? '').padRight(3, '0'));
}

/// 82500 as `82.5`, without zeros at the end. [separator] is the sign of the
/// language the user reads.
String kilosFromGrams(int grams, {String separator = '.'}) {
  if (grams < 0) throw ArgumentError.value(grams, 'grams', 'below zero');
  final rest = '${grams % 1000}'
      .padLeft(3, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return rest.isEmpty ? '${grams ~/ 1000}' : '${grams ~/ 1000}$separator$rest';
}
