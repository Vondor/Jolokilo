// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:sqflite/sqlite_api.dart';

import 'layout_v1.dart';
import 'layout_v2.dart';

/// One step of the layout: changes a database of the version before it. It
/// runs inside a transaction, with foreign keys switched off, so a table can
/// be rebuilt; afterwards every foreign key is checked.
typedef Migration = Future<void> Function(Transaction transaction);

/// Every version of the database layout, in order. The first migration makes
/// version 1 out of an empty file, the next one version 2 out of version 1.
///
/// A migration that was in a build a person used is never changed again. A
/// change of the layout is a new one at the end, with a test that upgrades a
/// filled database of every earlier version.
final class Layout {
  const Layout(this.migrations);

  final List<Migration> migrations;

  int get version => migrations.length;
}

/// The layout of this app. Described in `docs/DATA_FORMAT.md`.
const jolokiloLayout = Layout([createVersion1, updateToVersion2]);

/// `JOLO`, written into the file so that no other database is taken for ours.
const jolokiloApplicationId = 0x4A4F4C4F;
