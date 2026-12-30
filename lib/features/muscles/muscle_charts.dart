// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/muscles/set_count.dart';
import '../../domain/muscles/set_limits.dart';
import '../../domain/muscles/trained_sets.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/body_key.dart';
import '../../pictures/muscle.dart';
import '../../pictures/picture_colours.dart';
import '../../pictures/picture_texts.dart';
import '../../widgets/fit_text.dart';
import '../workout/parts/workout_texts.dart';
import 'muscle_texts.dart';

/// Where [count] lies between the limits. The three parts always have the
/// widths of picture 3.4, so that they can be read with any limits, and the
/// mark stands in the part of its level, never on the line between two.
class LimitScale extends StatelessWidget {
  const LimitScale(this.count, this.limits, {super.key});

  final SetCount count;
  final SetLimits limits;

  static const _ends = [0.0, 126.5 / 350, 251.5 / 350, 1.0];

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colours = PictureColours.of(context);
    final style = context.text.sub;
    final large = hasLargeText(context);
    return Semantics(
      container: true,
      label: texts.musclesScaleSpoken(limits.enoughFrom, limits.enoughUpTo),
      excludeSemantics: true,
      child: Column(
        spacing: 4,
        children: [
          SizedBox(
            height: 40,
            width: double.infinity,
            child: CustomPaint(
              painter: _ScalePainter(
                at: _place,
                part: _part,
                colours: [for (final it in _marks) colours.mark(it)],
                mark: context.colors.ink,
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: CustomMultiChildLayout(
              delegate: _UnderScale(
                MediaQuery.textScalerOf(context).scale(style.fontSize!) *
                    style.height!,
              ),
              children: [
                if (!large) ...[
                  LayoutId(
                    id: 0,
                    child: Text(
                      texts.muscleMark(MuscleMark.little).toLowerCase(),
                      style: style,
                    ),
                  ),
                  LayoutId(
                    id: 3,
                    child: Text(
                      texts.muscleMark(MuscleMark.lot).toLowerCase(),
                      style: style,
                    ),
                  ),
                ],
                LayoutId(
                  id: 1,
                  child: Text('${limits.enoughFrom}', style: style),
                ),
                LayoutId(
                  id: 2,
                  child: Text('${limits.enoughUpTo}', style: style),
                ),
              ],
            ),
          ),
          // There is no room for the words beside the numbers.
          if (large) BodyKey(marks: _marks, style: style),
        ],
      ),
    );
  }

  static const _marks = [MuscleMark.little, MuscleMark.enough, MuscleMark.lot];

  int get _part => switch (limits.levelOf(count)) {
    MuscleLevel.nothing || MuscleLevel.little => 0,
    MuscleLevel.enough => 1,
    MuscleLevel.lot => 2,
  };

  /// How far into its part, from 0 to 1.
  double get _place {
    final SetLimits(:enoughFrom, :enoughUpTo) = limits;
    final sets = count.hundredths / 100;
    return switch (_part) {
      0 => sets / enoughFrom,
      1 when enoughFrom == enoughUpTo => 0.5,
      1 => (sets - enoughFrom) / (enoughUpTo - enoughFrom),
      // As in the picture: the part ends at 28 sets for a limit of 20.
      _ => min(1, (sets - enoughUpTo) / (enoughUpTo * 0.4)),
    };
  }
}

/// The numbers below the two lines, the words at both ends.
class _UnderScale extends MultiChildLayoutDelegate {
  _UnderScale(this.height);

  final double height;

  @override
  Size getSize(BoxConstraints constraints) =>
      Size(constraints.maxWidth, height.ceilToDouble());

  @override
  void performLayout(Size size) {
    for (var id = 0; id < LimitScale._ends.length; id++) {
      if (!hasChild(id)) continue;
      final child = layoutChild(id, BoxConstraints.loose(size));
      final middle = LimitScale._ends[id] * size.width - child.width / 2;
      positionChild(id, Offset(middle.clamp(0, size.width - child.width), 0));
    }
  }

  @override
  bool shouldRelayout(_UnderScale old) => old.height != height;
}

class _ScalePainter extends CustomPainter {
  const _ScalePainter({
    required this.at,
    required this.part,
    required this.colours,
    required this.mark,
  });

  final double at;
  final int part;
  final List<Color> colours;
  final Color mark;

  static const _gap = 1.5;
  static const _width = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    final parts = [
      for (var i = 0; i < 3; i++)
        Rect.fromLTRB(
          LimitScale._ends[i] * size.width + (i == 0 ? 0 : _gap),
          9,
          LimitScale._ends[i + 1] * size.width - (i == 2 ? 0 : _gap),
          31,
        ),
    ];
    for (final (index, rect) in parts.indexed) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()..color = colours[index],
      );
    }
    final own = parts[part].deflate(_width / 2);
    final x = own.left + own.width * at;
    canvas.drawLine(
      Offset(x, _width / 2),
      Offset(x, size.height - _width / 2),
      Paint()
        ..color = mark
        ..strokeWidth = _width
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ScalePainter old) =>
      at != old.at ||
      part != old.part ||
      mark != old.mark ||
      colours[1] != old.colours[1];
}

/// Picture 3.4: one bar for each of the last weeks, the oldest first, in the
/// colour of its level.
class WeekBars extends StatelessWidget {
  const WeekBars(this.weeks, this.limits, {super.key});

  final List<MuscleWeek> weeks;
  final SetLimits limits;

  /// The highest bar of the picture.
  static const _highest = 56.0;

  @override
  Widget build(BuildContext context) {
    final formats = Formats.of(context);
    final colours = PictureColours.of(context);
    final numbers = [for (final it in weeks) formats.sets(it.sets)];
    final most = weeks.fold(1, (most, it) => max(most, it.sets.hundredths));
    return Semantics(
      container: true,
      label: AppLocalizations.of(context)
          .musclesWeeksSpoken(numbers.join('; ')),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 8,
        children: [
          for (final (index, week) in weeks.indexed)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 3,
                children: [
                  FitText(
                    numbers[index],
                    sameSizeAs: numbers,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: context.text.small,
                  ),
                  Container(
                    // A week without a set is a thin line, not a gap.
                    height: week.sets.isNone
                        ? 2
                        : max(6, _highest * week.sets.hundredths / most),
                    decoration: BoxDecoration(
                      color: week.sets.isNone
                          ? context.colors.muted
                          : colours.mark(markOf(limits.levelOf(week.sets))),
                      borderRadius: BorderRadius.circular(
                        week.sets.isNone ? 0 : 6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
