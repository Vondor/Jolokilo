// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'body_key.dart';
import 'body_picture.dart';
import 'body_shapes.dart';
import 'movements.g.dart';
import 'muscle.dart';
import 'picture_colours.dart';
import 'shapes.dart';
import 'shared_movements.dart';

/// The movement of an exercise in two steps, the position of one that is held,
/// or, as long as nobody has drawn it, the muscles it uses.
class ExercisePicture extends StatelessWidget {
  const ExercisePicture({
    super.key,
    required this.exercise,
    required this.name,
    required this.muscles,
    this.colours,
  });

  /// The permanent key of the exercise, as in tools/pictures/movements/.
  /// Null for the user's own exercise.
  final String? exercise;

  /// The name of the exercise in the user's language, for the screen reader.
  final String name;

  final Map<Muscle, MuscleMark> muscles;

  /// Follows the theme's light or dark if left out.
  final PictureColours? colours;

  /// The drawing of [exercise], its own or a shared one.
  static List<List<PictureShape>>? _movement(String? exercise) =>
      movements[sharedMovements[exercise] ?? exercise];

  /// Whether the movement of [exercise] is drawn.
  static bool hasMovement(String? exercise) => _movement(exercise) != null;

  @override
  Widget build(BuildContext context) {
    final colours = this.colours ?? PictureColours.of(context);
    if (_movement(exercise) case final steps?) {
      return _MovementCard(steps: steps, name: name, colours: colours);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 250),
          child: BodyPicture(marks: muscles, colours: colours),
        ),
        BodyKey(marks: MuscleMark.usedKey, colours: colours),
      ],
    );
  }
}

class _MovementCard extends StatelessWidget {
  const _MovementCard({
    required this.steps,
    required this.name,
    required this.colours,
  });

  final List<List<PictureShape>> steps;
  final String name;
  final PictureColours colours;

  /// One picture in the middle, as large as a step, without a number: nobody
  /// should look for a second position.
  bool get _held => steps.length == 1;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: _held
        ? AppLocalizations.of(context).pictureHeld(name)
        : AppLocalizations.of(context).pictureMovement(name),
    child: Container(
      decoration: BoxDecoration(
        color: PictureColours.card,
        border: Border.all(color: colours.cardBorder),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4.5),
      child: Row(
        spacing: _held ? 4.5 : 9,
        children: [
          if (_held) const Spacer(),
          for (final (index, shapes) in steps.indexed)
            Expanded(
              flex: 2,
              child: AspectRatio(
                aspectRatio: movementSheet.aspectRatio,
                child: CustomPaint(
                  painter: _StepPainter(
                    _held ? null : index + 1,
                    shapes,
                    DefaultTextStyle.of(context).style.fontFamily,
                  ),
                ),
              ),
            ),
          if (_held) const Spacer(),
        ],
      ),
    ),
  );
}

class _StepPainter extends CustomPainter {
  const _StepPainter(this.number, this.shapes, this.fontFamily);

  final int? number;
  final List<PictureShape> shapes;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / movementSheet.width);
    for (final shape in shapes) {
      _paintShape(canvas, shape);
    }
    if (number case final number?) _paintNumber(canvas, number);
  }

  void _paintShape(Canvas canvas, PictureShape shape) {
    final paint = Paint()..color = PictureColours.ink(shape.ink);
    switch (shape) {
      case StrokeShape(:final points, :final width):
        canvas.drawPath(
          _corners(points),
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      case PolygonShape(:final points):
        canvas.drawPath(_corners(points)..close(), paint);
      case CurveShape(:final numbers):
        canvas.drawPath(curvePath(numbers), paint);
      case DotShape(:final x, :final y, :final radius):
        canvas.drawCircle(Offset(x, y), radius, paint);
      case BarShape(
        :final x,
        :final y,
        :final width,
        :final height,
        :final radius,
      ):
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, width, height),
            Radius.circular(radius),
          ),
          paint,
        );
    }
  }

  static Path _corners(List<double> points) {
    final path = Path()..moveTo(points[0], points[1]);
    for (var i = 2; i < points.length; i += 2) {
      path.lineTo(points[i], points[i + 1]);
    }
    return path;
  }

  /// Part of the drawing, so it does not grow with the phone's text size.
  void _paintNumber(Canvas canvas, int number) {
    const middle = Offset(42, 40);
    canvas.drawCircle(
      middle,
      20,
      Paint()..color = PictureColours.ink(PictureInk.figure),
    );
    final text = TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          color: PictureColours.card,
          fontFamily: fontFamily,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text
      ..paint(canvas, middle - text.size.center(Offset.zero))
      ..dispose();
  }

  @override
  bool shouldRepaint(_StepPainter old) =>
      number != old.number ||
      shapes != old.shapes ||
      fontFamily != old.fontFamily;
}
