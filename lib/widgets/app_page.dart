// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_button.dart';
import 'app_icon.dart';
import 'fit_text.dart';
import 'tap_guard.dart';

/// The frame of every screen: title on top, content that scrolls, buttons at
/// the bottom.
///
/// With large text or an open keyboard there is little room, so title and
/// buttons scroll along with the content instead of covering it.
class AppPage extends StatelessWidget {
  /// A page made of [children], one below the other, [gap] apart. [bottom] is
  /// pushed to the lower end if there is room. [spread] shares the free room
  /// between all of them, for pages with few things on them.
  const AppPage({
    required this.children,
    this.title,
    this.sub,
    this.back = true,
    this.actions = const [],
    this.bottom = const [],
    this.spread = false,
    this.spreadFromTop = false,
    this.gap = AppSizes.gap,
    this.padding = const EdgeInsets.fromLTRB(
      AppSizes.page,
      6,
      AppSizes.page,
      16,
    ),
    this.footer = const [],
    super.key,
  }) : slivers = null;

  /// A page whose content is long and is only built where it is seen.
  const AppPage.list({
    required List<Widget> this.slivers,
    this.title,
    this.sub,
    this.back = true,
    this.actions = const [],
    this.footer = const [],
    super.key,
  }) : children = const [],
       bottom = const [],
       spread = false,
       spreadFromTop = false,
       gap = 0,
       padding = EdgeInsets.zero;

  /// Null for the few pages without a title line.
  final String? title;

  /// The small line below the title.
  final String? sub;

  /// Whether the title has an arrow to the page before. Without one the title
  /// is larger: the four tabs, and a workout, which ends with a cross instead.
  final bool back;

  /// [AppIconButton]s at the right of the title.
  final List<Widget> actions;

  final List<Widget> children;
  final List<Widget> bottom;
  final bool spread;

  /// With [spread]: no free room above the first and below the last of them.
  final bool spreadFromTop;
  final double gap;
  final EdgeInsets padding;
  final List<Widget>? slivers;

  /// The buttons that always stay in reach.
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final room =
        media.size.height - media.viewInsets.bottom - media.padding.vertical;
    final tight = room < 480 || media.textScaler.scale(16) > 16 * 1.4;

    // Keeps the last line clear of the phone's own bar at the bottom.
    final inset = this.footer.isEmpty ? media.padding.bottom : 0.0;

    final title = this.title;
    final header = title == null
        ? SizedBox(height: media.padding.top)
        : _Header(title, sub: sub, back: back, actions: actions);
    final footer = this.footer.isEmpty
        ? null
        : Padding(
            padding: EdgeInsets.fromLTRB(
              AppSizes.page,
              10,
              AppSizes.page,
              media.viewPadding.bottom > 16 ? media.viewPadding.bottom + 8 : 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: this.footer,
            ),
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.phoneBars(context),
      child: Scaffold(
        body: Column(
          children: [
            if (!tight) header,
            // The key keeps a field and its keyboard alive when the title
            // moves into the part that scrolls.
            Expanded(
              key: const ValueKey('content'),
              child: CustomScrollView(
                slivers: [
                  if (tight) SliverToBoxAdapter(child: header),
                  ...slivers ??
                      [
                        SliverLayoutBuilder(
                          key: const ValueKey('children'),
                          builder: (context, constraints) => _children(
                            tight
                                ? 0
                                : constraints.viewportMainAxisExtent - inset,
                          ),
                        ),
                      ],
                  if (tight && footer != null)
                    SliverToBoxAdapter(child: footer),
                  SliverToBoxAdapter(child: SizedBox(height: inset)),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: tight ? null : footer,
      ),
    );
  }

  Widget _children(double minHeight) {
    Widget column(List<Widget> children) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: children,
    );
    return SliverToBoxAdapter(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: padding,
          child: spread
              ? Column(
                  mainAxisAlignment: spreadFromTop
                      ? MainAxisAlignment.spaceBetween
                      : MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: children,
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: bottom.isEmpty ? 0 : gap,
                  children: [
                    column(children),
                    if (bottom.isNotEmpty) column(bottom),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(
    this.title, {
    required this.sub,
    required this.back,
    required this.actions,
  });

  final String title;
  final String? sub;
  final bool back;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final hasBack = back && Navigator.canPop(context);
    final sub = this.sub;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        hasBack ? 6 : AppSizes.page,
        14 + MediaQuery.paddingOf(context).top,
        10,
        8,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          spacing: 2,
          children: [
            if (hasBack)
              BackTap(
                child: AppIconButton(
                  AppIcons.back,
                  label: AppLocalizations.of(context).commonBack,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Semantics(
                    header: true,
                    namesRoute: true,
                    child: FitText(
                      title,
                      style: hasBack
                          ? context.text.pageTitle
                          : context.text.tabTitle,
                    ),
                  ),
                  if (sub != null) FitText(sub, style: context.text.sub),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}
