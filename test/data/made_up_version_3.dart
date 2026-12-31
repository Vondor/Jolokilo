// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/layout_v1.dart';
import 'package:jolokilo/data/layout_v2.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A version 3 that never existed. It rebuilds a table other tables point to
/// and fills a new column, the two hardest things a migration does.
Future<void> makeUpVersion3(Transaction transaction) async {
  await transaction.execute('''
CREATE TABLE new_folder (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,
  position INTEGER NOT NULL,
  is_current INTEGER NOT NULL,
  deleted_utc_ms INTEGER,
  deleted_with TEXT,
  colour TEXT NOT NULL
)''');
  await transaction.execute(
    'INSERT INTO new_folder SELECT id, name, position, is_current, '
    "deleted_utc_ms, deleted_with, 'green' FROM folder",
  );
  await transaction.execute('DROP TABLE folder');
  await transaction.execute('ALTER TABLE new_folder RENAME TO folder');
  await transaction.execute(
    'CREATE UNIQUE INDEX folder_only_one_current ON folder (is_current) '
    'WHERE is_current = 1',
  );
  await transaction.execute('ALTER TABLE plan ADD COLUMN exercises INTEGER');
  await transaction.execute(
    'UPDATE plan SET exercises = '
    '(SELECT count(*) FROM plan_exercise WHERE plan_id = plan.id)',
  );
}

/// What an app of version 1 knew.
const version1 = Layout([createVersion1]);

const version3 = Layout([createVersion1, updateToVersion2, makeUpVersion3]);
