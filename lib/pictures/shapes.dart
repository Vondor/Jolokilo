// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What a part of a movement picture shows. The colour comes from
/// [PictureColours], so the drawings name none.
enum PictureInk { figure, weight, support, arrow, card }

/// One shape of a movement picture, as tools/convert_pictures.py writes it.
sealed class PictureShape {
  const PictureShape(this.ink);

  final PictureInk ink;
}

/// A line through x, y, x, y, … with round ends and corners.
final class StrokeShape extends PictureShape {
  const StrokeShape(super.ink, this.points, this.width);

  final List<double> points;
  final double width;
}

/// A filled shape with straight sides: x, y, x, y, …
final class PolygonShape extends PictureShape {
  const PolygonShape(super.ink, this.points);

  final List<double> points;
}

/// A filled shape of curves: the start point, then two control points and the
/// end point of each piece.
final class CurveShape extends PictureShape {
  const CurveShape(super.ink, this.numbers);

  final List<double> numbers;
}

final class DotShape extends PictureShape {
  const DotShape(super.ink, this.x, this.y, this.radius);

  final double x, y, radius;
}

final class BarShape extends PictureShape {
  const BarShape(
    super.ink,
    this.x,
    this.y,
    this.width,
    this.height,
    this.radius,
  );

  final double x, y, width, height, radius;
}
