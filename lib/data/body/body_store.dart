// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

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

  /// The newest first; of two at the same time, the one that was added last.
  Future<List<Measurement>> entries(BodyMeasure measure) =>
      _entries(measure, null);

  Future<Measurement?> newest(BodyMeasure measure) async =>
      (await _entries(measure, 1)).firstOrNull;

  Future<List<Measurement>> _entries(BodyMeasure measure, int? limit) =>
      _database.read.all(
        Measurements.table,
        where: [Measurements.bodyPartId(measure.id)],
        orderBy: 'measured_utc_ms DESC, rowid DESC',
        limit: limit,
      );

  /// The entry, or null if it is in the bin or gone.
  Future<Measurement?> read(String id) async {
    final entry = await _database.read.one(Measurements.table, id);
    return entry?.deletion == null ? entry : null;
  }

  /// Stores a body weight and returns its id.
  Future<String> addWeight(int grams, {required Moment when}) async {
    const measure = BodyMeasure.weight;
    final entry = Measurement(
      id: newId(),
      bodyPartId: measure.id,
      value: _checked(grams),
      when: when,
    );
    await _database.write((writer) async {
      // Here and not at the start of the app: so it is there whatever database
      // is open, also one that was brought back from before the first entry.
      // Two at once can't happen, one write waits for the other.
      if (await writer.one(BodyParts.table, measure.id) == null) {
        await writer.add(BodyParts.table, measure.part);
      }
      await writer.add(Measurements.table, entry);
    });
    return entry.id;
  }

  /// Corrects a body weight. False if it is in the bin or gone.
  Future<bool> changeWeight(String id, int grams, {required Moment when}) =>
      _database.write((writer) async {
        final entry = await writer.one(Measurements.table, id);
        if (entry == null || entry.deletion != null) return false;
        await writer.change(Measurements.table, id, [
          Measurements.measured(_checked(grams)),
          Measurements.when(when),
        ]);
        return true;
      });

  Future<void> remove(String id) => _delete(id, Deletion(_now().utc));

  /// The undo of [remove].
  Future<void> restore(String id) => _delete(id, null);

  Future<void> _delete(String id, Deletion? deletion) =>
      _database.write((writer) async {
        if (await writer.one(Measurements.table, id) == null) return;
        await writer.change(Measurements.table, id, [
          Measurements.deletion(deletion),
        ]);
      });

  static int _checked(int grams) => isBodyWeight(grams)
      ? grams
      : throw ArgumentError.value(grams, 'grams', 'No body weight');
}
