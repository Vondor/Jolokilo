// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/bin/bin_store.dart';
import 'package:jolokilo/data/body/body_store.dart';
import 'package:jolokilo/data/database.dart';
import 'package:jolokilo/data/exercises/exercise_list.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/bin/bin_content.dart';
import 'package:jolokilo/domain/body/body_measure.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';

import '../../workouts/support.dart';
import '../support.dart';

const weight = BodyMeasure.weight;

void main() {
  late Directory folder;
  late JolokiloDatabase database;
  late BodyStore store;
  final clock = Clock(berlin('2026-12-29T18:42:00'));

  Future<void> open() async {
    database = await openerFor(folder).open();
    store = BodyStore(database, now: clock.call);
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('jolokilo');
    clock.now = berlin('2026-12-29T18:42:00');
    await open();
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<List<int>> grams() async => [
    for (final it in await store.entries(weight)) it.value,
  ];

  test('the newest first, and two on one day', () async {
    expect((await store.entries(weight)).firstOrNull, isNull);
    final noon = measuredOn('2026-12-24', now: clock.now);
    await store.addWeight(80900, when: clock.now);
    await store.addWeight(84200, when: noon);
    await store.addWeight(84100, when: noon);
    await store.addWeight(81000, when: berlin('2026-12-29T06:00:00'));
    expect(await grams(), [80900, 81000, 84100, 84200]);
    expect((await store.entries(weight)).first.value, 80900);
    expect((await store.entries(weight)).first.when, clock.now);
  });

  test('the body part is made with the first entry, once', () async {
    expect(await database.read.all(BodyParts.table), isEmpty);
    // At the same time, also from another part of the app.
    final beside = await openerFor(folder).openBeside();
    await Future.wait([
      for (var i = 0; i < 5; i++) ...[
        store.addWeight(80000 + i, when: clock.now),
        BodyStore(beside).addWeight(90000 + i, when: clock.now),
      ],
    ]);
    await beside.close();
    final part = (await database.read.all(BodyParts.table)).single;
    expect((part.id, part.unit, part.position), ('weight', BodyUnit.grams, 0));
    expect(part.ownName, isNull);
    expect(await grams(), hasLength(10));
  });

  test('also after going back to a database from before it', () async {
    final file = File('${folder.path}/jolokilo.db');
    await database.close();
    final older = file.readAsBytesSync();
    await open();
    await store.addWeight(80900, when: clock.now);
    await database.close();
    file.writeAsBytesSync(older);
    await open();
    expect(await database.read.all(BodyParts.table), isEmpty);
    expect(await grams(), isEmpty);
    await store.addWeight(80400, when: clock.now);
    await store.addWeight(80300, when: clock.now);
    expect(await database.read.all(BodyParts.table), hasLength(1));
    expect(await grams(), [80300, 80400]);
  });

  test('a correction changes this entry only', () async {
    final id = await store.addWeight(80900, when: clock.now);
    await store.addWeight(81500, when: berlin('2026-12-28T06:00:00'));
    final other = measuredOn('2026-12-20', now: clock.now);
    expect(await store.change(id, 80400, when: other), isTrue);
    expect(await grams(), [81500, 80400]);
    expect((await store.read(id))!.$2.when, other);
    await store.remove([id]);
    expect(await store.change(id, 70000, when: other), isFalse);
    expect(await store.change('nobody', 70000, when: other), isFalse);
    expect(await store.read(id), isNull);
  });

  test('nothing outside the limits is ever stored', () async {
    final id = await store.addWeight(80900, when: clock.now);
    for (final wrong in [0, 19999, 500001]) {
      expect(
        () => store.addWeight(wrong, when: clock.now),
        throwsArgumentError,
      );
      await expectLater(
        store.change(id, wrong, when: clock.now),
        throwsArgumentError,
      );
    }
    expect(await grams(), [80900]);
  });

  const thigh = BodyPart(
    id: 'random',
    ownName: 'Thigh',
    unit: BodyUnit.millimetres,
    position: 5,
  );
  final waist = BodyMeasure.waist.part;

  test('several at one time, all or nothing', () async {
    final noon = measuredOn('2026-12-24', now: clock.now);
    await store.add([(waist, 880)], when: noon);
    final ids = await store.add([
      (weight.part, 80900),
      (BodyMeasure.bodyFat.part, 1750),
      (thigh, 555),
      (waist, 860),
    ], when: clock.now);
    Future<List<String>> all() async => [
      for (final it in await store.histories())
        '${it.part.id} ${[for (final entry in it.entries) entry.value]}',
    ];
    final after = [
      'weight [80900]',
      'body_fat [1750]',
      'waist [860, 880]',
      'random [555]',
    ];
    // Only what was measured has a row, the user's own ones last.
    expect(await all(), after);
    expect((await store.history('random'))!.part.ownName, 'Thigh');
    expect(await store.history('upper_arm'), isNull);
    await expectLater(
      store.add([(waist, 850), (weight.part, 1)], when: clock.now),
      throwsArgumentError,
    );
    expect(await all(), after);
    await store.remove(ids);
    expect(await all(), ['waist [880]']);
    await store.restore(ids);
    expect(await all(), after);
  });

  test('an own body part goes for good with its last measurement', () async {
    final bin = BinStore(database, now: clock.call);
    final (first, last) = (
      (await store.add([(thigh, 555), (waist, 860)], when: clock.now)).first,
      (await store.add([(thigh, 560)], when: clock.now)).single,
    );
    Future<Set<String>> parts() async => {
      for (final it in await database.read.all(BodyParts.table)) it.id,
    };
    await store.remove([first]);
    final thing = (await bin.read()).things.single as BinMeasurement;
    expect((thing.part.ownName, thing.entry.value), ('Thigh', 555));
    await bin.empty(await bin.read());
    expect(await parts(), {'random', 'waist'});
    await store.remove([last]);
    expect((await store.ownParts()).single.ownName, 'Thigh');
    await bin.empty(await bin.read());
    expect(await parts(), {'waist'});
    expect(await store.ownParts(), isEmpty);
  });

  test('bin: undo, back, and gone after four weeks', () async {
    final bin = BinStore(database, now: clock.call);
    final id = await store.addWeight(80900, when: clock.now);
    final kept = await store.addWeight(81000, when: clock.now);
    final before = await store.read(id);
    await store.remove([id]);
    expect(await grams(), [81000]);
    await store.restore([id]);
    expect((await store.read(id))!.$2.value, before!.$2.value);
    expect((await store.read(id))!.$2.when, before.$2.when);

    await store.remove([id]);
    final thing = (await bin.read()).things.single;
    expect(thing.key, 'measurement $id');
    final back = (await bin.bringBack(thing))!;
    expect(await grams(), hasLength(2));
    await back.undo();
    expect(await grams(), [81000]);

    for (var day = 0; day < 27; day++) {
      clock.forward(days: 1);
      await bin.look();
    }
    expect((await bin.read()).things.single.daysLeft, 1);
    clock.forward(days: 1);
    await bin.look();
    expect((await bin.read()).things, isEmpty);
    expect(await database.read.one(Measurements.table, id), isNull);
    expect(await database.read.one(Measurements.table, kept), isNotNull);
    expect(await database.read.all(BodyParts.table), hasLength(1));
  });

  test('"Save as a file" has them, and the deleted ones apart', () async {
    await store.addWeight(80950, when: clock.now);
    final gone = await store.addWeight(
      84200,
      when: berlin('2026-07-01T08:00:00'),
    );
    await store.remove([gone]);
    final file = File('${folder.path}/export.json');
    final counts = await writeExport(
      database,
      file: file,
      exercises: ExerciseList.parse(
        File(ExerciseList.asset).readAsStringSync(),
      ),
      language: 'de',
      now: DateTime(2026, 12, 29, 19),
    );
    final export = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    expect(counts.measurements, 1);
    expect(
      (export['measurements']! as List).single,
      allOf(
        containsPair('body_part_id', 'weight'),
        containsPair('value_g', 80950),
        containsPair('measured_at', '2026-12-29T19:42:00.000+01:00'),
      ),
    );
    expect(
      (export['body_parts']! as List).single,
      allOf(containsPair('id', 'weight'), containsPair('unit', 'g')),
    );
    final bin = export['bin']! as Map<String, Object?>;
    expect(bin['body_parts'], isEmpty);
    expect(
      (bin['measurements']! as List).single,
      allOf(containsPair('id', gone), containsPair('value_g', 84200)),
    );
  });
}
