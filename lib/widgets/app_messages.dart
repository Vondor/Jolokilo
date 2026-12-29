// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_button.dart';
import 'app_icon.dart';
import 'fit_text.dart';

/// Asks before something that matters. True only if the user said yes; the
/// back button and a tap beside the question mean no.
Future<bool> askFirst(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  String? no,

  /// For deleting: "yes" is no longer the green button.
  bool danger = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(AppSizes.page),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.page),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Semantics(
              header: true,
              namesRoute: true,
              child: FitText(title, style: context.text.boxTitle),
            ),
            FitText(text, style: context.text.bodyMuted),
            const SizedBox(height: 4),
            if (danger)
              AppButton.secondary(
                yes,
                danger: true,
                onPressed: () => Navigator.pop(context, true),
              )
            else
              AppButton.primary(
                yes,
                onPressed: () => Navigator.pop(context, true),
              ),
            AppButton.quiet(
              no ?? AppLocalizations.of(context).commonCancel,
              onPressed: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    ),
  );
  return answer ?? false;
}

/// Slides a few choices or fields up from the bottom of the screen. Close it
/// with `Navigator.pop(context, answer)`.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  AppIcons? icon,
  required List<Widget> Function(BuildContext context) children,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      AppSizes.page,
      AppSizes.page,
      AppSizes.page,
      24 +
          MediaQuery.viewInsetsOf(context).bottom +
          MediaQuery.viewPaddingOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.gap,
      children: [
        if (icon != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppIcon(icon, size: 44, color: context.colors.accent),
          ),
        Semantics(
          header: true,
          namesRoute: true,
          child: FitText(title, style: context.text.pageTitle),
        ),
        ...children(context),
      ],
    ),
  ),
);

/// Takes the last message away, before a step that its "Undo" would undo too.
void removeNotice(BuildContext context) =>
    ScaffoldMessenger.of(context).removeCurrentSnackBar();

/// A short message at the bottom. With [onUndo] it has a button that takes the
/// last step back; it then stays longer, and with a screen reader until it is
/// closed.
void showNotice(BuildContext context, String text, {VoidCallback? onUndo}) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // A name the user typed can have a very long word.
          content: Builder(
            builder: (context) =>
                FitText(text, style: DefaultTextStyle.of(context).style),
          ),
          duration: Duration(seconds: onUndo == null ? 4 : 8),
          persist: onUndo != null && MediaQuery.accessibleNavigationOf(context),
          action: onUndo == null
              ? null
              : SnackBarAction(
                  label: AppLocalizations.of(context).commonUndo,
                  onPressed: onUndo,
                ),
        ),
      );
