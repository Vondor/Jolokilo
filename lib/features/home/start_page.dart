// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/stored.dart';
import '../../app/tabs_page.dart';
import '../../app/theme.dart';
import '../../data/home/home_queries.dart';
import 'first_start_page.dart';

/// What the app opens with: the first page as long as nothing was ever made or
/// done, then the tabs.
class StartPage extends StatelessWidget {
  const StartPage({super.key});

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) => isFirstStart(services.database),
    // Each tab says itself what it can't read.
    onError: (_) => const TabsPage(),
    builder: (context, isFirst) => switch (isFirst) {
      null => ColoredBox(color: context.colors.background),
      true => const FirstStartPage(),
      false => const TabsPage(),
    },
  );
}
