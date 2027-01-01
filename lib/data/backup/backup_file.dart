// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../../domain/model/moment.dart';
import 'backup_lock.dart';

/// The form of a backup file: one line that says what it is, one line of JSON,
/// the database as it is, and a checksum over all of it. Written down in
/// `docs/DATA_FORMAT.md`, "The backup file". A change that this version could
/// not read needs the next number.
const backupFormat = 1;

const backupEnding = '.jolokilo';

/// Far more than a lifetime of training. Nothing bigger is read or written, so
/// that a wrong file can't fill the phone.
const largestBackup = 500 * 1000 * 1000;

/// What the first two lines say. In a file that comes from elsewhere nothing
/// of it is certain, only that it has the right form.
final class BackupHeader {
  const BackupHeader({
    required this.layout,
    required this.made,
    required this.series,
    required this.number,
    required this.plans,
    required this.workouts,
    required this.databaseBytes,
    String? protection,
    this.lock,
  }) : protection = protection ?? (lock == null ? none : passwordProtection);

  static const none = 'none';
  static const _app = 'jolokilo';

  /// The version of the database's layout.
  final int layout;
  final Moment made;

  /// Which backups belong together and in which order they were made, without
  /// trusting the clock. See `Backups`.
  final String series;
  final int number;

  /// Without those in the bin; cardio counts as a workout, as in the list of
  /// past workouts.
  final int plans;
  final int workouts;

  /// As it is in the file, so with [lockTagBytes] if it is locked.
  final int databaseBytes;

  /// How the database in the file is locked: [none], [passwordProtection], or
  /// something only a newer version knows.
  final String protection;

  /// What is needed beside the password to open it. Null without a password.
  final BackupLock? lock;

  List<int> get _bytes => utf8.encode(
    '$_magic$backupFormat\n${jsonEncode({
      'app': _app,
      'layout': layout,
      'made_utc_ms': made.utc.millisecondsSinceEpoch,
      'made_offset_min': made.offsetMinutes,
      'series': series,
      'number': number,
      'plans': plans,
      'workouts': workouts,
      'protection': protection,
      if (lock case (:final recipe, :final nonce)) ...{...recipe.toJson(), 'nonce': nonce},
      'database_bytes': databaseBytes,
    })}\n',
  );

  static BackupHeader _parse(String line) {
    final json = jsonDecode(line) as Map<String, dynamic>;
    int whole(String name, {int atLeast = 0, int atMost = 1 << 40}) {
      final value = json[name] as int;
      if (value < atLeast || value > atMost) throw FormatException(name);
      return value;
    }

    if (json['app'] != _app) throw const FormatException('app');
    final series = json['series'] as String;
    if (!isSeries(series)) throw const FormatException('series');
    final protection = json['protection'] as String;
    BackupLock? lock;
    if (protection == passwordProtection) {
      final nonce = json['nonce'] as String;
      if (!DatabaseLock.isNonce(nonce)) throw const FormatException('nonce');
      lock = (recipe: KeyRecipe.parse(json), nonce: nonce);
    }
    return BackupHeader(
      layout: whole('layout', atLeast: 1),
      made: Moment(
        // Up to the year 9999.
        DateTime.fromMillisecondsSinceEpoch(
          whole('made_utc_ms', atMost: 253370764800000),
          isUtc: true,
        ),
        offsetMinutes: whole('made_offset_min', atLeast: -1440, atMost: 1440),
      ),
      series: series,
      number: whole('number', atLeast: 1),
      plans: whole('plans'),
      workouts: whole('workouts'),
      databaseBytes: whole(
        'database_bytes',
        atLeast: lock == null ? 1 : lockTagBytes + 1,
      ),
      protection: protection,
      lock: lock,
    );
  }

  static bool isSeries(String text) => RegExp(r'^[0-9a-f]{32}$').hasMatch(text);
}

/// What a locked file says about how to open it.
typedef BackupLock = ({KeyRecipe recipe, String nonce});

enum BackupState {
  /// Whole, and this app can read it.
  good,

  /// Whole as far as the checksum tells, and it needs a password that is not
  /// known here.
  locked,

  /// Made by a newer version of the app, or locked in a way this one does not
  /// know.
  newer,

  /// Cut off, changed, or no backup at all.
  damaged,
}

/// The header is there if it could be read, also in a damaged file.
typedef BackupCheck = ({BackupState state, BackupHeader? header});

const _magic = 'JOLOKILO-BACKUP ';

/// Eight signs and the end of the line.
const _checksumBytes = 9;
const _longestHeader = 4096;
const _partSize = 1 << 18;

/// Writes the closed database [from] with its [header] into [to]. With the
/// lock in the header it needs the [key] that belongs to it, and works in a
/// thread of its own.
Future<void> writeBackupFile(
  File to,
  BackupHeader header,
  File from, {
  BackupKey? key,
}) {
  if (header.lock?.recipe != key?.recipe) throw ArgumentError('Another key');
  if (key == null) return _write(to, header, from, null);
  final (toPath, fromPath) = (to.path, from.path);
  return Isolate.run(
    () => _write(File(toPath), header, File(fromPath), key),
    debugName: 'lock backup',
  );
}

Future<void> _write(
  File to,
  BackupHeader header,
  File from,
  BackupKey? key,
) async {
  final source = await from.open();
  try {
    final target = await to.open(mode: FileMode.write);
    try {
      final sum = _Checksum();
      final head = header._bytes;
      if (head.length > _longestHeader) throw StateError('Header too long');
      sum.add(head);
      await target.writeFrom(head);
      final lock = key == null
          ? null
          : DatabaseLock.closing(key, header.lock!.nonce, head);
      var bytes = 0;
      while (true) {
        final part = await source.read(_partSize);
        if (part.isEmpty) break;
        bytes += part.length;
        lock?.add(part);
        sum.add(part);
        await target.writeFrom(part);
      }
      if (lock?.tag() case final tag?) {
        bytes += tag.length;
        sum.add(tag);
        await target.writeFrom(tag);
      }
      if (bytes != header.databaseBytes) {
        throw FileSystemException('Changed while reading', from.path);
      }
      await target.writeFrom(sum.line);
      await target.flush();
    } finally {
      await target.close();
    }
  } finally {
    await source.close();
  }
}

/// Reads all of [file] and says what it is, whatever it holds. Throws only if
/// the phone can't read the file or has no room for [databaseInto], which gets
/// the database as it is in the file; it is worth something only if the file is
/// good. One that is locked is opened with [openLockedBackup].
Future<BackupCheck> checkBackupFile(
  File file, {
  required int newestLayout,
  File? databaseInto,
}) async {
  const damaged = (state: BackupState.damaged, header: null);
  final length = await file.length();
  if (length > largestBackup) return damaged;
  final source = await file.open();
  try {
    final head = await _read(source, _longestHeader);
    final firstEnd = head.indexOf(_newline);
    if (firstEnd < 0) return damaged;
    final first = String.fromCharCodes(head, 0, firstEnd);
    if (!RegExp('^$_magic[1-9][0-9]{0,5}\$').hasMatch(first)) return damaged;
    if (first != '$_magic$backupFormat') {
      return (state: BackupState.newer, header: null);
    }
    final secondEnd = head.indexOf(_newline, firstEnd + 1);
    if (secondEnd < 0) return damaged;
    final BackupHeader header;
    try {
      header = BackupHeader._parse(
        utf8.decode(head.sublist(firstEnd + 1, secondEnd)),
      );
    } catch (_) {
      return damaged; // Whatever is wrong with it.
    }
    final broken = (state: BackupState.damaged, header: header);
    if (length != secondEnd + 1 + header.databaseBytes + _checksumBytes) {
      return broken;
    }

    final sum = _Checksum()..add(head.sublist(0, secondEnd + 1));
    await source.setPosition(secondEnd + 1);
    final target = await databaseInto?.open(mode: FileMode.write);
    try {
      var missing = header.databaseBytes;
      while (missing > 0) {
        final part = await source.read(
          missing < _partSize ? missing : _partSize,
        );
        if (part.isEmpty) return broken;
        missing -= part.length;
        sum.add(part);
        await target?.writeFrom(part);
      }
      await target?.flush();
    } finally {
      await target?.close();
    }
    final written = await _read(source, _checksumBytes);
    if (String.fromCharCodes(written) != String.fromCharCodes(sum.line)) {
      return broken;
    }
    return (
      state: header.layout > newestLayout
          ? BackupState.newer
          : switch (header) {
              BackupHeader(protection: BackupHeader.none) => BackupState.good,
              BackupHeader(:final lock?) when lock.recipe.isBearable =>
                BackupState.locked,
              _ => BackupState.newer,
            },
      header: header,
    );
  } finally {
    await source.close();
  }
}

/// Opens [file], which [checkBackupFile] called locked, in a thread of its own.
///
/// False if the [key] is not the right one or somebody changed the file on
/// purpose and made a new checksum: nobody can tell one from the other. Then
/// nothing of it is left in [into]. Also false if it does not hold what is in
/// [sameAs].
Future<bool> openLockedBackup(
  File file,
  BackupKey key, {
  File? into,
  File? sameAs,
}) {
  final (path, intoPath, samePath) = (file.path, into?.path, sameAs?.path);
  return Isolate.run(
    () => _open(
      File(path),
      key,
      into: intoPath == null ? null : File(intoPath),
      sameAs: samePath == null ? null : File(samePath),
    ),
    debugName: 'open backup',
  );
}

Future<bool> _open(
  File file,
  BackupKey key, {
  required File? into,
  required File? sameAs,
}) async {
  var isGenuine = false;
  final source = await file.open();
  final target = await into?.open(mode: FileMode.write);
  final original = await sameAs?.open();
  try {
    final start = await _read(source, _longestHeader);
    final first = start.indexOf(_newline);
    final end = start.indexOf(_newline, first + 1) + 1;
    final head = start.sublist(0, end);
    final header = BackupHeader._parse(
      utf8.decode(head.sublist(first + 1, end - 1)),
    );
    if (header.lock!.recipe != key.recipe) return false;
    final lock = DatabaseLock.opening(key, header.lock!.nonce, head);
    await source.setPosition(end);
    var isSame = true;
    var missing = header.databaseBytes - lockTagBytes;
    if (original != null) isSame = await original.length() == missing;
    while (missing > 0) {
      final part = await _read(
        source,
        missing < _partSize ? missing : _partSize,
      );
      if (part.isEmpty) return false;
      missing -= part.length;
      lock.add(part);
      if (original != null && isSame) {
        isSame = _areSame(part, await _read(original, part.length));
      }
      await target?.writeFrom(part);
    }
    await target?.flush();
    final tag = await _read(source, lockTagBytes);
    return isGenuine = lock.isGenuine(tag) && isSame;
  } finally {
    await source.close();
    await original?.close();
    await target?.close();
    if (!isGenuine) await into?.delete();
  }
}

bool _areSame(List<int> one, List<int> other) {
  if (one.length != other.length) return false;
  for (var i = 0; i < one.length; i++) {
    if (one[i] != other[i]) return false;
  }
  return true;
}

const _newline = 10;

Future<Uint8List> _read(RandomAccessFile file, int atMost) async {
  final bytes = BytesBuilder();
  while (bytes.length < atMost) {
    final part = await file.read(atMost - bytes.length);
    if (part.isEmpty) break;
    bytes.add(part);
  }
  return bytes.takeBytes();
}

/// CRC-32 as in zip files. It finds damage. It is no protection against
/// somebody who changes a file on purpose: they can write a new one.
final class _Checksum {
  static const _allBits = (1 << 32) - 1;

  /// The powers of x in the usual polynomial, the highest bit first. As one
  /// number the check for colours in the code would take it for a colour.
  static final _polynomial = [
    for (final power in [26, 23, 22, 16, 12, 11, 10, 8, 7, 5, 4, 2, 1, 0])
      1 << (31 - power),
  ].reduce((a, b) => a | b);

  static final _table = Uint32List.fromList([
    for (var i = 0; i < 256; i++) _entry(i),
  ]);

  static int _entry(int value) {
    for (var bit = 0; bit < 8; bit++) {
      value = value.isOdd ? _polynomial ^ (value >> 1) : value >> 1;
    }
    return value;
  }

  var _value = _allBits;

  void add(List<int> bytes) {
    final table = _table;
    var value = _value;
    for (var i = 0; i < bytes.length; i++) {
      value = table[(value ^ bytes[i]) & 0xFF] ^ (value >> 8);
    }
    _value = value;
  }

  List<int> get line => ascii.encode(
    '${(_value ^ _allBits).toRadixString(16).padLeft(8, '0')}\n',
  );
}
