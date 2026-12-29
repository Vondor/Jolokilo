// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../domain/model/choices.dart';
import '../domain/model/moment.dart';
import '../domain/model/records.dart';

/// Values by column name, as SQLite stores them.
typedef Columns = Map<String, Object?>;

/// Several values as one; no column may come twice.
Columns mergeColumns(List<Columns> parts) {
  final merged = <String, Object?>{};
  for (final part in parts) {
    for (final MapEntry(:key, :value) in part.entries) {
      if (merged.containsKey(key)) {
        throw ArgumentError('The column $key is given twice');
      }
      merged[key] = value;
    }
  }
  return merged;
}

/// One value of a record and the column or columns that hold it. Calling it
/// gives the columns to write: `Folders.name('Legs')`. Its type keeps a
/// number with a decimal point or a wrong kind of value out.
final class Field<V> {
  const Field(this.column);
  final String column;
  Columns call(V value) => {column: value};
}

final class FlagField<V extends bool?> {
  const FlagField(this.column);
  final String column;
  Columns call(V value) => {
    column: value == null
        ? null
        : value
        ? 1
        : 0,
  };
}

final class ChoiceField<V extends Stored?> {
  const ChoiceField(this.column);
  final String column;
  Columns call(V value) => {column: value?.stored};
}

/// An instant without a place, in UTC.
final class InstantField<V extends DateTime?> {
  const InstantField(this.column);
  final String column;
  Columns call(V value) => {column: value?.millisecondsSinceEpoch};
}

/// An instant, the offset of the place and the day there: three columns.
final class MomentField<V extends Moment?> {
  const MomentField(this.name);
  final String name;
  Columns call(V value) => {
    '${name}_utc_ms': value?.utc.millisecondsSinceEpoch,
    '${name}_offset_min': value?.offsetMinutes,
    '${name}_day': value?.day,
  };
}

/// Weight, repetitions and seconds: three columns.
final class EffortField {
  const EffortField(this.weight, this.reps, this.duration);
  final String weight;
  final String reps;
  final String duration;
  Columns call(Effort value) => {
    weight: value.weightGrams,
    reps: value.reps,
    duration: value.seconds,
  };
}

final class DeletionField {
  const DeletionField();
  Columns call(Deletion? value) => {
    'deleted_utc_ms': value?.time.millisecondsSinceEpoch,
    'deleted_with': value?.withId,
  };
}

/// One row as SQLite returned it, read with the right type.
extension type const Row(Columns columns) {
  V value<V>(Field<V> field) => columns[field.column] as V;

  V flag<V extends bool?>(FlagField<V> field) {
    final value = columns[field.column] as int?;
    return (value == null ? null : value == 1) as V;
  }

  T choice<T extends Stored>(ChoiceField<T> field, List<T> values) =>
      choiceStoredAs(values, columns[field.column]! as String);

  T? choiceOrNull<T extends Stored>(ChoiceField<T?> field, List<T> values) =>
      switch (columns[field.column] as String?) {
        null => null,
        final name => choiceStoredAs(values, name),
      };

  V instant<V extends DateTime?>(InstantField<V> field) =>
      _instant(field.column) as V;

  V moment<V extends Moment?>(MomentField<V> field) =>
      switch (_instant('${field.name}_utc_ms')) {
        null => null,
        final utc => Moment(
          utc,
          offsetMinutes: columns['${field.name}_offset_min']! as int,
        ),
      } as V;

  Effort effort(EffortField field) => Effort(
    weightGrams: columns[field.weight] as int?,
    reps: columns[field.reps] as int?,
    seconds: columns[field.duration] as int?,
  );

  Deletion? get deletion => switch (_instant('deleted_utc_ms')) {
    null => null,
    final time => Deletion(time, withId: columns['deleted_with'] as String?),
  };

  DateTime? _instant(String column) => switch (columns[column] as int?) {
    null => null,
    final ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
  };
}
