// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';

import '../../../domain/model/records.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../list/name_page.dart';
import '../list/plan_actions.dart';

Future<void> renamePlan(BuildContext context, Plan plan) {
  final texts = AppLocalizations.of(context);
  return openPlanPage<void>(
    context,
    NamePage(
      title: texts.plansRenamePlan,
      button: texts.commonSave,
      name: plan.name,
      onSave: (context, name) async {
        final isDone = await changePlans(
          context,
          (store) => store.renamePlan(plan.id, name),
        );
        if (isDone && context.mounted && isStillOpen(context)) {
          Navigator.pop(context);
        }
      },
    ),
  );
}
