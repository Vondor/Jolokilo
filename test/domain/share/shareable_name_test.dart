// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/domain/share/shared_plans.dart';

void main() {
  test('names people type stay as they are', () {
    for (final name in [
      'Push',
      'Oberkörper – früh, 2× die Woche (neu)',
      'Zażółć gęślą jaźń',
      '💪 Pull',
      // Joined emoji, a flag, a digit in a box, a skin colour.
      '👩‍👩‍👧 🇩🇪 1️⃣ 👍🏽',
      'صدر وكتف',
      'גב',
      'नमस्ते',
      '–',
      '"} , {"x":[',
      "'; DROP TABLE plan; --",
    ]) {
      expect(shareableName(name), name);
    }
  });

  test('what is hidden, breaks the line or piles up goes', () {
    expect(shareableName('  Push \n\t day\u0000 '), 'Push day');
    expect(shareableName('Push\u00a0day\u2028\u0085x'), 'Push day x');
    // Text that runs backwards, and letters nobody sees.
    expect(
      shareableName('a\u202egnp.exe\u2066b\u200b\ufeff\u00ad'),
      'agnp.exeb',
    );
    expect(shareableName('x\u{e0041}\u{e0042}\ue000'), 'x');
    expect(shareableName('x\ud800y'), 'xy');
    expect(shareableName('e${'\u0301' * 50}'), 'e${'\u0301' * 4}');
    expect(shareableName('💪' * 300).runes, hasLength(200));
  });

  test('a name nobody can see is none', () {
    for (final name in [
      '',
      '   ',
      '\u200b',
      '\u3164',
      '\u2800 ',
      '\u0301',
      '\u200d',
    ]) {
      expect(shareableName(name), isEmpty, reason: '${name.runes}');
    }
  });

  test('twice is the same as once', () {
    for (final name in [
      '${'a' * 199} b',
      ' e${'\u0301' * 9}\u00ad\u0301 ',
      '\u00ad \u00ad x',
    ]) {
      final once = shareableName(name);
      expect(shareableName(once), once);
    }
  });
}
