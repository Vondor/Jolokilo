// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _texts(String language) => {
  for (final entry in (jsonDecode(
    File('lib/l10n/app_$language.arb').readAsStringSync(),
  ) as Map<String, dynamic>).entries)
    if (!entry.key.startsWith('@')) entry.key: entry.value,
};

void main() {
  test('the languages are German, English and Polish', () {
    final files = [
      for (final file in Directory('lib/l10n').listSync())
        if (file.path.endsWith('.arb')) file.uri.pathSegments.last,
    ]..sort();
    expect(files, ['app_de.arb', 'app_en.arb', 'app_pl.arb']);
  });

  for (final language in ['de', 'pl']) {
    test('every text exists in $language', () {
      final texts = _texts(language);
      expect(texts.keys.toSet(), _texts('en').keys.toSet());
      expect(texts.values, everyElement(isNotEmpty));
    });
  }

  for (final language in ['de', 'en', 'pl']) {
    test('every text in $language stands in the block of its area', () {
      final all = jsonDecode(
        File('lib/l10n/app_$language.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      String? area;
      for (final key in all.keys) {
        if (key.startsWith('@@x-') && key.endsWith('-end')) {
          expect(key, '@@x-$area-end');
          area = null;
        } else if (key.startsWith('@@x-')) {
          expect(area, isNull, reason: 'the block $area has no end');
          area = key.substring(4);
        } else if (key != '@@locale') {
          expect(area, isNotNull, reason: '$key stands between two blocks');
          expect(key, matches('^@?$area[A-Z]'), reason: 'wrong block or name');
        }
      }
    });
  }
}
