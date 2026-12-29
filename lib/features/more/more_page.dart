// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';

/// Picture 7.1. A step adds its row when the function works, in the order of
/// the picture.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: texts.tabsMore,
      back: false,
      gap: 0,
      children: [
        AppRow(
          title: texts.dataTitle,
          sub: texts.dataMoreSub,
          icon: AppIcons.share,
          height: 62,
          onTap: () => AppRoute.export.open<void>(context),
        ),
        AppRow(
          title: texts.settingsTitle,
          icon: AppIcons.gear,
          height: 62,
          onTap: () => AppRoute.settings.open<void>(context),
          last: true,
        ),
      ],
    );
  }
}
