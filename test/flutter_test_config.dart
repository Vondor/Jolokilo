// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file: gives the tests the real font, so that
/// pictures and widths are those of the app.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final families = jsonDecode(await rootBundle.loadString('FontManifest.json'));
  for (final family in families as List<dynamic>) {
    final {'family': String name, 'fonts': List<dynamic> fonts} =
        family as Map<String, dynamic>;
    final loader = FontLoader(name);
    for (final font in fonts) {
      loader.addFont(
        rootBundle.load((font as Map<String, dynamic>)['asset'] as String),
      );
    }
    await loader.load();
  }
  await testMain();
}
