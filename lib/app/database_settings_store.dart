// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../data/database.dart';
import 'settings.dart';

/// Keeps the settings in the database, beside the training.
class DatabaseSettingsStore implements SettingsStore {
  const DatabaseSettingsStore(this._database);

  final JolokiloDatabase _database;

  @override
  Future<String?> read(String name) async {
    try {
      final value = await _database.read.setting(name);
      // Anything else was not written by this class.
      return value is String ? value : null;
    } on FormatException {
      // Not even JSON: as if it was never changed, rather than no app at all.
      return null;
    }
  }

  @override
  Future<void> write(String name, String value) =>
      _database.write((writer) => writer.setSetting(name, value));
}
