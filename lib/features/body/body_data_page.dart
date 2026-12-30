// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/body/body_store.dart';
import '../../domain/body/body_history.dart';
import '../../domain/body/body_measure.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../plans/list/plan_actions.dart' show openPlanPage;
import '../workout/parts/workout_texts.dart';
import 'body_chart.dart';
import 'body_part_page.dart';
import 'body_texts.dart';

/// Picture 4.7. The list of all entries below it, where one can be corrected,
/// is not in the picture.
class BodyDataPage extends StatefulWidget {
  const BodyDataPage({required this.choice, super.key});

  /// "Exercises" and "My body", which the tab puts on top.
  final Widget choice;

  @override
  State<BodyDataPage> createState() => _BodyDataPageState();
}

class _BodyDataPageState extends State<BodyDataPage> {
  var _measure = BodyMeasure.weight;

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) => BodyStore(services.database).histories(),
    onError: (context) => _page(context, [
      Text(AppLocalizations.of(context).bodyCantLoad, style: context.text.lead),
    ]),
    builder: (context, histories) {
      if (histories == null) return _page(context, const []);
      final texts = AppLocalizations.of(context);
      final history = histories
          .where((it) => it.part.id == _measure.id)
          .firstOrNull;
      final others = [
        for (final it in histories)
          if (!measuresInTab.contains(BodyMeasure.of(it.part.id))) it,
      ];
      return _page(context, [
        AppChips(
          children: [
            for (final it in measuresInTab)
              AppChip(
                switch (it) {
                  BodyMeasure.weight => texts.bodyWeightShort,
                  BodyMeasure.muscleMass => texts.bodyMuscleShort,
                  _ => texts.bodyPartName(it.part),
                },
                chosen: it == _measure,
                onTap: () => setState(() => _measure = it),
              ),
          ],
        ),
        if (history != null)
          BodyChart(history, key: ValueKey(_measure))
        else ...[
          Text(texts.bodyNone, style: context.text.lead),
          AppButton.primary(texts.bodyAdd, onPressed: _add),
        ],
        if (others.isNotEmpty) _others(context, others),
      ], history: history);
    },
  );

  void _add() => unawaited(AppRoute.bodyEntry.open<void>(context));

  Widget _others(BuildContext context, List<BodyHistory> others) {
    final texts = AppLocalizations.of(context);
    final now = context.services.now();
    return Column(
      children: [
        for (final BodyHistory(:part, :entries) in others)
          AppRow(
            key: ValueKey(part.id),
            title: texts.bodyPartName(part),
            sub: texts.binDated(
              texts.bodyValueOf(
                part.unit,
                entries.first.value,
                Formats.of(context),
              ),
              dateOf(context, entries.first.when.day, now: now),
            ),
            last: part.id == others.last.part.id,
            onTap: () =>
                unawaited(openPlanPage<void>(context, BodyPartPage(part.id))),
          ),
      ],
    );
  }

  Widget _page(
    BuildContext context,
    List<Widget> children, {
    BodyHistory? history,
  }) {
    final texts = AppLocalizations.of(context);
    return AppPage.list(
      title: texts.tabsProgress,
      back: false,
      actions: [
        AppIconButton(AppIcons.plus, label: texts.bodyAdd, onPressed: _add),
      ],
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.page,
            6,
            AppSizes.page,
            4,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 11,
              children: [widget.choice, ...children],
            ),
          ),
        ),
        if (history != null) ...bodyEntrySlivers(context, history),
      ],
    );
  }
}
