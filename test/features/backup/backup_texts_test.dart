// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/features/backup/backup_texts.dart';

void main() {
  String whole(String path) => shownPath(path).replaceAll('\u200b', '');

  test('a folder is shown whole, and a line can break', () {
    const path = 'A very long name of a folder/with more inside/Jolokilo';
    expect(whole(path), path);
    expect(shownPath(path), contains('/\u200b'));
    final word = 'w' * 60;
    expect(whole('$word/Jolokilo'), '$word/Jolokilo');
    expect(
      shownPath(word).split('\u200b').map((it) => it.length),
      everyElement(10),
    );
    // Signs of several parts stay whole.
    final families = '👨‍👩‍👧' * 30;
    expect(whole(families), families);
    expect(shownPath(null), 'Jolokilo');
  });

  test('short only as a reminder', () {
    expect(
      shownPath('Things of years ago/and more/phone/Jolokilo', isShort: true),
      'Things of years ago/\u200b…/\u200bJolokilo',
    );
  });

  test('a name can not pretend to be another one', () {
    // The direction sign would show it as `Backups/gpj.exe`.
    for (final sign in ['\u202e', '\u2066', '\u200f', '\u200b', '\ufeff']) {
      for (final isShort in [true, false]) {
        final shown = shownPath('Back${sign}ups', isShort: isShort);
        expect(shown, 'Back\ufffdups');
      }
    }
  });
}
