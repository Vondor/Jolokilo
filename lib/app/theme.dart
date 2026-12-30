// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Every colour, size and text style of the app. Nothing else in `lib/` may
/// name a colour (D-023); `test/colours_test.dart` checks that. The drawings
/// in `lib/pictures/` are the exception.
///
/// A screen asks its context: `context.colors.muted`, `context.text.body`.

const _green = Color(0xFF1F7A50);
const _lime = Color(0xFFB5E655);
const _white = Color(0xFFFFFFFF);
const _nearBlack = Color(0xFF1C242D);

/// The colours by what they are for, once for each look.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors._({
    required this.background,
    required this.soft,
    required this.ink,
    required this.muted,
    required this.line,
    required this.action,
    required this.onAction,
    required this.accent,
    required this.warning,
    required this.inverse,
    required this.onInverse,
    required this.notice,
    required this.onNotice,
    required this.noticeAction,
  });

  /// The page. The light and the dark one are also in
  /// `android/app/src/main/res/values*/colors.xml`, for the moment Android
  /// opens the app.
  final Color background;

  /// Boxes, tags and the buttons beside a number.
  final Color soft;

  /// Text and icons.
  final Color ink;

  /// Text that matters less.
  final Color muted;

  /// Lines between rows and around fields.
  final Color line;

  /// The main button, the chosen chip, a switch that is on.
  final Color action;
  final Color onAction;

  /// Icons of rows, the tab you are on, text you can tap.
  final Color accent;

  /// Text and icons for something that goes wrong or deletes.
  final Color warning;

  /// The button on a box or page that has the colour of the main button.
  final Color inverse;
  final Color onInverse;

  /// The short message at the bottom, for example with "Undo".
  final Color notice;
  final Color onNotice;
  final Color noticeAction;

  /// A tag that stands out. The same in every look.
  Color get highlight => _lime;
  Color get onHighlight => _nearBlack;

  static const light = AppColors._(
    background: _white,
    soft: Color(0xFFF0F4F1),
    ink: _nearBlack,
    muted: Color(0xFF55616D),
    line: Color(0xFFDCE2E0),
    action: _green,
    onAction: _white,
    accent: _green,
    warning: Color(0xFFB93C17),
    inverse: _white,
    onInverse: _nearBlack,
    notice: _nearBlack,
    onNotice: _white,
    noticeAction: _lime,
  );

  static const dark = AppColors._(
    background: Color(0xFF161C22),
    soft: Color(0xFF232C35),
    ink: Color(0xFFF2F5F3),
    muted: Color(0xFFB4BFC9),
    line: Color(0xFF36424E),
    action: _lime,
    onAction: Color(0xFF161C22),
    accent: _lime,
    warning: Color(0xFFFF9A7A),
    inverse: Color(0xFF161C22),
    onInverse: Color(0xFFF2F5F3),
    notice: Color(0xFFF2F5F3),
    onNotice: _nearBlack,
    noticeAction: _green,
  );

  /// The green page of the rest timer (2.3) in the light look. The dark look
  /// has no green page.
  /// [line] is the part of the ring that is over, [accent] what is left.
  static const timer = AppColors._(
    background: _green,
    soft: Color(0xFF155C3B),
    ink: _white,
    muted: _white,
    line: Color(0xFF155C3B),
    action: _lime,
    onAction: _nearBlack,
    accent: _lime,
    warning: _white,
    inverse: _white,
    onInverse: _nearBlack,
    notice: _nearBlack,
    onNotice: _white,
    noticeAction: _lime,
  );

  /// The same colours for what stands on a box in the colour of the main
  /// button, such as the next workout on the home screen.
  AppColors get onStrongBox => AppColors._(
    background: action,
    soft: soft,
    ink: onAction,
    muted: onAction,
    line: onAction,
    action: inverse,
    onAction: onInverse,
    accent: onAction,
    warning: onAction,
    inverse: inverse,
    onInverse: onInverse,
    notice: notice,
    onNotice: onNotice,
    noticeAction: noticeAction,
  );

  @override
  AppColors copyWith() => this;

  /// Looks are switched at once, never blended.
  @override
  AppColors lerp(AppColors? other, double t) => t < 0.5 ? this : other ?? this;
}

/// Distances and corner sizes of the pictures.
abstract final class AppSizes {
  /// Between the edge of the phone and the content.
  static const page = 20.0;

  /// Between two parts of a page, unless a page needs less.
  static const gap = 14.0;

  /// The smallest thing a finger has to hit.
  static const touch = 48.0;

  static const icon = 26.0;
  static const boxRadius = 18.0;
  static const buttonRadius = 16.0;
  static const fieldRadius = 14.0;
  static const border = 2.0;
}

/// The text styles by what they are for. All sizes are for the normal text
/// size of the phone and grow with it.
class AppText {
  const AppText._(this._colors);

  final AppColors _colors;

  static const _family = 'IBM Plex Sans';

  TextStyle _style(double size, FontWeight weight, [Color? color]) => TextStyle(
    fontFamily: _family,
    fontSize: size,
    fontWeight: weight,
    // Otherwise Flutter spreads the letters of small text.
    letterSpacing: 0,
    height: size < 24 ? 1.3 : 1.12,
    leadingDistribution: TextLeadingDistribution.even,
    color: color ?? _colors.ink,
  );

  TextStyle _heading(double size) =>
      _style(size, FontWeight.w700).copyWith(height: 1.14, letterSpacing: -0.3);

  /// "Train", "Muscles": the pages behind the four tabs.
  TextStyle get tabTitle => _heading(30);

  /// Every page with a way back.
  TextStyle get pageTitle => _heading(24);

  /// The first sentence a new user reads (1.1).
  TextStyle get welcome => _heading(38);

  /// A sentence that opens a page.
  TextStyle get headline => _heading(28);

  /// The name of the next workout.
  TextStyle get hero => _style(46, FontWeight.w700);

  /// The number between minus and plus.
  TextStyle get number => _style(58, FontWeight.w700);

  /// The time that is left of a rest, inside its ring.
  TextStyle get countdown => _style(
    86,
    FontWeight.w700,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  TextStyle get unit => _style(20, FontWeight.w500, _colors.muted);

  /// "100 kg × 8" above a chart.
  TextStyle get result => _style(34, FontWeight.w700);

  /// How many sets count as muscle building.
  TextStyle get setCount => _style(22, FontWeight.w700);

  /// The first line in a box.
  TextStyle get boxTitle => _style(19, FontWeight.w700);

  /// A line above a group of rows.
  TextStyle get sectionTitle => _style(17, FontWeight.w700);

  TextStyle get rowTitle => _style(17, FontWeight.w600);

  /// A row in a short list of choices, such as the languages.
  TextStyle get choice => _style(20, FontWeight.w600);

  TextStyle get lead => _style(18, FontWeight.w400, _colors.muted);
  TextStyle get body => _style(16, FontWeight.w400);
  TextStyle get bodyMuted => _style(16, FontWeight.w400, _colors.muted);

  /// The line below a title.
  TextStyle get sub => _style(15, FontWeight.w400, _colors.muted);

  /// What stands at the right end of a row.
  TextStyle get value => _style(15, FontWeight.w500, _colors.muted);

  /// Above a field, on a chip.
  TextStyle get label => _style(16, FontWeight.w600);

  /// The smallest text there is.
  TextStyle get small => _style(14, FontWeight.w600, _colors.muted);

  /// Numbers and days along a chart.
  TextStyle get axis => _style(13, FontWeight.w400, _colors.muted);

  TextStyle get field => _style(18, FontWeight.w400);
  TextStyle get button => _style(18, FontWeight.w600);
  TextStyle get buttonQuiet => _style(16, FontWeight.w600);
  TextStyle get buttonLarge => _style(20, FontWeight.w600);
  TextStyle get buttonHuge => _style(23, FontWeight.w700);
  TextStyle get tab => _style(14, FontWeight.w500, _colors.muted);
  TextStyle get tabChosen => _style(14, FontWeight.w700, _colors.accent);
}

extension AppStyle on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  AppText get text => AppText._(colors);
}

abstract final class AppTheme {
  static final light = _build(Brightness.light, AppColors.light);
  static final dark = _build(Brightness.dark, AppColors.dark);

  /// For the rest timer in the light look only.
  static final timer = _build(Brightness.dark, AppColors.timer);

  /// For the content of a box in the colour of the main button.
  static ThemeData onStrongBox(BuildContext context) =>
      _build(Theme.of(context).brightness, context.colors.onStrongBox);

  /// The clock and battery of the phone in a colour that can be read.
  static SystemUiOverlayStyle phoneBars(BuildContext context) {
    final icons = Theme.of(context).brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: context.colors.background.withValues(alpha: 0),
      statusBarIconBrightness: icons,
      systemNavigationBarIconBrightness: icons,
    );
  }

  /// Flutter's own parts (text selection, dialogs, the ripple on a button)
  /// take their colours from the scheme.
  static ThemeData _build(Brightness brightness, AppColors colors) {
    final text = AppText._(colors);
    return ThemeData(
      brightness: brightness,
      fontFamily: AppText._family,
      scaffoldBackgroundColor: colors.background,
      extensions: [colors],
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: _green,
            brightness: brightness,
          ).copyWith(
            primary: colors.action,
            onPrimary: colors.onAction,
            secondary: colors.accent,
            onSecondary: colors.onAction,
            error: colors.warning,
            onError: colors.background,
            surface: colors.background,
            onSurface: colors.ink,
            onSurfaceVariant: colors.muted,
            outline: colors.line,
            outlineVariant: colors.line,
          ),
      textTheme: TextTheme(
        bodyLarge: text.field,
        bodyMedium: text.body,
        bodySmall: text.sub,
        titleLarge: text.pageTitle,
        titleMedium: text.rowTitle,
        labelLarge: text.button,
      ),
      dividerTheme: DividerThemeData(
        color: colors.line,
        space: 1,
        thickness: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.boxRadius),
          // The dark page below is hardly darker than the box.
          side: BorderSide(color: colors.line),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.background,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: colors.line),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        backgroundColor: colors.notice,
        contentTextStyle: text.body.copyWith(color: colors.onNotice),
        actionTextColor: colors.noticeAction,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.fieldRadius),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.accent,
        selectionHandleColor: colors.accent,
        selectionColor: colors.accent.withValues(alpha: 0.3),
      ),
    );
  }
}
