// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'app_icon.dart';
import 'fit_text.dart';

enum _Kind { primary, secondary, quiet, inverse }

/// The heights of a button in the pictures.
enum AppButtonSize {
  /// Two answers side by side.
  small(52),
  normal(58),

  /// "Start workout" on the home screen.
  large(64),

  /// The one button used after every set.
  huge(76);

  const AppButtonSize(this.height);

  final double height;
}

/// Every button with a text. As wide as its place unless [wide] is false.
class AppButton extends StatelessWidget {
  /// The one thing most people do next.
  const AppButton.primary(
    this.label, {
    required this.onPressed,
    this.size = AppButtonSize.normal,
    this.icon,
    super.key,
  }) : _kind = _Kind.primary,
       danger = false,
       accent = false,
       wide = true,
       startAligned = false;

  /// Everything else. [danger] is for deleting.
  const AppButton.secondary(
    this.label, {
    required this.onPressed,
    this.size = AppButtonSize.normal,
    this.icon,
    this.danger = false,
    this.startAligned = false,
    super.key,
  }) : _kind = _Kind.secondary,
       accent = false,
       wide = true;

  /// Only text. [accent] makes it green or lime, [danger] is for deleting.
  const AppButton.quiet(
    this.label, {
    required this.onPressed,
    this.icon,
    this.accent = false,
    this.danger = false,
    this.wide = true,
    super.key,
  }) : _kind = _Kind.quiet,
       size = AppButtonSize.normal,
       startAligned = false;

  /// A white or black button on the green page of the rest timer.
  const AppButton.inverse(
    this.label, {
    required this.onPressed,
    this.size = AppButtonSize.normal,
    this.icon,
    super.key,
  }) : _kind = _Kind.inverse,
       danger = false,
       accent = false,
       wide = true,
       startAligned = false;

  final String label;

  /// Null switches the button off.
  final VoidCallback? onPressed;
  final _Kind _kind;
  final AppButtonSize size;
  final AppIcons? icon;
  final bool danger;
  final bool accent;
  final bool wide;

  /// For a list of questions, where the text starts at the left.
  final bool startAligned;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (background, foreground) = onPressed == null
        ? (_kind == _Kind.quiet ? null : colors.soft, colors.muted)
        : switch (_kind) {
            _Kind.primary => (colors.action, colors.onAction),
            _Kind.secondary => (
              colors.background,
              danger ? colors.warning : colors.ink,
            ),
            _Kind.quiet => (
              null,
              danger
                  ? colors.warning
                  : accent
                  ? colors.accent
                  : colors.muted,
            ),
            _Kind.inverse => (colors.inverse, colors.onInverse),
          };
    final quiet = _kind == _Kind.quiet;
    final style = quiet
        ? context.text.buttonQuiet
        : switch (size) {
            AppButtonSize.small || AppButtonSize.normal => context.text.button,
            AppButtonSize.large => context.text.buttonLarge,
            AppButtonSize.huge => context.text.buttonHuge,
          };
    final icon = this.icon;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: background,
        disabledBackgroundColor: background,
        overlayColor: foreground,
        minimumSize: Size(
          wide ? double.infinity : AppSizes.touch,
          quiet ? AppSizes.touch : size.height,
        ),
        padding: EdgeInsets.symmetric(horizontal: wide ? 16 : 4, vertical: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        alignment: startAligned
            ? AlignmentDirectional.centerStart
            : Alignment.center,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.buttonRadius),
          side: _kind == _Kind.secondary
              ? BorderSide(color: colors.line, width: AppSizes.border)
              : BorderSide.none,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          if (icon != null) AppIcon(icon, size: 22, color: foreground),
          Flexible(
            child: FitText(
              label,
              textAlign: startAligned ? TextAlign.start : TextAlign.center,
              style: style.copyWith(color: foreground, height: 1.25),
            ),
          ),
        ],
      ),
    );
  }
}

/// A button that is only an icon. [label] is what a screen reader says, and
/// what appears while the button is held.
class AppIconButton extends StatelessWidget {
  const AppIconButton(
    this.icon, {
    required this.label,
    required this.onPressed,
    super.key,
  });

  final AppIcons icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(
      width: AppSizes.touch,
      height: AppSizes.touch,
    ),
    style: IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: AppIcon(
      icon,
      size: AppSizes.icon,
      color: onPressed == null ? context.colors.muted : null,
    ),
  );
}
