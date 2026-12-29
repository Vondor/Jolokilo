// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// A switch on its own. In a row, use `AppSwitchRow`: there the whole row can
/// be tapped.
class AppSwitch extends StatelessWidget {
  const AppSwitch({
    required this.label,
    required this.on,
    required this.onChanged,
    super.key,
  });

  /// What a screen reader says.
  final String label;
  final bool on;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: Semantics(
        label: label,
        toggled: on,
        enabled: onChanged != null,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onChanged == null ? null : () => onChanged(!on),
            borderRadius: BorderRadius.circular(AppSizes.touch / 2),
            child: SizedBox(
              height: AppSizes.touch,
              child: Center(widthFactor: 1, child: SwitchPicture(on: on)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Only what a switch looks like.
class SwitchPicture extends StatelessWidget {
  const SwitchPicture({required this.on, super.key});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const time = Duration(milliseconds: 120);
    return AnimatedContainer(
      duration: time,
      width: 54,
      height: 32,
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: on ? colors.action : colors.muted,
        shape: const StadiumBorder(),
      ),
      child: AnimatedAlign(
        duration: time,
        alignment: on
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Container(
          width: 24,
          height: 24,
          decoration: ShapeDecoration(
            color: on ? colors.onAction : colors.background,
            shape: const CircleBorder(),
          ),
        ),
      ),
    );
  }
}
