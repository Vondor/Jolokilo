// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/history/history_queries.dart';
import '../../domain/model/records.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/fit_text.dart';
import '../workout/parts/workout_texts.dart';
import '../workout/workout_done_page.dart';
import 'history_texts.dart';

/// All past workouts by day, with cardio in between: N18, provisional.
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) =>
        services.database.readTogether((reader) => reader.history()),
    onError: workoutCantLoad,
    builder: _page,
  );

  Widget _page(BuildContext context, List<PastEntry>? entries) {
    final texts = AppLocalizations.of(context);
    if (entries == null || entries.isEmpty) {
      return AppPage(
        title: texts.historyTitle,
        children: [
          if (entries != null)
            Text(texts.historyNone, style: context.text.lead),
        ],
      );
    }
    final formats = Formats.of(context);
    // The year and month of "2026-12-29".
    String month(int index) => entries[index].when.day.substring(0, 7);
    return AppPage.list(
      title: texts.historyTitle,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.page,
            6,
            AppSizes.page,
            16,
          ),
          sliver: SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              final row = _Row(
                entry,
                key: ValueKey(switch (entry) {
                  PastTraining(:final workout) => workout.id,
                  PastCardio(:final entry) => entry.id,
                }),
                last:
                    index == entries.length - 1 ||
                    month(index + 1) != month(index),
              );
              if (index > 0 && month(index - 1) == month(index)) return row;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (index > 0) const SizedBox(height: AppSizes.gap),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Semantics(
                      header: true,
                      child: FitText(
                        formats.monthTitle(DateTime.parse(entry.when.day)),
                        style: context.text.sectionTitle,
                      ),
                    ),
                  ),
                  row,
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.entry, {required this.last, super.key});

  final PastEntry entry;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final formats = Formats.of(context);
    final colors = context.colors;
    final date = DateTime.parse(entry.when.day);
    final (icon, page, id) = switch (entry) {
      PastTraining(workout: Workout(:final id)) => (
        AppIcons.train,
        AppRoute.pastWorkout,
        id,
      ),
      PastCardio(entry: CardioEntry(:final id)) => (
        AppIcons.run,
        AppRoute.cardio,
        id,
      ),
    };
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => unawaited(page.open<void>(context, argument: id)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: last
              ? null
              : BoxDecoration(
                  border: Border(bottom: BorderSide(color: colors.line)),
                ),
          child: Row(
            spacing: 14,
            children: [
              SizedBox(
                width: hasLargeText(context) ? 64 : 46,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FitText(
                      formats.weekdayShort(date),
                      textAlign: TextAlign.center,
                      style: context.text.sectionTitle,
                    ),
                    Text('${date.day}', style: context.text.small),
                  ],
                ),
              ),
              AppIcon(icon, color: colors.accent),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    FitText(texts.nameOf(entry), style: context.text.rowTitle),
                    FitText(
                      texts.contentOf(entry, formats),
                      style: context.text.sub,
                    ),
                  ],
                ),
              ),
              AppIcon(AppIcons.next, size: 20, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
