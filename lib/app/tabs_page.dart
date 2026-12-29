// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../features/home/home_page.dart';
import '../features/more/more_page.dart';
import '../features/muscles/muscles_page.dart';
import '../features/progress/progress_page.dart';
import '../l10n/generated/app_localizations.dart';
import '../widgets/app_icon.dart';
import '../widgets/app_tab_bar.dart';

/// The four tabs. A tab is built when it is first opened and then keeps its
/// place while the user is on another one.
class TabsPage extends StatefulWidget {
  const TabsPage({super.key});

  @override
  State<TabsPage> createState() => _TabsPageState();
}

class _TabsPageState extends State<TabsPage> {
  static const _pages = [HomePage(), MusclesPage(), ProgressPage(), MorePage()];

  var _chosen = 0;
  final _opened = {0};

  void _open(int index) => setState(() {
    _chosen = index;
    _opened.add(index);
  });

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return PopScope(
      // Back leads to the first tab before it leaves the app.
      canPop: _chosen == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _chosen,
          sizing: StackFit.expand,
          children: [
            for (final (index, page) in _pages.indexed)
              _opened.contains(index) ? page : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: AppTabBar(
          tabs: [
            (AppIcons.train, texts.tabsTrain),
            (AppIcons.body, texts.tabsMuscles),
            (AppIcons.chart, texts.tabsProgress),
            (AppIcons.menu, texts.tabsMore),
          ],
          chosen: _chosen,
          onChosen: _open,
        ),
      ),
    );
  }
}
