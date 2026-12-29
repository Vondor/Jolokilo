// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// The characters a font file can draw: its table "cmap", format 4.
Set<int> _characters(File file) {
  final data = ByteData.sublistView(file.readAsBytesSync());
  int u16(int at) => data.getUint16(at);
  int u32(int at) => data.getUint32(at);

  final cmap = [
    for (var i = 0; i < u16(4); i++)
      if (u32(12 + i * 16) == 0x636D6170) u32(12 + i * 16 + 8),
  ].single;
  final table = [
    for (var i = 0; i < u16(cmap + 2); i++) cmap + u32(cmap + 4 + i * 8 + 4),
  ].firstWhere((at) => u16(at) == 4);

  final size = u16(table + 6);
  final ends = table + 14;
  final starts = ends + size + 2;
  final deltas = starts + size;
  final offsets = deltas + size;
  final found = <int>{};
  for (var i = 0; i < size; i += 2) {
    for (var c = u16(starts + i); c <= u16(ends + i) && c != 0xFFFF; c++) {
      final offset = u16(offsets + i);
      final glyph = offset == 0
          ? c + u16(deltas + i)
          : u16(offsets + i + offset + (c - u16(starts + i)) * 2);
      if (glyph & 0xFFFF != 0) found.add(c);
    }
  }
  return found;
}

void main() {
  final fonts = [
    for (final file in Directory('assets/fonts').listSync())
      if (file is File && file.path.endsWith('.ttf')) file,
  ];

  test('every weight can draw German, Polish and all texts of the app', () {
    expect(fonts, hasLength(4));
    final texts = StringBuffer(
      'ÄÖÜäöüßẞ ĄĆĘŁŃÓŚŹŻąćęłńóśźż 0123456789 ×−–·…„“”‚‘’«»%°',
    );
    for (final language in ['de', 'en', 'pl']) {
      final file = File('lib/l10n/app_$language.arb').readAsStringSync();
      for (final MapEntry(:key, :value)
          in (jsonDecode(file) as Map<String, dynamic>).entries) {
        if (!key.startsWith('@')) texts.write(value);
      }
    }
    final needed = texts.toString().runes.toSet();
    for (final font in fonts) {
      final missing = needed.difference(_characters(font));
      expect(
        missing.map(String.fromCharCode),
        isEmpty,
        reason: '${font.path} cannot draw these',
      );
    }
  });
}
