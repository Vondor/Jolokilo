// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../widgets/not_ready_page.dart';

/// Picture 1.2. Filled by M2.8. `AppRoute.argumentOf<String?>(context)` is the
/// id of the folder the plan goes into, or null if the user came from the list.
class NewPlanPage extends StatelessWidget {
  const NewPlanPage({super.key});

  @override
  Widget build(BuildContext context) => const NotReadyPage();
}
