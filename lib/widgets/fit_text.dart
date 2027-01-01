// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Text that wraps between words, and at a zero-width space, but never inside a
/// word: if the longest word is wider than its place, the text gets smaller
/// until it fits. For titles and buttons, which would break at the largest text
/// size of the phone.
///
/// Not for places that ask for the natural width of their content
/// (`IntrinsicWidth`, Flutter's own dialogs).
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    required this.style,
    this.textAlign,
    this.maxLines,
    this.sameSizeAs = const [],
    super.key,
  });

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  /// 1 for a text that must stay on one line, such as the name of a tab.
  final int? maxLines;

  /// Texts beside this one, in places of the same width, that should all have
  /// the size of the longest.
  final List<String> sameSizeAs;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      );
      var needed = 0.0;
      for (final each in {text, ...sameSizeAs}) {
        painter
          // Bold is the widest: the chosen tab must not change the others.
          ..text = TextSpan(
            // Flutter breaks a line at this sign, but does not count with it.
            text: each.replaceAll('\u200b', ' '),
            style: sameSizeAs.isEmpty
                ? style
                : style.copyWith(fontWeight: FontWeight.w700),
          )
          ..layout();
        needed = max(
          needed,
          maxLines == 1 ? painter.maxIntrinsicWidth : painter.minIntrinsicWidth,
        );
      }
      painter.dispose();
      // A little less than the exact share, because widths are rounded.
      final share = needed <= constraints.maxWidth
          ? 1.0
          : constraints.maxWidth / needed * 0.98;
      return Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        textScaler: _Share(MediaQuery.textScalerOf(context), share),
        style: style,
      );
    },
  );
}

/// The text size of the phone, made smaller by a fixed share.
@immutable
class _Share extends TextScaler {
  const _Share(this.phone, this.share);

  final TextScaler phone;
  final double share;

  @override
  double scale(double fontSize) => phone.scale(fontSize) * share;

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _Share && other.phone == phone && other.share == share;

  @override
  int get hashCode => Object.hash(phone, share);
}
