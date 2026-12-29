// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:jolokilo/widgets/line_path.dart';

void main() {
  test('every icon is drawn inside its square', () {
    for (final icon in AppIcons.values) {
      final bounds = icon.path.getBounds();
      expect(bounds.longestSide, greaterThan(10), reason: '$icon');
      expect(bounds.left, greaterThanOrEqualTo(0), reason: '$icon');
      expect(bounds.top, greaterThanOrEqualTo(0), reason: '$icon');
      expect(bounds.right, lessThanOrEqualTo(24), reason: '$icon');
      expect(bounds.bottom, lessThanOrEqualTo(24), reason: '$icon');
    }
  });

  test('reads numbers without spaces between them', () {
    final path = parseLinePath('M8 11V8a4 4 0 018 0v3');
    expect(path.getBounds().right, closeTo(16, 0.01));
    expect(path.getBounds().top, closeTo(4, 0.01));
  });

  test('a mistake in a drawing is not drawn as something else', () {
    expect(() => parseLinePath('M1 1Q2 2 3 3'), throwsFormatException);
    expect(() => parseLinePath('1 1'), throwsFormatException);
  });
}
