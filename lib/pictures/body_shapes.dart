// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui';

import 'drawings.g.dart';
import 'muscle.dart';

/// A closed curve from the numbers tools/convert_pictures.py writes.
Path curvePath(List<double> numbers) {
  final path = Path()..moveTo(numbers[0], numbers[1]);
  for (var i = 2; i < numbers.length; i += 6) {
    path.cubicTo(
      numbers[i],
      numbers[i + 1],
      numbers[i + 2],
      numbers[i + 3],
      numbers[i + 4],
      numbers[i + 5],
    );
  }
  return path..close();
}

/// One muscle shape on one half of the front or the back.
class MuscleShape {
  MuscleShape(this.muscle, this.path);

  /// Null for the shins, which the app does not count.
  final Muscle? muscle;
  final Path path;

  /// Points along the edge, to find the nearest muscle to a tap.
  late final List<Offset> edge = [
    for (final metric in path.computeMetrics())
      for (var at = 0.0; at < metric.length; at += 4)
        metric.getTangentForOffset(at)!.position,
  ];
}

/// The body seen from the front (left) and from the back (right), in the
/// units of the drawing: [bodyView].
abstract final class BodyShapes {
  /// To be painted one by one: joined into one path, a half and its mirror
  /// image cancel each other out where they overlap.
  static final List<Path> silhouette = _silhouette();
  static final List<MuscleShape> front = _muscles(bodyFront, bodyFrontX);
  static final List<MuscleShape> back = _muscles(bodyBack, bodyBackX);

  /// The muscle at [point], or the nearest one not further away than [reach].
  static Muscle? muscleAt(Offset point, {double reach = 0}) {
    final shapes = [...front, ...back];
    for (final shape in shapes.reversed) {
      if (shape.path.contains(point)) return shape.muscle;
    }
    Muscle? nearest;
    var shortest = reach;
    for (final shape in shapes) {
      for (final edge in shape.edge) {
        final distance = (edge - point).distance;
        if (distance < shortest) {
          shortest = distance;
          nearest = shape.muscle;
        }
      }
    }
    return nearest;
  }

  static List<MuscleShape> _muscles(
    List<(Muscle?, List<double>)> drawing,
    double middle,
  ) => [
    for (final (muscle, numbers) in drawing)
      for (final side in const [1.0, -1.0])
        MuscleShape(muscle, _placed(curvePath(numbers), middle, side)),
  ];

  static List<Path> _silhouette() => [
    for (final middle in const [bodyFrontX, bodyBackX]) ...[
      for (final numbers in bodySilhouette)
        for (final side in const [1.0, -1.0])
          _placed(curvePath(numbers), middle, side),
      Path()..addRect(bodyNeck.translate(middle, 0)),
      Path()..addOval(bodyHead.translate(middle, 0)),
    ],
  ];

  /// [half] moved to the [middle] line, mirrored if [side] is -1.
  static Path _placed(Path half, double middle, double side) => half.transform(
    Float64List(16)
      ..[0] = side
      ..[5] = 1
      ..[10] = 1
      ..[12] = middle
      ..[15] = 1,
  );
}
