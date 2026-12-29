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
}
