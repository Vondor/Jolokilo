// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/stored.dart';
import '../../data/bin/bin_store.dart';
import '../../domain/bin/bin_content.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../backup/backup_page.dart';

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
        const BackupRow(),
        AppRow(
          title: texts.dataTitle,
          sub: texts.dataMoreSub,
          icon: AppIcons.share,
          height: 62,
          onTap: () => AppRoute.export.open<void>(context),
        ),
        Stored(
          read: (services) =>
              BinStore(services.database, now: services.now).read(),
          onError: (context) => _bin(context, null),
          builder: _bin,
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

  /// As in the picture, with how many things are in it.
  Widget _bin(BuildContext context, BinContent? content) {
    final texts = AppLocalizations.of(context);
    return AppRow(
      title: texts.binTitle,
      sub: content == null ? null : texts.binThings(content.size),
      icon: AppIcons.bin,
      height: 62,
      onTap: () => AppRoute.bin.open<void>(context),
    );
  }
}
