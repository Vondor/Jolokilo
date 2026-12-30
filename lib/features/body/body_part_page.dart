// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/body/body_store.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_page.dart';
import 'body_chart.dart';
import 'body_texts.dart';

/// The chart behind a row of picture 4.7, such as "Waist". It has no picture
/// of its own and looks like the tab.
class BodyPartPage extends StatelessWidget {
  const BodyPartPage(this.partId, {super.key});

  final String partId;

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) async =>
        (history: await BodyStore(services.database).history(partId)),
    onError: (context) => _only(context, (texts) => texts.bodyCantLoad),
    builder: (context, answer) => switch (answer) {
      null => const AppPage(title: '', children: []),
      (history: null) => _only(context, (texts) => texts.bodyNone),
      (history: final it?) => AppPage.list(
        title: AppLocalizations.of(context).bodyPartName(it.part),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.page,
              6,
              AppSizes.page,
              4,
            ),
            sliver: SliverToBoxAdapter(
              child: it.entries.isEmpty
                  ? Text(
                      AppLocalizations.of(context).bodyNone,
                      style: context.text.lead,
                    )
                  : BodyChart(it),
            ),
          ),
          if (it.entries.isNotEmpty) ...bodyEntrySlivers(context, it),
        ],
      ),
    },
  );

  static Widget _only(
    BuildContext context,
    String Function(AppLocalizations texts) text,
  ) => AppPage(
    title: '',
    children: [
      Text(text(AppLocalizations.of(context)), style: context.text.lead),
    ],
  );
}
