// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/database_settings_store.dart';
import 'package:jolokilo/app/settings.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/database_files.dart';
import 'package:jolokilo/data/database_problem.dart';
import 'package:jolokilo/data/layout.dart';
import 'package:jolokilo/data/layout_v1.dart';
import 'package:jolokilo/data/layout_v2.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'backup/support.dart';
import 'made_up_version_3.dart';
import 'support.dart';

/// Whatever stored state comes back, AI is off until the user turns it on
/// again (D-055).
void main() {
  late Directory folder;
  late MemoryPlace place;
  late String older;

  /// A database with AI on, and everything allowed.
  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    place = MemoryPlace();
    final database = await openerFor(folder).open();
    await fill(database);
    await finishWorkout(database);
    await (await AppSettings.load(DatabaseSettingsStore(database)))
        .setAi({...AiPart.values});
    older = await training(database);
    expect(older, contains('on,plans,workouts,body'));
    await database.close();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<R> using<R>(
    Future<R> Function(JolokiloDatabase database, Backups backups) action, {
    Layout layout = jolokiloLayout,
  }) async {
    final database = await openerFor(folder, layout: layout).open();
    try {
      return await action(
        database,
        backupsOf(folder, database, layout: layout),
      );
    } finally {
      await database.close();
    }
  }

  Future<void> setAi(Set<AiPart>? sees, {Layout layout = jolokiloLayout}) =>
      using((database, _) async {
        final settings = await AppSettings.load(
          DatabaseSettingsStore(database),
        );
        await settings.setAi(sees);
      }, layout: layout);

  /// Off, and nothing else of what came back is different.
  Future<void> expectOff({Layout layout = jolokiloLayout}) => using((
    database,
    _,
  ) async {
    final settings = await AppSettings.load(DatabaseSettingsStore(database));
    expect(settings.aiOn, isFalse);
    expect(settings.aiSees, isEmpty);
    expect(await database.read.setting('ai'), isNull);
    // The made-up version 3 has more columns.
    if (layout != jolokiloLayout) return;
    String without(String text) =>
        text.split('\n').where((it) => !it.contains('key: ai,')).join('\n');
    expect(await training(database), without(older));
  }, layout: layout);

  Future<void> backUp() => using((_, backups) async {
    final run = await backups.backUp(place, placeName: 'folder');
    expect(run.failure, isNull, reason: '$problems');
  });

  File fileOf(Directory folder) => openerFor(folder).files.database;
  void damage() => fileOf(folder).writeAsBytesSync(List.filled(20000, 0x58));

  for (final loss in ['missing', 'version 0', 'damaged']) {
    for (final from in ['an update', 'a backup that was cut off']) {
      test(
        'the copy from $from, instead of a database that is $loss',
        () async {
          if (from == 'an update') {
            await (await openerFor(folder, layout: version3).open()).close();
            await setAi(null, layout: version3);
          } else {
            final files = openerFor(folder).files;
            files.database.copySync(files.beforeBackup.path);
          }
          final file = fileOf(folder);
          switch (loss) {
            case 'missing':
              file.deleteSync();
            case 'version 0':
              file.writeAsBytesSync([]);
            case _:
              damage();
          }
          final opener = openerFor(folder, layout: version3);
          await opener.takeNewestCopy(insteadOfDamaged: loss == 'damaged');
          await expectOff(layout: version3);
        },
      );
    }
  }

  for (final here in [
    null,
    {AiPart.plans},
    {...AiPart.values},
  ]) {
    test('a backup and the way back, on a phone with $here', () async {
      await backUp();
      await setAi(here);
      await using((_, backups) async {
        await backups.restore(
          await backups.prepare(place, place.files.keys.single),
        );
      });
      await expectOff();
      await using((_, backups) async {
        final before = (await backups.earlierStates()).single;
        await backups.restore(await backups.prepareEarlier(before));
      });
      await expectOff();
    });
  }

  for (final loss in ['damaged', 'missing', 'can be read after all']) {
    test('a backup from the rescue page, the database is $loss', () async {
      await backUp();
      if (loss == 'damaged') damage();
      if (loss == 'missing') fileOf(folder).deleteSync();
      final rescue = Backups(
        factory: databaseFactoryFfi,
        folder: folder.path,
        database: null,
      );
      await rescue.restore(
        await rescue.prepare(place, place.files.keys.single),
      );
      await expectOff();
    });
  }

  test(
    'an exchange that was cut off and is finished at the next start',
    () async {
      final opener = openerFor(folder);
      await opener.files.makeCopy(2);
      damage();
      // The damaged one can't be set aside: as if the phone went off there.
      final inTheWay = File(opener.files.damaged.path)..writeAsStringSync('');
      await expectLater(
        opener.takeNewestCopy(insteadOfDamaged: true),
        throwsA(isA<DatabaseProblem>()),
      );
      expect(opener.files.isPuttingBack, isTrue);
      inTheWay.deleteSync();
      await expectOff();
    },
  );

  test(
    'an update that failed is no return: the choice of just now stays',
    () async {
      await setAi({AiPart.plans});
      final bytes = fileOf(folder).readAsBytesSync();
      final broken = Layout([
        createVersion1,
        updateToVersion2,
        (_) async => throw Exception('no'),
      ]);
      await expectLater(
        openerFor(folder, layout: broken).open(),
        throwsA(isA<DatabaseProblem>()),
      );
      expect(fileOf(folder).readAsBytesSync(), bytes);
    },
  );

  test(
    'a stored choice that is not even JSON means off, and the app opens',
    () {
      return using((database, _) async {
        await database.write(
          (it) => it.run(
            "UPDATE setting SET value_json = 'on,plans' WHERE key = 'ai'",
          ),
        );
        final settings = await AppSettings.load(
          DatabaseSettingsStore(database),
        );
        expect(settings.aiOn, isFalse);
      });
    },
  );

  test('there is no way around it', () async {
    // Files that nobody tells anything can't be put back.
    final copy = File('${folder.path}/copy')..writeAsStringSync('x');
    await expectLater(
      DatabaseFiles(folder.path).putBack(copy),
      throwsStateError,
    );
    expect(copy.existsSync(), isTrue);
    // And the one exception is for the update alone.
    final uses = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final _ in RegExp(
            r'\.undoUpdate\(',
          ).allMatches(file.readAsStringSync()))
            file.path,
    ];
    expect(uses, ['lib/data/database_opener.dart']);
  });
}
