// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The colour Android paints before Flutter draws its first picture.
Color _launchColour(String folder) {
  final xml = File('android/app/src/main/res/$folder/colors.xml')
      .readAsStringSync();
  final hex = RegExp('<color name="app_background">#([0-9A-F]{6})</color>')
      .firstMatch(xml)!
      .group(1)!;
  return Color(int.parse('FF$hex', radix: 16));
}

void main() {
  test('Android opens the app in the colour of the light theme', () {
    expect(_launchColour('values'), AppTheme.light.scaffoldBackgroundColor);
  });

  test('Android opens the app in the colour of the dark theme', () {
    expect(
      _launchColour('values-night'),
      AppTheme.dark.scaffoldBackgroundColor,
    );
  });
}
