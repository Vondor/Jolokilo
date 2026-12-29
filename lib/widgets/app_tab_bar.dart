// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'app_icon.dart';
import 'fit_text.dart';

/// The bar at the bottom with the four parts of the app.
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    required this.tabs,
    required this.chosen,
    required this.onChosen,
    super.key,
  });

  final List<(AppIcons, String)> tabs;
  final int chosen;
  final ValueChanged<int> onChosen;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return Material(
      color: context.colors.background,
      shape: Border(top: BorderSide(color: context.colors.line)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, 5, 8, inset > 8 ? inset + 4 : 12),
        child: Row(
          children: [
            for (final (index, (icon, name)) in tabs.indexed)
              Expanded(
                child: MergeSemantics(
                  child: Semantics(
                    button: true,
                    selected: index == chosen,
                    child: InkWell(
                      onTap: () => onChosen(index),
                      borderRadius: BorderRadius.circular(AppSizes.fieldRadius),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 3,
                          children: [
                            AppIcon(
                              icon,
                              size: AppSizes.icon,
                              color: index == chosen
                                  ? context.colors.accent
                                  : context.colors.muted,
                            ),
                            // All four as large as the longest one allows.
                            FitText(
                              name,
                              maxLines: 1,
                              sameSizeAs: [for (final (_, name) in tabs) name],
                              style: index == chosen
                                  ? context.text.tabChosen
                                  : context.text.tab,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
