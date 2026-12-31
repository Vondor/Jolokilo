// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';
import 'dart:ui' show clampDouble;

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../domain/model/day.dart';
import '../l10n/formats.dart';
import 'time_scale.dart';

/// Something that was measured, on a day as `2026-12-29`.
typedef TimeDot = ({String day, double value});

/// A straight line that was computed from the dots, not measured.
typedef TimeTrend = ({TimeDot start, TimeDot end, bool isWarning});

/// Dots on a true time line, for one exercise or for the body weight.
///
/// Every measurement is a dot. Thin straight lines lead from one to the next,
/// dashed where nothing was measured for more than [gapDays]. A [trend] is much
/// thicker and has another colour; the page has to call it a trend. So is
/// [evened], a line that bends.
///
/// With [areAverages] every dot was computed, too, from several measurements.
/// It is a ring then, never a dot, and the page has to say what it stands for.
///
/// With [isJoined] and no such line, those from dot to dot are green and
/// thicker, as in picture 4.7.
class TimeChart extends StatelessWidget {
  const TimeChart({
    required this.dots,
    required this.today,
    required this.inWords,
    required this.writeValue,
    required this.unit,
    required this.leastRange,
    this.trend,
    this.before,
    this.mark,
    this.evened = const [],
    this.isJoined = false,
    this.areAverages = false,
    this.gaps,
    this.fromZero = false,
    this.height = 250,
    super.key,
  }) : assert(dots.length > 0, 'nothing to draw');

  /// The oldest first.
  final List<TimeDot> dots;

  /// The right edge, so that the time since the last dot can be seen, too.
  final String today;

  /// What a screen reader says instead of the picture.
  final String inWords;

  /// A number beside the lines.
  final String Function(double value) writeValue;

  /// The smallest step between two lines, such as 1000 for a kilo in grams.
  final double unit;

  /// From the lower to the upper edge at least so much, so that a tiny change
  /// looks tiny.
  final double leastRange;
  final TimeTrend? trend;

  /// A second line of the same kind, for the time before the [mark]. Quieter.
  final TimeTrend? before;

  /// A day with a dashed line from top to bottom and a word below it.
  final ({String day, String label})? mark;

  /// Averages that were computed from the dots, the oldest first.
  final List<TimeDot> evened;
  final bool isJoined;
  final bool areAverages;

  /// The numbers of the dots after which the line is dashed. Null: wherever
  /// [isGap] is true.
  final Set<int>? gaps;

  /// Whether the lower edge is 0, so that a small number doesn't look like
  /// none.
  final bool fromZero;

  /// Without the days below it.
  final double height;

  /// Longer without a dot is a gap. Our own choice.
  static const gapDays = 14;

  static bool isGap(TimeDot before, TimeDot after) =>
      daysSince(before.day, today: after.day) > gapDays;

  static bool hasGap(List<TimeDot> dots) =>
      [for (var i = 1; i < dots.length; i++) isGap(dots[i - 1], dots[i])]
          .contains(true);

  @override
  Widget build(BuildContext context) {
    final painter = _ChartPainter(
      this,
      colors: context.colors,
      style: context.text.axis,
      textScaler: MediaQuery.textScalerOf(context),
      formats: Formats.of(context),
    );
    return Semantics(
      label: inWords,
      image: true,
      child: LayoutBuilder(
        builder: (context, constraints) => CustomPaint(
          size: Size(
            constraints.maxWidth,
            height + painter.heightOfDays(constraints.maxWidth),
          ),
          painter: painter,
        ),
      ),
    );
  }
}

/// From dot to dot.
const _strongLine = 3.0;
const _thinLine = 1.5;

class _ChartPainter extends CustomPainter {
  _ChartPainter(
    this.chart, {
    required this.colors,
    required this.style,
    required this.textScaler,
    required this.formats,
  }) : days = DayScale(
         chart.dots.map((it) => it.day).reduce(_earlier),
         // A workout that was dated by a clock ahead still has its place.
         chart.dots.map((it) => it.day).fold(chart.today, _later),
       ),
       values = ValueScale(
         [
           for (final it in chart.dots) it.value,
           ?chart.trend?.start.value,
           ?chart.trend?.end.value,
           ?chart.before?.start.value,
           ?chart.before?.end.value,
           for (final it in chart.evened) it.value,
           if (chart.fromZero) 0,
         ],
         unit: chart.unit,
         leastRange: chart.leastRange,
       );

  final TimeChart chart;
  final AppColors colors;
  final TextStyle style;
  final TextScaler textScaler;
  final Formats formats;
  final DayScale days;
  final ValueScale values;

  static String _earlier(String a, String b) => a.compareTo(b) <= 0 ? a : b;
  static String _later(String a, String b) => a.compareTo(b) >= 0 ? a : b;

  /// With years of data the dots would cover each other.
  double get _radius => chart.dots.length > 60 ? 3.5 : 5;

  static const _right = 8.0;
  static const _top = 10.0;
  static const _bottom = 14.0;

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  late final _numbers = [
    for (final it in values.lines) _text(chart.writeValue(it)),
  ];

  late final _left = _numbers.map((it) => it.width).reduce(max) + 7 + 5;

  String _day(DateTime day) => day.year == DateTime.parse(chart.today).year
      ? formats.day(day)
      : formats.dayAndYear(day);

  double _x(String day, double width) =>
      _left + days.of(day) * (width - _left - _right);

  /// The labels of the days with their left edges and lines. Those between the
  /// first and the last one only where there is room. With a mark only its word
  /// stands there, one line lower if there is no room.
  List<(TextPainter, double, int)> _dayLabels(double width) {
    if (days.days <= 0) {
      final only = _text(_day(DateTime.parse(days.first)));
      return [(only, _x(days.first, width) - only.width / 2, 0)];
    }
    const gap = 14.0;
    final first = _text(_day(DateTime.parse(days.first)));
    final last = _text(_day(DateTime.parse(days.last)));
    final lastLeft = width - last.width;
    final fits = _left + first.width + gap <= lastLeft;
    if (chart.mark case (:final day, :final label)) {
      final text = _text(label);
      final left = clampDouble(
        _x(day, width) - text.width / 2,
        0,
        max(0, width - text.width),
      );
      final isBetween =
          fits &&
          left >= _left + first.width + gap &&
          left + text.width + gap <= lastLeft;
      return [
        (first, _left, 0),
        (last, lastLeft, fits ? 0 : 1),
        (text, left, isBetween ? 0 : (fits ? 1 : 2)),
      ];
    }
    if (!fits) return [(first, _left, 0), (last, lastLeft, 1)];
    final labels = [(first, _left, 0)];
    var taken = _left + first.width + gap;
    for (final day in days.between()) {
      final text = _text(days.days > 800 ? '${day.year}' : _day(day));
      final left = _x(dayWritten(day), width) - text.width / 2;
      if (left < taken || left + text.width + gap > lastLeft) continue;
      labels.add((text, left, 0));
      taken = left + text.width + gap;
    }
    return [...labels, (last, lastLeft, 0)];
  }

  double heightOfDays(double width) {
    final labels = _dayLabels(width);
    return labels.first.$1.height * (labels.last.$3 + 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    double x(String day) => _x(day, size.width);
    double y(double value) =>
        _top + (1 - values.of(value)) * (chart.height - _top - _bottom);
    Offset at(TimeDot dot) => Offset(x(dot.day), y(dot.value));

    final grid = Paint()..color = colors.line;
    for (final (i, value) in values.lines.indexed) {
      final number = _numbers[i];
      canvas.drawLine(
        Offset(_left - 5, y(value)),
        Offset(size.width, y(value)),
        grid,
      );
      number.paint(
        canvas,
        Offset(_left - 12 - number.width, y(value) - number.height / 2),
      );
    }
    for (final (text, left, line) in _dayLabels(size.width)) {
      text.paint(canvas, Offset(left, chart.height + line * text.height));
    }

    final isStrong = chart.isJoined && chart.evened.isEmpty;
    _join(
      canvas,
      chart.dots,
      at,
      Paint()
        ..color = isStrong ? colors.accent : colors.muted
        ..strokeWidth = isStrong ? _strongLine : _thinLine,
      gaps: chart.gaps,
    );
    _join(
      canvas,
      chart.evened,
      at,
      Paint()
        ..color = colors.accent
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
      acrossGaps: false,
    );
    if (chart.mark case (:final day, label: _)) {
      _dashed(
        canvas,
        Offset(x(day), 0),
        Offset(x(day), chart.height - _bottom),
        Paint()
          ..color = colors.ink
          ..strokeWidth = 1.5,
      );
    }
    void line(TimeTrend it, Color colour) => canvas.drawLine(
      at(it.start),
      at(it.end),
      Paint()
        ..color = colour
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    if (chart.before case final before?) line(before, colors.muted);
    if (chart.trend case final trend?) {
      line(trend, trend.isWarning ? colors.warning : colors.accent);
    }
    final edge = Paint()..color = colors.background;
    final dot = Paint()..color = colors.ink;
    for (final it in chart.dots) {
      canvas
        ..drawCircle(at(it), _radius + 1, edge)
        ..drawCircle(at(it), _radius, dot);
      if (chart.areAverages) canvas.drawCircle(at(it), _radius - 1.5, edge);
    }
  }

  /// Where nothing was measured there is a dashed line, or none.
  static void _join(
    Canvas canvas,
    List<TimeDot> dots,
    Offset Function(TimeDot dot) at,
    Paint paint, {
    bool acrossGaps = true,
    Set<int>? gaps,
  }) {
    for (var i = 1; i < dots.length; i++) {
      final before = dots[i - 1], after = dots[i];
      if (!(gaps?.contains(i - 1) ?? TimeChart.isGap(before, after))) {
        canvas.drawLine(at(before), at(after), paint);
      } else if (acrossGaps) {
        _dashed(canvas, at(before), at(after), paint);
      }
    }
  }

  static void _dashed(Canvas canvas, Offset from, Offset to, Paint paint) {
    const dash = 3.0, step = 8.0;
    final way = to - from;
    final length = way.distance;
    for (var done = 0.0; done < length; done += step) {
      canvas.drawLine(
        from + way * (done / length),
        from + way * (min(done + dash, length) / length),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}

/// A piece of the dashed line of a chart with `isJoined`, beside the words
/// that explain it.
class DashedSample extends StatelessWidget {
  const DashedSample({this.isStrong = true, super.key});

  /// False while a trend line has the green.
  final bool isStrong;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(43, 8),
    painter: _SamplePainter(
      isStrong ? context.colors.accent : context.colors.muted,
      isStrong ? _strongLine : _thinLine,
    ),
  );
}

class _SamplePainter extends CustomPainter {
  const _SamplePainter(this.colour, this.width);

  final Color colour;
  final double width;

  @override
  void paint(Canvas canvas, Size size) => _ChartPainter._dashed(
    canvas,
    Offset(0, size.height / 2),
    Offset(size.width, size.height / 2),
    Paint()
      ..color = colour
      ..strokeWidth = width,
  );

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.colour != colour || old.width != width;
}
