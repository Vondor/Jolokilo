// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../widgets/not_ready_page.dart';

/// Pictures 3.1 and 3.3. Filled by M4.2 and M4.3.
class MusclesPage extends StatelessWidget {
  const MusclesPage({super.key});

  @override
  Widget build(BuildContext context) => NotReadyPage(
    title: AppLocalizations.of(context).tabsMuscles,
    back: false,
  );
}
