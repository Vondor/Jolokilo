// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ui';

final _parts = RegExp(r'[MmLlHhVvCcSsAaZz]|-?(?:\d+\.\d+|\d+|\.\d+)');

/// Reads the small part of SVG path text that the icons use: move, line,
/// curve, arc and close. Anything else is a mistake in the drawing and throws.
Path parseLinePath(String text) {
  if (text.replaceAll(_parts, '').trim().replaceAll(RegExp('[ ,]'), '') != '') {
    throw FormatException('Not a path the icons can use', text);
  }
  final parts = [for (final match in _parts.allMatches(text)) match[0]!];
  final path = Path();
  var at = 0;
  var command = '';
  var here = Offset.zero;
  var start = Offset.zero;
  // The last point that pulled a curve; a smooth curve mirrors it.
  Offset? pull;

  double number() => double.parse(parts[at++]);

  while (at < parts.length) {
    if (RegExp('[A-Za-z]').hasMatch(parts[at])) {
      command = parts[at++];
    } else if (command == 'M') {
      // More numbers after a move are lines.
      command = 'L';
    } else if (command == 'm') {
      command = 'l';
    }
    final from = command == command.toLowerCase() ? here : Offset.zero;
    final lastPull = pull;
    pull = null;
    switch (command.toUpperCase()) {
      case 'M':
        here = start = from + Offset(number(), number());
        path.moveTo(here.dx, here.dy);
      case 'L':
        here = from + Offset(number(), number());
        path.lineTo(here.dx, here.dy);
      case 'H':
        here = Offset(from.dx + number(), here.dy);
        path.lineTo(here.dx, here.dy);
      case 'V':
        here = Offset(here.dx, from.dy + number());
        path.lineTo(here.dx, here.dy);
      case 'C' || 'S':
        final first = command.toUpperCase() == 'C'
            ? from + Offset(number(), number())
            : here * 2 - (lastPull ?? here);
        final second = from + Offset(number(), number());
        here = from + Offset(number(), number());
        path.cubicTo(
          first.dx,
          first.dy,
          second.dx,
          second.dy,
          here.dx,
          here.dy, //
        );
        pull = second;
      case 'A':
        // The two flags may stand without a space: "a4 4 0 010-8".
        final radius = Radius.elliptical(number(), number());
        final rotation = number();
        var rest = '';
        bool flag() {
          if (rest.isEmpty) rest = parts[at++];
          final value = rest[0];
          rest = rest.substring(1);
          return value == '1';
        }
        final large = flag();
        final clockwise = flag();
        final x = rest.isEmpty ? number() : double.parse(rest);
        here = from + Offset(x, number());
        path.arcToPoint(
          here,
          radius: radius,
          rotation: rotation,
          largeArc: large,
          clockwise: clockwise,
        );
      case 'Z':
        here = start;
        path.close();
      default:
        throw FormatException('A path starts with a letter', text);
    }
  }
  return path;
}
