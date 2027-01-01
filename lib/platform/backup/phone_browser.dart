// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';

/// Opens a page in the browser of the phone. The other half is
/// `PhoneBrowser.kt`.
class PhoneBrowser {
  const PhoneBrowser();

  static const _channel = MethodChannel('jolokilo/browser');

  /// False if [page] is not https or nothing on the phone opens it. Never
  /// throws.
  Future<bool> open(Uri page) async {
    if (!page.isScheme('https') || page.host.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>('open', {'page': '$page'}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
