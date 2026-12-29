// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// A box with round corners that keeps things together.
class AppBox extends StatelessWidget {
  const AppBox({
    required List<Widget> this.children,
    this.gap = 8,
    this.padding = const EdgeInsets.all(16),
    super.key,
  }) : builder = null;

  /// The box in the colour of the main button, for example with the next
  /// workout. Everything inside asks the context of the [builder] for its
  /// colours and text styles, so that it can be read on that colour.
  const AppBox.strong({
    required List<Widget> Function(BuildContext context) this.builder,
    this.gap = 8,
    this.padding = const EdgeInsets.all(20),
    super.key,
  }) : children = null;

  final List<Widget>? children;
  final List<Widget> Function(BuildContext context)? builder;
  final double gap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final builder = this.builder;
    if (builder == null) return _box(context.colors.soft, children!);
    return Theme(
      data: AppTheme.onStrongBox(context),
      child: Builder(
        builder: (context) => DefaultTextStyle(
          style: context.text.body,
          child: _box(context.colors.background, builder(context)),
        ),
      ),
    );
  }

  Widget _box(Color colour, List<Widget> children) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: colour,
      borderRadius: BorderRadius.circular(AppSizes.boxRadius),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: children,
    ),
  );
}

/// A word or two on a small coloured patch. [strong] for the one that stands
/// out, such as "Training now".
class AppTag extends StatelessWidget {
  const AppTag(this.text, {this.strong = false, super.key});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: strong ? colors.highlight : colors.soft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: context.text.small.copyWith(
          color: strong ? colors.onHighlight : colors.muted,
        ),
      ),
    );
  }
}
