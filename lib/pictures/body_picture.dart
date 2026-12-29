// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'body_shapes.dart';
import 'drawings.g.dart';
import 'muscle.dart';
import 'picture_colours.dart';
import 'picture_texts.dart';

/// A body from the front and the back with the [marks] of its muscles.
///
/// As wide as its parent allows. A muscle without a mark stays grey.
class BodyPicture extends StatelessWidget {
  const BodyPicture({
    super.key,
    required this.marks,
    this.colours,
    this.onMuscleTap,
  });

  final Map<Muscle, MuscleMark> marks;

  /// Follows the theme's light or dark if left out.
  final PictureColours? colours;

  /// Called with the muscle under the finger, or the nearest one if the
  /// finger just missed it: many muscles are smaller than a fingertip.
  final ValueChanged<Muscle>? onMuscleTap;

  /// Half of the 48 pixels a finger needs.
  static const _fingerReach = 24.0;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final onTap = onMuscleTap;
    final Widget picture = AspectRatio(
      aspectRatio: bodyView.width / bodyView.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = constraints.maxWidth / bodyView.width;
          final paint = CustomPaint(
            size: Size.infinite,
            painter: _BodyPainter(
              marks: Map.of(marks),
              colours: colours ?? PictureColours.of(context),
              texts: texts,
              onMuscleTap: onTap,
            ),
          );
          if (onTap == null) return paint;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (details) {
              final muscle = BodyShapes.muscleAt(
                details.localPosition / scale + bodyView.topLeft,
                reach: _fingerReach / scale,
              );
              if (muscle != null) onTap(muscle);
            },
            child: paint,
          );
        },
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      image: true,
      label: texts.bodyPicture(marks),
      child: picture,
    );
  }
}

class _BodyPainter extends CustomPainter {
  const _BodyPainter({
    required this.marks,
    required this.colours,
    required this.texts,
    required this.onMuscleTap,
  });

  final Map<Muscle, MuscleMark> marks;
  final PictureColours colours;
  final AppLocalizations texts;
  final ValueChanged<Muscle>? onMuscleTap;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / bodyView.width)
      ..translate(-bodyView.left, -bodyView.top);
    for (final part in BodyShapes.silhouette) {
      canvas.drawPath(part, Paint()..color = colours.body);
    }
    final shapes = [...BodyShapes.front, ...BodyShapes.back];
    bool dashed(MuscleShape shape) =>
        marks[shape.muscle] == MuscleMark.notTrained;
    // The dashed ones last, so that no neighbour covers their line.
    for (final shape in [
      ...shapes.where((shape) => !dashed(shape)),
      ...shapes.where(dashed),
    ]) {
      _paintMuscle(canvas, shape.path, marks[shape.muscle]);
    }
  }

  void _paintMuscle(Canvas canvas, Path path, MuscleMark? mark) {
    canvas.drawPath(path, Paint()..color = colours.mark(mark));
    if (mark == MuscleMark.maybeTooMuch) _paintStripes(canvas, path);
    if (mark == MuscleMark.notTrained) {
      paintDashes(canvas, path, colours.dashes, width: 3, dash: 7, gap: 5);
    } else {
      canvas.drawPath(path, _line(colours.background, 1.8));
    }
  }

  void _paintStripes(Canvas canvas, Path path) {
    const distance = 11.0;
    final far = bodyView.width + bodyView.height;
    canvas
      ..save()
      ..clipPath(path)
      ..rotate(math.pi / 4);
    final paint = Paint()..color = PictureColours.stripes;
    for (var x = -distance * 100; x < far; x += distance) {
      canvas.drawRect(Rect.fromLTWH(x, -far, 3, 2 * far), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      !mapEquals(marks, old.marks) || colours != old.colours;

  /// A screen reader cannot aim at a shape, so each muscle that can be tapped
  /// is a button of its own, once for the front and once for the back.
  @override
  SemanticsBuilderCallback? get semanticsBuilder {
    final onTap = onMuscleTap;
    if (onTap == null) return null;
    return (size) {
      final scale = size.width / bodyView.width;
      return [
        for (final (view, middle) in [
          (BodyShapes.front, bodyFrontX),
          (BodyShapes.back, bodyBackX),
        ])
          for (final muscle in Muscle.values)
            if (_bounds(view, muscle, middle) case final bounds?)
              CustomPainterSemantics(
                rect: Rect.fromPoints(
                  (bounds.topLeft - bodyView.topLeft) * scale,
                  (bounds.bottomRight - bodyView.topLeft) * scale,
                ),
                properties: SemanticsProperties(
                  button: true,
                  textDirection: TextDirection.ltr,
                  label: [
                    texts.muscle(muscle),
                    if (marks[muscle] case final mark?) texts.muscleMark(mark),
                  ].join(', '),
                  onTap: () => onTap(muscle),
                ),
              ),
      ];
    };
  }

  /// Both halves of a muscle at the middle of the body; of one further out
  /// only one half, because the space between them belongs to other muscles.
  static Rect? _bounds(List<MuscleShape> view, Muscle muscle, double middle) {
    Rect? half;
    for (final shape in view) {
      final bounds = shape.path.getBounds();
      if (shape.muscle != muscle || bounds.center.dx < middle) continue;
      half = half?.expandToInclude(bounds) ?? bounds;
    }
    if (half == null || half.left - middle > 20) return half;
    return Rect.fromLTRB(
      2 * middle - half.right,
      half.top,
      half.right,
      half.bottom,
    );
  }

  @override
  bool shouldRebuildSemantics(_BodyPainter old) =>
      !mapEquals(marks, old.marks) ||
      texts != old.texts ||
      onMuscleTap != old.onMuscleTap;
}

Paint _line(Color colour, double width) => Paint()
  ..color = colour
  ..style = PaintingStyle.stroke
  ..strokeWidth = width;

/// The outline of [path] in dashes.
void paintDashes(
  Canvas canvas,
  Path path,
  Color colour, {
  required double width,
  required double dash,
  required double gap,
}) {
  final paint = _line(colour, width);
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += dash + gap) {
      canvas.drawPath(metric.extractPath(at, at + dash), paint);
    }
  }
}
