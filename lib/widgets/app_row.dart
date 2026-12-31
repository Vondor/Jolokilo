// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'app_icon.dart';
import 'app_switch.dart';
import 'fit_text.dart';

/// One row of a list, with a line below it unless it is the [last].
class AppRow extends StatelessWidget {
  const AppRow({
    required this.title,
    this.sub,
    this.subSpoken,
    this.icon,
    this.onTap,
    this.onLongPress,
    this.trailing,
    this.value,
    this.height = 60,
    this.last = false,
    super.key,
  });

  final String title;

  /// The small line below the title.
  final String? sub;

  /// What a screen reader says instead of [sub].
  final String? subSpoken;
  final AppIcons? icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Something small at the right end, such as a check mark. A row that can be
  /// tapped gets an arrow if this and [value] are left out; pass
  /// `SizedBox.shrink()` for none.
  final Widget? trailing;

  /// A text, tag or button at the right end. It moves below the title when the
  /// text of the phone is large.
  final Widget? value;
  final double height;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final sub = this.sub;
    final value = this.value;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 16 * 1.4;
    final trailing =
        this.trailing ??
        (onTap != null && value == null
            ? AppIcon(AppIcons.next, size: 20, color: context.colors.muted)
            : null);
    return _RowFrame(
      height: height,
      last: last,
      onTap: onTap,
      onLongPress: onLongPress,
      children: [
        if (icon != null)
          AppIcon(icon, size: AppSizes.icon, color: context.colors.accent),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              // A name the user typed can have a very long word.
              FitText(title, style: context.text.rowTitle),
              if (sub != null)
                Semantics(
                  label: subSpoken,
                  excludeSemantics: subSpoken != null,
                  child: FitText(sub, style: context.text.sub),
                ),
              if (value != null && largeText) value,
            ],
          ),
        ),
        if (value != null && !largeText) value,
        ?trailing,
      ],
    );
  }
}

/// A row with a switch. The whole row can be tapped.
class AppSwitchRow extends StatelessWidget {
  const AppSwitchRow({
    required this.title,
    required this.on,
    required this.onChanged,
    this.sub,
    this.height = 64,
    this.last = false,
    super.key,
  });

  final String title;
  final String? sub;
  final bool on;
  final ValueChanged<bool>? onChanged;
  final double height;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final sub = this.sub;
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: Semantics(
        toggled: on,
        enabled: onChanged != null,
        child: _RowFrame(
          height: height,
          last: last,
          onTap: onChanged == null ? null : () => onChanged(!on),
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(title, style: context.text.rowTitle),
                  if (sub != null) FitText(sub, style: context.text.sub),
                ],
              ),
            ),
            SwitchPicture(on: on),
          ],
        ),
      ),
    );
  }
}

/// Choices of which exactly one holds, such as the languages in 7.3.
class AppChoiceList<T> extends StatelessWidget {
  const AppChoiceList({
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
  Widget build(BuildContext context) => Column(
    spacing: AppSizes.gap,
    children: [
      for (final MapEntry(key: choice, value: name) in choices.entries)
        MergeSemantics(
          child: Semantics(
            inMutuallyExclusiveGroup: true,
            checked: choice == chosen,
            child: _RowFrame(
              height: 67,
              last: false,
              onTap: () => onChosen(choice),
              children: [
                Expanded(child: Text(name, style: context.text.choice)),
                if (choice == chosen)
                  AppIcon(
                    AppIcons.check,
                    size: 28,
                    color: context.colors.accent,
                  ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _RowFrame extends StatelessWidget {
  const _RowFrame({
    required this.children,
    required this.height,
    required this.last,
    required this.onTap,
    this.onLongPress,
  });

  final List<Widget> children;
  final double height;
  final bool last;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: last
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: context.colors.line)),
            ),
      child: Row(spacing: 14, children: children),
    );
    if (onTap == null && onLongPress == null) return row;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(onTap: onTap, onLongPress: onLongPress, child: row),
    );
  }
}
