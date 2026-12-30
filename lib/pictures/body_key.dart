// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'body_picture.dart';
import 'muscle.dart';
import 'picture_colours.dart';
import 'picture_texts.dart';

/// Says what the colours of a [BodyPicture] mean: [MuscleMark.usedKey],
/// [MuscleMark.trainedKey] or any other choice.
class BodyKey extends StatelessWidget {
  const BodyKey({super.key, required this.marks, this.colours, this.style});

  final List<MuscleMark> marks;

  /// Follows the theme's light or dark if left out.
  final PictureColours? colours;

  /// A smaller text, so that four words fit on one line.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colours = this.colours ?? PictureColours.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final mark in marks)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              CustomPaint(
                size: const Size.square(20),
                painter: _SquarePainter(mark, colours),
              ),
              Flexible(
                child: Text(
                  texts.muscleMark(mark),
                  style: style ?? Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _SquarePainter extends CustomPainter {
  const _SquarePainter(this.mark, this.colours);

  final MuscleMark mark;
  final PictureColours colours;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final square = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(2, 2, 20, 20),
          const Radius.circular(5),
        ),
      );
    canvas.drawPath(square, Paint()..color = colours.mark(mark));
    switch (mark) {
      case MuscleMark.notTrained:
        paintDashes(canvas, square, colours.dashes, width: 3, dash: 7, gap: 5);
      case MuscleMark.maybeTooMuch:
        const edge = PictureColours.stripes;
        paintDashes(canvas, square, edge, width: 3, dash: 4, gap: 3);
      case MuscleMark.light:
        canvas.drawPath(
          square,
          Paint()
            ..color = PictureColours.lightEdge
            ..style = PaintingStyle.stroke,
        );
      case _:
        break;
    }
  }

  @override
  bool shouldRepaint(_SquarePainter old) =>
      mark != old.mark || colours != old.colours;
}
