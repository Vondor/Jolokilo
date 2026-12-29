// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'line_path.dart';

/// The icons, drawn by this project as lines on a square of 24 × 24. The text
/// is a path as in an SVG file.
enum AppIcons {
  back('M15 5l-7 7 7 7'),
  next('M9 5l7 7-7 7'),
  close('M6 6l12 12M18 6L6 18'),
  more('M5 12h.01M12 12h.01M19 12h.01', weight: 3.4),
  plus('M12 5v14M5 12h14'),
  minus('M5 12h14'),
  check('M5 13l5 5 9-11'),
  calendar('M4 6h16v14H4zM4 10.5h16M8 3.5V7M16 3.5V7'),
  folder('M3 6.5h6l2 2.5h10v10.5H3z'),
  archive('M4 9v10.5h16V9M3 4.5h18V9H3zM10 13h4'),
  bin('M4 7h16M9 7V4h6v3M6.5 7l1 13h9l1-13'),
  train('M3 9.5v5M6.5 7v10M17.5 7v10M21 9.5v5M6.5 12h11'),
  body(
    'M9.7 4.8a2.3 2.3 0 1 1 4.6 0a2.3 2.3 0 1 1 -4.6 0zM5 9.5h14M9.5 9.5V21M14.5 9.5V21M9.5 15h5',
  ),
  chart('M4 4v16h16M8 15l4-4 3 2 5-6'),
  menu('M4 7h16M4 12h16M4 17h16'),
  chat('M4 5h16v11H11l-5 4v-4H4z'),
  cloud('M7 18.5a4 4 0 010-8 5.5 5.5 0 0110.5-1A4.5 4.5 0 0117.5 18.5z'),
  gear(
    'M8.8 12a3.2 3.2 0 1 1 6.4 0a3.2 3.2 0 1 1 -6.4 0zM12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M5.6 18.4l2.1-2.1M16.3 7.7l2.1-2.1',
  ),
  scale('M4 4h16v16H4zM8 9.5a5.5 5.5 0 018 0l-2.5 2.5h-3z'),
  watch('M7 7h10v10H7zM9 7l.5-4h5L15 7M9 17l.5 4h5l.5-4'),
  wifi('M3 9.5a13 13 0 0118 0M6.5 13a8 8 0 0111 0M10 16.5a3 3 0 014 0'),
  food(
    'M12 7c-3-2-8-.5-8 5 0 4 3 8 5.5 8 1 0 1.5-.5 2.5-.5s1.5.5 2.5.5c2.5 0 5.5-4 5.5-8 0-5.5-5-7-8-5zM12 7c0-2 1-3.5 3-4',
  ),
  search('M4.5 11a6.5 6.5 0 1 1 13 0a6.5 6.5 0 1 1 -13 0zM16 16l5 5'),
  warning('M12 4l9 16H3zM12 10v5M12 17.5h.01'),
  bell('M6 17V11a6 6 0 0112 0v6l1.5 1.5h-15zM10 21h4'),
  share('M12 15V3.5M8 7l4-3.5L16 7M5 12v8h14v-8'),
  run(
    'M13 4.5a2 2 0 1 1 4 0a2 2 0 1 1 -4 0zM6 9l4-2 4 2-3 5 4 3v5M11 14l-2 4H4M14 9l2 3h3',
  ),
  lock('M5 11h14v9.5H5zM8 11V8a4 4 0 018 0v3'),
  info('M3 12a9 9 0 1 1 18 0a9 9 0 1 1 -18 0zM12 11v5.5M12 7.5h.01');

  const AppIcons(this.drawing, {this.weight = 2.1});

  final String drawing;

  /// Thickness of the line on the square of 24 × 24.
  final double weight;

  static final _paths = <AppIcons, Path>{};

  Path get path => _paths[this] ??= parseLinePath(drawing);
}

/// One icon. It has no spoken name: the button or row around it has one.
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {this.size = 24, this.color, super.key});

  final AppIcons icon;
  final double size;

  /// The colour of text if left out.
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _IconPainter(icon, color ?? context.colors.ink),
  );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color);

  final AppIcons icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      icon.path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = icon.weight
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon != icon || old.color != color;
}
