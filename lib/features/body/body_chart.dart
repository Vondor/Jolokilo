// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../domain/body/body_history.dart';
import '../../domain/body/body_measure.dart';
import '../../domain/model/day.dart';
import '../../domain/model/records.dart';
import '../../domain/progress/exercise_progress.dart' show ProgressSpan;
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/time_chart.dart';
import '../progress/progress_texts.dart';
import '../workout/parts/workout_texts.dart';
import 'body_texts.dart';

/// The newest value, how it changed, and every measurement as a dot. It needs
/// the id of the body part as its key.
class BodyChart extends StatefulWidget {
  const BodyChart(this.history, {super.key});

  /// With at least one entry.
  final BodyHistory history;

  @override
  State<BodyChart> createState() => _BodyChartState();
}

class _BodyChartState extends State<BodyChart> {
  var _showsTrend = false;

  /// Null until the user chose one.
  ProgressSpan? _span;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final formats = Formats.of(context);
    final now = context.services.now();
    final history = widget.history;
    final unit = history.part.unit;

    List<Measurement> inSpan(ProgressSpan span) =>
        history.shownIn(span, today: now.day);
    final spans = history.spans(today: now.day);
    final span = spans.contains(_span)
        ? _span!
        // One dot alone shows no change if there are more.
        : spans.firstWhere(
            (it) => inSpan(it).length > 1,
            orElse: () => spans.first,
          );
    final shown = inSpan(span);
    final first = shown.first, last = shown.last;
    final dots = [
      for (final it in shown) (day: it.when.day, value: it.value.toDouble()),
    ];
    final evened = [
      for (final it in history.evened)
        if (span.has(it.day, today: now.day)) it,
    ];
    final hasTrend = evened.length > 1;
    final showsTrend = hasTrend && _showsTrend;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 11,
      children: [
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            FitText(
              texts.bodyValueOf(unit, last.value, formats),
              style: context.text.result,
            ),
            if (first.when.day != last.when.day)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  texts.bodyChangeSince(
                    unit,
                    first: first,
                    last: last,
                    formats: formats,
                    now: now,
                  ),
                  style: context.text.bodyMuted,
                ),
              ),
          ],
        ),
        if (daysSince(last.when.day, today: now.day) > TimeChart.gapDays)
          Text(
            texts.bodyLastMeasured(dateOf(context, last.when.day, now: now)),
            style: context.text.bodyMuted,
          ),
        if (spans.length > 1)
          AppChips(
            children: [
              for (final it in spans)
                AppChip(
                  texts.spanName(it),
                  chosen: it == span,
                  onTap: () => setState(() => _span = it),
                ),
            ],
          ),
        TimeChart(
          dots: dots,
          today: now.day,
          isJoined: true,
          evened: showsTrend ? evened : const [],
          inWords: _inWords(context, shown),
          writeValue: (value) =>
              formats.decimal(value.round(), decimals: unit.decimals),
          unit: unit.one.toDouble(),
          // A few hundred grams never fill the chart. Our own choice.
          leastRange: 4.0 * unit.one,
        ),
        if (TimeChart.hasGap(dots))
          Row(
            spacing: 12,
            children: [
              DashedSample(isStrong: !showsTrend),
              Expanded(child: Text(texts.bodyDashed, style: context.text.sub)),
            ],
          ),
        if (hasTrend)
          AppSwitchRow(
            title: texts.progressShowTrend,
            sub: texts.bodyTrendText(evenedDays),
            on: showsTrend,
            onChanged: (it) => setState(() => _showsTrend = it),
          ),
      ],
    );
  }

  /// The chart for whoever can't see it.
  String _inWords(BuildContext context, List<Measurement> shown) {
    final texts = AppLocalizations.of(context);
    final formats = Formats.of(context);
    final now = context.services.now();
    final part = widget.history.part;
    final first = shown.first, last = shown.last;
    String date(Measurement it) => dateOf(context, it.when.day, now: now);
    String written(int value) => texts.bodyValueOf(part.unit, value, formats);
    final what = texts.bodyPartName(part);
    final count = texts.dataMeasurements(shown.length);
    if (shown.length == 1) {
      return texts.progressChartOne(
        what,
        count,
        date(first),
        written(first.value),
      );
    }
    final values = [for (final it in shown) it.value];
    final longest = [
      for (var i = 1; i < shown.length; i++)
        daysSince(shown[i - 1].when.day, today: shown[i].when.day),
    ].reduce(max);
    return [
      texts.progressChart(
        what,
        count,
        first.when.day == last.when.day
            ? date(first)
            : texts.progressPeriod(date(first), date(last)),
        written(first.value),
        written(last.value),
        written(values.reduce(min)),
        written(values.reduce(max)),
      ),
      if (longest > TimeChart.gapDays) texts.bodyLongestGap(longest),
    ].join(' ');
  }
}

/// Every entry of one body part, to look up and to correct.
List<Widget> bodyEntrySlivers(BuildContext context, BodyHistory history) {
  final texts = AppLocalizations.of(context);
  final formats = Formats.of(context);
  final now = context.services.now();
  final entries = history.entries;
  return [
    SliverPadding(
      padding: const EdgeInsets.fromLTRB(AppSizes.page, 12, AppSizes.page, 0),
      sliver: SliverToBoxAdapter(
        child: Semantics(
          header: true,
          child: FitText(texts.bodyEntries, style: context.text.sectionTitle),
        ),
      ),
    ),
    SliverPadding(
      padding: const EdgeInsets.fromLTRB(AppSizes.page, 0, AppSizes.page, 16),
      sliver: SliverList.builder(
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return AppRow(
            key: ValueKey(entry.id),
            title: texts.bodyValueOf(history.part.unit, entry.value, formats),
            sub: bodyDayOf(context, entry.when.day, now: now),
            last: index == entries.length - 1,
            onTap: () => unawaited(
              AppRoute.bodyEntry.open<void>(context, argument: entry.id),
            ),
          );
        },
      ),
    ),
  ];
}
