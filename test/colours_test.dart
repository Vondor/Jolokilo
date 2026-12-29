// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The one place for colours is the theme (D-023). The drawings hold their own
/// data.
const _allowed = ['lib/app/theme.dart', 'lib/pictures/', 'lib/l10n/generated/'];

/// `Color(0x..)`, `Color.fromARGB(..)`, `Colors.red`, `HSLColor`, `0xFF1F7A50`,
/// `'#1F7A50'`, and theme data that would bring its own colours.
final _colour = RegExp(
  r'\bColor\s*(\.\w+\s*)?\(|\b(Cupertino)?Colors\s*\.|\bHS[LV]Color\b|'
  r'''\b0x[0-9A-Fa-f]{8}\b|['"]#[0-9A-Fa-f]{3,8}['"]|\bThemeData\s*[.(]|'''
  r'\bColorScheme\s*[.(]',
);

Iterable<String> findColours(String path, String code) sync* {
  for (final (index, line) in code.split('\n').indexed) {
    final text = line.split('//').first;
    if (_colour.hasMatch(text)) yield '$path:${index + 1}: ${line.trim()}';
  }
}

void main() {
  test('no colour is written outside the theme', () {
    final found = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !_allowed.any(file.path.startsWith))
          ...findColours(file.path, file.readAsStringSync()),
    ];
    expect(
      found,
      isEmpty,
      reason: 'Use context.colors, or add it to theme.dart',
    );
  });

  test('the check sees every way to write a colour', () {
    for (final line in [
      'final a = Color(0xFF1F7A50);',
      'const Color.fromARGB(255, 1, 2, 3)',
      'color: Colors.red,',
      'CupertinoColors.systemRed',
      'HSLColor.fromAHSL(1, 2, 0, 0)',
      'final value = 0xFF1F7A50;',
      "parse('#1F7A50')",
      'Theme(data: ThemeData.dark(),',
    ]) {
      expect(findColours('x', line), hasLength(1), reason: line);
    }
    for (final line in [
      'final Color color;',
      'Color? get color => context.colors.muted;',
      '// Colors.red would be wrong',
    ]) {
      expect(findColours('x', line), isEmpty, reason: line);
    }
  });
}
