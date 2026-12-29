// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'fit_text.dart';

/// Chips side by side; they continue on the next line when there is no room.
class AppChips extends StatelessWidget {
  const AppChips({required this.children, super.key});

  final List<AppChip> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// One chip. [chosen] is null for a chip that does something instead of being
/// chosen, such as "Add a note".
class AppChip extends StatelessWidget {
  const AppChip(this.label, {required this.onTap, this.chosen, super.key});

  final String label;
  final bool? chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final chosen = this.chosen ?? false;
    final shape = StadiumBorder(
      side: BorderSide(
        color: chosen ? colors.action : colors.line,
        width: AppSizes.border,
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: this.chosen,
        child: Material(
          color: chosen ? colors.action : colors.background,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSizes.touch),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 8,
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: context.text.label.copyWith(
                      color: chosen ? colors.onAction : colors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two or three choices in one bar that change what the page shows, such as
/// "Planned" and "Really trained".
class AppSegments<T> extends StatelessWidget {
  const AppSegments({
    required this.choices,
    required this.chosen,
    required this.onChosen,
    super.key,
  });

  /// What can be chosen, with its name on the screen.
  final Map<T, String> choices;
  final T chosen;
  final ValueChanged<T> onChosen;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.soft,
      borderRadius: BorderRadius.circular(AppSizes.fieldRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            for (final MapEntry(key: choice, value: name) in choices.entries)
              Expanded(
                child: MergeSemantics(
                  child: Semantics(
                    inMutuallyExclusiveGroup: true,
                    button: true,
                    selected: choice == chosen,
                    // The tap also counts on the edge of the bar.
                    child: InkWell(
                      onTap: () => onChosen(choice),
                      borderRadius: BorderRadius.circular(AppSizes.fieldRadius),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Ink(
                          decoration: BoxDecoration(
                            color: choice == chosen ? colors.action : null,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Center(
                                heightFactor: 1,
                                child: FitText(
                                  name,
                                  textAlign: TextAlign.center,
                                  style: context.text.label.copyWith(
                                    color: choice == chosen
                                        ? colors.onAction
                                        : colors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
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
