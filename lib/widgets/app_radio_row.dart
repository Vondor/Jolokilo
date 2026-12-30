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
    super.key,
  });

  final String title;
  final String sub;
  final bool chosen;

  /// Null if it can't be chosen: then [sub] says why.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final canChoose = onTap != null;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: chosen,
        enabled: canChoose,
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
                if (canChoose)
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
                        style: canChoose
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
