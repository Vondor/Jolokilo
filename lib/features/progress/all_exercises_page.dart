// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:ui' show clampDouble;

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/progress/progress_queries.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../domain/progress/trend.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import 'progress_texts.dart';

/// Picture 4.1: every exercise that was trained, the last one on top.
class AllExercisesPage extends StatelessWidget {
  const AllExercisesPage({required this.choice, super.key});

  /// "Exercises" and "My body", which the tab puts on top.
  final Widget choice;

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) async => services.database.progressOfAll(
      await services.exerciseList,
      now: services.now(),
    ),
    onError: (context) => _page(context, const [], [
      Text(
        AppLocalizations.of(context).progressCantLoad,
        style: context.text.lead,
      ),
    ]),
    builder: (context, all) {
      final texts = AppLocalizations.of(context);
      return _page(context, all ?? const [], [
        if (all != null && all.isEmpty)
          Text(texts.progressNone, style: context.text.lead),
      ], isRead: all != null);
    },
  );

  Widget _page(
    BuildContext context,
    List<ExerciseGlance> all,
    List<Widget> top, {
    bool isRead = false,
  }) {
    final texts = AppLocalizations.of(context);
    final now = context.services.now();
    const side = EdgeInsets.symmetric(horizontal: AppSizes.page);
    return AppPage.list(
      title: texts.tabsProgress,
      back: false,
      slivers: [
        SliverPadding(
          padding: side.copyWith(top: 6, bottom: 4),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.gap,
              children: [choice, ...top],
            ),
          ),
        ),
        SliverPadding(
          padding: side,
          sliver: SliverList.builder(
            itemCount: all.length,
            itemBuilder: (context, index) {
              final it = all[index];
              return AppRow(
                key: ValueKey(it.exercise.id),
                title: it.exercise.nameIn(texts.localeName),
                sub: texts.glance(context, it, now: now),
                value: _atTheEnd(context, it.trend),
                height: 66,
                last: index == all.length - 1,
                onTap: () => unawaited(
                  AppRoute.exerciseProgress.open<void>(
                    context,
                    argument: it.exercise.id,
                  ),
                ),
              );
            },
          ),
        ),
        // At the lower end if there is room.
        if (isRead)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: side.copyWith(top: AppSizes.gap, bottom: 16),
                child: AppBox(
                  children: [
                    Text(
                      texts.progressOnlyYou,
                      style: context.text.sectionTitle,
                    ),
                    Text(
                      texts.progressOnlyYouText,
                      style: context.text.bodyMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  static Widget? _atTheEnd(BuildContext context, Trend trend) =>
      switch (trend) {
        Trend(line: _?) => TrendPicture(trend),
        Trend(missing: Missing.workouts, :final from) when from.isNotEmpty =>
          Text(
            AppLocalizations.of(context).progressWorkouts(from.length),
            style: context.text.value,
          ),
        _ => null,
      };
}

/// Only the direction of a trend, as steep as the change is large. Never the
/// workouts: those are in the chart.
class TrendPicture extends StatelessWidget {
  const TrendPicture(this.trend, {super.key});

  final Trend trend;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return CustomPaint(
      size: const Size(92, 40),
      painter: _TrendPainter(
        // Up to so many percent there is a difference to see.
        clampDouble(trend.percent / 15, -1, 1),
        switch (trend.state) {
          TrendState.rising => colors.accent,
          TrendState.falling => colors.warning,
          TrendState.flat || TrendState.notEnough => colors.muted,
        },
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(this.rise, this.colour);

  /// 1 from the lower to the upper edge, below 0 for down.
  final double rise;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 4.0;
    final middle = size.height / 2;
    final half = rise * (middle - edge);
    canvas.drawLine(
      Offset(edge, middle + half),
      Offset(size.width - edge, middle - half),
      Paint()
        ..color = colour
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.rise != rise || old.colour != colour;
}
