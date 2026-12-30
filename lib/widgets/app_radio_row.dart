// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'app_icon.dart';
import 'fit_text.dart';

/// One of several things in a list of which one is chosen, as in 6.4.
class AppRadioRow extends StatelessWidget {
  const AppRadioRow({
    required this.title,
    required this.sub,
    required this.chosen,
    required this.onTap,
    this.canBeUsed = true,
    super.key,
  });

  final String title;
  final String sub;
  final bool chosen;

  /// Null if it can't be chosen, or not now.
  final VoidCallback? onTap;

  /// If false, it never can: then [sub] says why.
  final bool canBeUsed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: chosen,
        enabled: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 77),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.line)),
            ),
            child: Row(
              spacing: 14,
              children: [
                if (canBeUsed)
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: chosen
                          ? Border.all(color: colors.action, width: 8)
                          : Border.all(color: colors.muted, width: 2),
                    ),
                  )
                else
                  AppIcon(AppIcons.warning, size: 26, color: colors.muted),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      FitText(
                        title,
                        style: canBeUsed
                            ? context.text.rowTitle
                            : context.text.rowTitle.copyWith(
                                color: colors.muted,
                              ),
                      ),
                      FitText(sub, style: context.text.sub),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
