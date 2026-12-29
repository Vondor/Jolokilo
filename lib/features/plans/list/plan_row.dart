// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../domain/plans/plan_library.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_row.dart';
import 'plan_actions.dart';

/// A plan in a list. A tap opens it, holding it moves it to another folder.
class PlanRow extends StatelessWidget {
  const PlanRow(
    this.line, {
    this.icon,
    this.height = 68,
    this.last = false,
    super.key,
  });

  final PlanLine line;
  final AppIcons? icon;
  final double height;
  final bool last;

  @override
  Widget build(BuildContext context) => AppRow(
    title: line.plan.name,
    sub: planContent(AppLocalizations.of(context), line),
    icon: icon,
    height: height,
    last: last,
    onTap: () => AppRoute.plan.open<void>(context, argument: line.plan.id),
    onLongPress: () => movePlan(context, line),
  );
}
