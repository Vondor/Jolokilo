// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';

void main() {
  const zwnj = '\u200C', zwj = '\u200D';

  test('a name of which nobody sees anything is empty', () {
    for (final sign in [
      ' ', '\u00A0', '\u200B', '\u3164', '\uFFA0', '\u2800', '\u034F', //
      '\u115F', '\u1160', '\u115F\u1160', '\u17B4', '\uFE0F', '\u0301',
      '\u{E0100}', '\u{E0001}', '\u{1D159}', '\uFFFC', '\u2065', zwj, zwnj,
      '$zwj\u034F', '$zwnj\u3164$zwj', ' $zwj',
    ]) {
      for (final name in [sign, sign * 2, sign * 300]) {
        expect(shareableName(name), '', reason: sign.runes.toList().toString());
      }
    }
  });

  test('what nobody sees leaves no gap and no pile in a name', () {
    for (final (name, clean) in [
      ('\u3164\u3164Push\u2800', 'Push'),
      ('Push${'\u3164' * 50}Day', 'Push Day'),
      ('Pu\u034Fsh', 'Push'),
      ('Pu${zwj * 90}sh', 'Pu${zwj}sh'),
      ('Pu${'$zwnj$zwj' * 90}sh', 'Pu${zwnj}sh'),
      ('$zwj$zwj Push', 'Push'),
      ('\u0301Push \u0301Day', 'Push Day'),
      ('Push${'\u115F\u1160' * 40}', 'Push'),
      // Joiners between them do not make a pile of accents possible.
      ('e${'\u0301$zwj' * 40}', 'e${'\u0301$zwj' * 3}\u0301'),
      ('e${'\u0301\u034F' * 40}', 'e${'\u0301' * 4}'),
      // Text hidden behind a flag, and one that is no flag.
      ('\u{1F3F4}\u{E0067}\u{E0062}\u{E0061}\u{E007F}A', '\u{1F3F4}A'),
    ]) {
      expect(shareableName(name), clean);
    }
  });

  test('emoji and all kinds of writing stay as they are', () {
    for (final name in [
      'Push 💪🏽',
      '👩‍👩‍👧 Family',
      '👩🏽‍❤️‍👨🏿',
      '🏳️‍🌈',
      '❤️‍🔥',
      '1️⃣ Day',
      '🇵🇱', //
      '\u{1F3F4}\u{E0067}\u{E0062}\u{E0065}\u{E006E}\u{E0067}\u{E007F} Push',
      '\u{1F3F4}\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}',
      '\u{1F3F4}\u{E0067}\u{E0062}\u{E0077}\u{E006C}\u{E0073}\u{E007F}',
      'می$zwnjخواهم', '۱۴۰۳ ه$zwj', 'क्$zwjष', 'ശ്രീ', 'හන්$zwjද', 'དབྱངས',
      'กล้ามเนื้อ', 'Ćwiczenie ą́', 'e\u0301\u0302', '가슴 운동', '胸の日', 'ស្មា',
      // Old Korean writes a missing first or middle letter with a filler.
      '\u115F\u1161\u11A8', '\u1100\u1160\u11A8', '⠏⠥⠎⠓', 'צוּרָה', 'صَدْر',
    ]) {
      expect(shareableName(name), name);
    }
  });

  test('a clean name stays as it is, whatever it was made of', () {
    const signs = [
      'a',
      '💪',
      ' ',
      '\n',
      '\u0301',
      '\u034F',
      '\u3164',
      '\u2800',
      zwj,
      zwnj, //
      '\u115F', '\u1160', '\u1161', '\u1100', '\u200B', '\uFE0F', '\u{E0061}',
    ];
    final random = Random(118);
    for (var i = 0; i < 20000; i++) {
      final name = [
        for (var i = random.nextInt(12); i >= 0; i--)
          signs[random.nextInt(signs.length)] *
              (random.nextInt(20) == 0 ? 120 : 1),
      ].join();
      final clean = shareableName(name);
      expect(shareableName(clean), clean, reason: '${name.runes.toList()}');
      expect(clean.runes.length, lessThanOrEqualTo(200));
    }
  });
}
