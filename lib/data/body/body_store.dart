// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/body/body_history.dart';
import '../../domain/body/body_measure.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../database.dart';
import '../new_id.dart';
import '../tables.dart';

/// What the user measured. Nothing here erases anything: what is deleted goes
/// to the bin.
final class BodyStore {
  const BodyStore(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// Every body part of which something was measured, the app's own first.
  Future<List<BodyHistory>> histories() =>
      _database.readTogether((reader) async {
        final entries = <String, List<Measurement>>{};
        for (final it in await reader.all(
          Measurements.table,
          orderBy: _newestFirst,
        )) {
          (entries[it.bodyPartId] ??= []).add(it);
        }
        return [
          for (final part in await _parts(reader))
            if (entries[part.id] case final its?) BodyHistory(part, its),
        ];
      });

  /// One body part with its measurements, or null if there is no such one.
  Future<BodyHistory?> history(String partId) =>
      _database.readTogether((reader) async {
        final part = await reader.one(BodyParts.table, partId);
        return part == null
            ? null
            : BodyHistory(part, await _entries(reader, partId));
      });

  /// Those the user added, also if all their measurements are in the bin.
  Future<List<BodyPart>> ownParts() async => [
    for (final it in await _parts(_database.read))
      if (it.ownName != null) it,
  ];

  static Future<List<BodyPart>> _parts(Reader reader) => reader.all(
    BodyParts.table,
    // The app never puts one there, and what was measured has to be seen.
    bin: Bin.included,
    orderBy: 'own_name IS NOT NULL, position, rowid',
  );

  /// Of two at the same time, the one that was added last comes first.
  static const _newestFirst = 'measured_utc_ms DESC, rowid DESC';

  /// The newest first.
  Future<List<Measurement>> entries(BodyMeasure measure) =>
      _entries(_database.read, measure.id);

  static Future<List<Measurement>> _entries(Reader reader, String partId) =>
      reader.all(
        Measurements.table,
        where: [Measurements.bodyPartId(partId)],
        orderBy: _newestFirst,
      );

  /// The entry with its body part, or null if it is in the bin or gone.
  Future<(BodyPart, Measurement)?> read(String id) async {
    final entry = await _database.read.one(Measurements.table, id);
    if (entry == null || entry.deletion != null) return null;
    final part = await _database.read.one(BodyParts.table, entry.bodyPartId);
    return (part!, entry);
  }

  /// Stores what was measured at one time, all of it or nothing, and returns
  /// the ids.
  Future<List<String>> add(
    List<(BodyPart, int)> values, {
    required Moment when,
  }) async {
    final entries = [
      for (final (part, value) in values)
        Measurement(
          id: newId(),
          bodyPartId: part.id,
          value: _checked(part, value),
          when: when,
        ),
    ];
    await _database.write((writer) async {
      for (final (i, (part, _)) in values.indexed) {
        // Here and not at the start of the app: so it is there whatever
        // database is open, also one that was brought back from before the
        // first entry. Two at once can't happen, one write waits for the other.
        if (await writer.one(BodyParts.table, part.id) == null) {
          await writer.add(BodyParts.table, part);
        }
        await writer.add(Measurements.table, entries[i]);
      }
    });
    return [for (final it in entries) it.id];
  }

  /// Stores a body weight and returns its id.
  Future<String> addWeight(int grams, {required Moment when}) async =>
      (await add([(BodyMeasure.weight.part, grams)], when: when)).single;

  /// Corrects an entry. False if it is in the bin or gone.
  Future<bool> change(String id, int value, {required Moment when}) =>
      _database.write((writer) async {
        final entry = await writer.one(Measurements.table, id);
        if (entry == null || entry.deletion != null) return false;
        final part = await writer.one(BodyParts.table, entry.bodyPartId);
        await writer.change(Measurements.table, id, [
          Measurements.measured(_checked(part!, value)),
          Measurements.when(when),
        ]);
        return true;
      });

  Future<void> remove(List<String> ids) => _delete(ids, Deletion(_now().utc));

  /// The undo of [remove].
  Future<void> restore(List<String> ids) => _delete(ids, null);

  Future<void> _delete(List<String> ids, Deletion? deletion) =>
      _database.write((writer) async {
        for (final id in ids) {
          if (await writer.one(Measurements.table, id) == null) continue;
          await writer.change(Measurements.table, id, [
            Measurements.deletion(deletion),
          ]);
        }
      });

  static int _checked(BodyPart part, int value) => part.believes(value)
      ? value
      : throw ArgumentError.value(value, part.id, 'Not to be believed');
}
