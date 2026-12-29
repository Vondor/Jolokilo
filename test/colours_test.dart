// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The one place for colours is the theme (D-023). The pictures have some of
/// their own; `layout.dart` holds a number that only looks like a colour.
const _pictures = 'lib/pictures/picture_colours.dart';
const _allowed = [
  'lib/app/theme.dart',
  _pictures,
  'lib/l10n/generated/',
  'lib/data/layout.dart',
];

/// Every way to write a colour, also in the short form without the class.
final _colour = RegExp(
  [
    // Color(0x..), Color.fromARGB(..), Color.new
    r'\b(Material|MaterialAccent|CupertinoDynamic)?Color\s*[.(]',
    // Color a = .new(..)
    r'\bColor\?*\s+\w+\s*=\s*(const\s+)?\.\s*new\b',
    // Colors.red
    r'\b(Cupertino)?Colors\s*\.',
    r'\bHS[LV]Color\b',
    // .fromARGB(..), .fromRGBO(..)
    r'\.\s*from(ARGB|RGBO|AHSL|AHSV|Seed|Swatch)\b',
    // .from(alpha: 1, red: ..), .withValues(red: ..), but not one that only
    // changes how much shines through
    r'\.\s*(from|withValues)\s*\((?:[^()]|\([^()]*\))*?\b(red|green|blue)\s*:',
    r'\.\s*with(Red|Green|Blue)\b',
    // 0xFF1F7A50, 0xFF_1F_7A_50
    r'\b0[xX](_*[0-9A-Fa-f]){8}\b',
    r"""['"]#[0-9A-Fa-f]{3,8}['"]""",
    // Theme data would bring its own colours.
    r'\b(ThemeData|ColorScheme)\s*[.(]',
  ].join('|'),
);

/// A comment, but not the "//" of an address.
final _comment = RegExp(r'(?<!:)//.*');

Iterable<String> findColours(String path, String code) sync* {
  final lines = code.split('\n');
  // As a whole, because the formatter puts long calls on several lines.
  final text = code.replaceAll(_comment, '');
  final found = {
    for (final match in _colour.allMatches(text))
      '\n'.allMatches(text.substring(0, match.start)).length,
  };
  for (final line in found) {
    yield '$path:${line + 1}: ${lines[line].trim()}';
  }
}

/// The colours a file writes as numbers.
Set<String> _codes(String path) => {
  for (final match in RegExp(
    '0x[0-9A-F]{8}',
  ).allMatches(File(path).readAsStringSync()))
    match[0]!,
};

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

  test('no colour is written in the theme and in the pictures', () {
    expect(_codes('lib/app/theme.dart'), isNotEmpty);
    expect(
      _codes('lib/app/theme.dart').intersection(_codes(_pictures)),
      isEmpty,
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
      'const Color a = .fromARGB(255, 1, 2, 3);',
      'const Color a = .fromRGBO(1, 2, 3, 1);',
      'const Color a = .from(alpha: 1, red: 0, green: 0, blue: 1);',
      'const Color a = .new(4280253008);',
      'color: base.withValues(red: 0.5),',
      'color: base.withValues(\n  alpha: min(a, 1),\n  blue: 0.5,\n),',
      'color: base.withRed(3),',
      'color: base.withGreen(3),',
      'color: base.withBlue(3),',
      'final value = 0xFF_1F_7A_50;',
      'final value = 0XFF1F7A50;',
      'final make = Color.new;',
      'final make = Color.fromARGB;',
      'const MaterialColor(4280253008, {})',
      'ColorScheme a = .fromSeed(seedColor: b);',
      "open('https://example.org', Colors.red)",
      'Theme(data: ThemeData.dark(),',
    ]) {
      expect(findColours('x', line), hasLength(1), reason: line);
    }
    for (final line in [
      'final Color color;',
      'Color? get color => context.colors.muted;',
      '// Colors.red would be wrong',
      'color: context.colors.background.withValues(alpha: 0.5),',
      'DateTime.now().from(other)',
      'color: colors.ink.withAlpha(20),',
    ]) {
      expect(findColours('x', line), isEmpty, reason: line);
    }
  });
}
