// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// The only place that names colours (D-023). For now just enough for a light
/// and a dark start screen; the full theme follows with M2.3.
abstract final class AppTheme {
  static const _green = Color(0xFF1F7A50);

  /// The same two values are in `res/values/colors.xml` and
  /// `res/values-night/colors.xml`, for the moment Android opens the app.
  static const _lightBackground = Color(0xFFFFFFFF);
  static const _darkBackground = Color(0xFF1A2028);

  static final light = _build(Brightness.light, _lightBackground);
  static final dark = _build(Brightness.dark, _darkBackground);

  static ThemeData _build(Brightness brightness, Color background) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: _green,
      brightness: brightness,
      surface: background,
    ),
  );
}
