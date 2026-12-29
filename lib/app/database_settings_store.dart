// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../data/database.dart';
import 'settings.dart';

/// Keeps the settings in the database, beside the training.
class DatabaseSettingsStore implements SettingsStore {
  const DatabaseSettingsStore(this._database);

  final JolokiloDatabase _database;

  @override
  Future<String?> read(String name) async =>
      switch (await _database.read.setting(name)) {
        final String value => value,
        // Not written by this class, so nothing it could understand.
        _ => null,
      };

  @override
  Future<void> write(String name, String value) =>
      _database.write((writer) => writer.setSetting(name, value));
}
