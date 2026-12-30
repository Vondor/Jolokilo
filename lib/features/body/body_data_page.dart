// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/body/body_store.dart';
import '../../domain/body/body_measure.dart';
import '../../domain/model/records.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import 'body_texts.dart';

/// Picture 4.7, so far with the entries of the body weight instead of a chart.
/// The chart and the other measurements follow with M5.3.
class BodyDataPage extends StatelessWidget {
  const BodyDataPage({required this.choice, super.key});

  /// "Exercises" and "My body", which the tab puts on top.
  final Widget choice;

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) =>
        BodyStore(services.database).entries(BodyMeasure.weight),
    onError: (context) => _page(context, [
      Text(AppLocalizations.of(context).bodyCantLoad, style: context.text.lead),
    ]),
    builder: (context, entries) {
      final texts = AppLocalizations.of(context);
      return _page(context, [
        if (entries != null) ...[
          Semantics(
            header: true,
            child: FitText(texts.bodyWeight, style: context.text.sectionTitle),
          ),
          if (entries.isEmpty) ...[
            Text(texts.bodyNone, style: context.text.lead),
            AppButton.primary(
              texts.bodyEnterWeight,
              onPressed: () => _open(context),
            ),
          ],
        ],
      ], entries: entries ?? const []);
    },
  );

  void _open(BuildContext context, [String? id]) =>
      unawaited(AppRoute.bodyEntry.open<void>(context, argument: id));

  Widget _page(
    BuildContext context,
    List<Widget> top, {
    List<Measurement> entries = const [],
  }) {
    final texts = AppLocalizations.of(context);
    final formats = Formats.of(context);
    final now = context.services.now();
    const side = EdgeInsets.symmetric(horizontal: AppSizes.page);
    return AppPage.list(
      title: texts.tabsProgress,
      back: false,
      actions: [
        AppIconButton(
          AppIcons.plus,
          label: texts.bodyAdd,
          onPressed: () => _open(context),
        ),
      ],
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
          padding: side.copyWith(bottom: 16),
          sliver: SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return AppRow(
                key: ValueKey(entry.id),
                title: texts.bodyWeightOf(entry.value, formats),
                sub: bodyDayOf(context, entry.when.day, now: now),
                last: index == entries.length - 1,
                onTap: () => _open(context, entry.id),
              );
            },
          ),
        ),
      ],
    );
  }
}
