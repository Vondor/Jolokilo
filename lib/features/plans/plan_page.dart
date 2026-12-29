// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/plans/plan_store.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import 'list/plan_actions.dart';

/// Picture 1.5. The frame with the way to the plan menu is there; M2.8 fills
/// the rest.
class PlanPage extends StatelessWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context) {
    final id = AppRoute.argumentOf<String>(context);
    return Stored(
      read: (services) => PlanStore(services.database).read(),
      onError: plansNotRead,
      builder: (context, library) {
        final line = library?.plan(id);
        if (line == null) return const AppPage(title: '', children: []);
        final texts = AppLocalizations.of(context);
        return AppPage(
          title: line.plan.name,
          actions: [
            AppIconButton(
              AppIcons.more,
              label: texts.plansMoreForPlan,
              onPressed: () =>
                  AppRoute.planMenu.open<void>(context, argument: id),
            ),
          ],
          children: [Text(texts.commonNotReady, style: context.text.lead)],
        );
      },
    );
  }
}
