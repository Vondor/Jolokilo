// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';

/// The version of the installed app, as Android knows it. The other half is
/// `AppVersion.kt`.
class AppVersion {
  const AppVersion();

  static const _channel = MethodChannel('jolokilo/version');

  /// The name exactly as it was built, such as `0.261230.21`, or null if
  /// Android does not say.
  Future<String?> name() async {
    try {
      final name = await _channel.invokeMethod<String>('name');
      return name == null || name.trim().isEmpty ? null : name;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
