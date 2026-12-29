// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../widgets/not_ready_page.dart';

/// Picture 4.1. Filled by M5.2.
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) => NotReadyPage(
    title: AppLocalizations.of(context).tabsProgress,
    back: false,
  );
}
