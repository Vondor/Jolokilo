// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/cardio/cardio_activity.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../database.dart';
import '../new_id.dart';
import '../tables.dart';

/// Cardio: one simple entry with activity, time and distance (2.8). Nothing
/// here erases anything: what is deleted goes to the bin.
final class CardioStore {
  const CardioStore(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// The newest entry of each activity, the newest of all first.
  Future<Map<CardioActivity, CardioEntry>> newest() async {
    final entries = [
      for (final row in await _database.read.sql(
        'SELECT *, max(done_utc_ms) AS newest FROM cardio_entry '
        'WHERE deleted_utc_ms IS NULL GROUP BY activity ORDER BY newest DESC',
      ))
        CardioEntries.table.recordOf(row),
    ];
    final newest = <CardioActivity, CardioEntry>{};
    for (final it in entries) {
      newest.putIfAbsent(CardioActivity.of(it.activity), () => it);
    }
    return newest;
  }

  /// The entry, or null if it is in the bin or gone.
  Future<CardioEntry?> read(String id) async {
    final entry = await _database.read.one(CardioEntries.table, id);
    return entry?.deletion == null ? entry : null;
  }

  /// Stores an entry for now and returns its id.
  Future<String> add({
    required CardioActivity activity,
    required int seconds,
    int? metres,
  }) async {
    final entry = CardioEntry(
      id: newId(),
      activity: activity.stored,
      when: _now(),
      durationSeconds: _checked(seconds),
      distanceMetres: _known(metres),
    );
    await _database.write((writer) => writer.add(CardioEntries.table, entry));
    return entry.id;
  }

  /// Corrects an entry; its day stays. False if it is in the bin or gone.
  Future<bool> change(
    String id, {
    required String activity,
    required int seconds,
    int? metres,
  }) => _database.write((writer) async {
    final entry = await writer.one(CardioEntries.table, id);
    if (entry == null || entry.deletion != null) return false;
    await writer.change(CardioEntries.table, id, [
      CardioEntries.activity(activity),
      CardioEntries.durationSeconds(_checked(seconds)),
      CardioEntries.distanceMetres(_known(metres)),
    ]);
    return true;
  });

  Future<void> remove(String id) => _delete(id, Deletion(_now().utc));

  /// The undo of [remove].
  Future<void> restore(String id) => _delete(id, null);

  Future<void> _delete(String id, Deletion? deletion) =>
      _database.write((writer) async {
        if (await writer.one(CardioEntries.table, id) == null) return;
        await writer.change(CardioEntries.table, id, [
          CardioEntries.deletion(deletion),
        ]);
      });

  static int _checked(int seconds) => seconds > 0
      ? seconds
      : throw ArgumentError.value(seconds, 'seconds', 'Cardio needs a time');

  /// No distance and "0 km" are the same: not known.
  static int? _known(int? metres) => metres == 0 ? null : metres;
}
