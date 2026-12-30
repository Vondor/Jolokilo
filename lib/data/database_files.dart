// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

/// The database file, the copies made before updates, and putting one back.
///
/// Every step can be cut off by the phone going off. A finished copy gets its
/// name only when all of it is on the disk, and putting a copy back is
/// finished at the next start if it was cut off.
///
/// The database is copied for an update or a restore only while no connection
/// is open: anything else could catch it in the middle of a write.
final class DatabaseFiles {
  DatabaseFiles(
    String folder, {
    String copies = 'copies-before-update',
    this.kept = 3,
    this._beforeExchange,
  }) : database = File('$folder/jolokilo.db'),
       copies = Directory('$folder/$copies'),
       damaged = Directory('$folder/damaged');

  /// Changes whatever [putBack] puts in the place of the database, before the
  /// exchange. Without it nothing can be put back.
  final Future<void> Function(File file)? _beforeExchange;

  /// How many copies stay.
  final int kept;

  final File database;
  final Directory copies;

  /// A checked copy from the start of a backup. It is deleted when the backup is
  /// done and the database was found whole after it. So one that is still there
  /// is the way back if the database got lost meanwhile.
  late final beforeBackup = File('${database.path}.before-backup');

  /// Every copy that can take the place of a lost database, the newest last.
  List<File> copiesToGoBackTo() => [
    ...finishedCopies(),
    // An update deletes an earlier one.
    if (beforeBackup.existsSync()) beforeBackup,
  ];

  /// What a copy on its way back is called. As long as it exists, it is the
  /// truth and the file under the database's name is not.
  late final _puttingBack = File('${database.path}.putting-back');

  bool get isPuttingBack => _puttingBack.existsSync();

  /// Says that the file the copy replaces can't be read and has to be kept.
  late final _keepsOld = File('${database.path}.keep-old');

  /// Databases that could not be read any more and were replaced. Nothing in
  /// the app reads them; perhaps somebody can still save something from them.
  final Directory damaged;

  static const keptDamaged = 3;

  /// Finished copies, the oldest first. The number in front counts up; the
  /// clock of the phone is not trusted for that.
  List<File> finishedCopies() {
    if (!copies.existsSync()) return [];
    final found = <int, File>{
      for (final file in copies.listSync().whereType<File>())
        ?_number(file): file,
    };
    return [for (final number in found.keys.toList()..sort()) found[number]!];
  }

  static int? _number(File file) =>
      switch (RegExp(r'^(\d{6})-version-\d+\.db$')
          .firstMatch(file.uri.pathSegments.last)) {
        null => null,
        final match => int.parse(match[1]!),
      };

  /// Copies the closed database and returns the copy, byte for byte the same.
  Future<File> makeCopy(int version) async {
    final earlier = finishedCopies();
    // The last try was cut off after its copy: use that one, so that a phone
    // that goes off again and again doesn't push out older copies.
    if (earlier.isNotEmpty && await sameBytes(database, earlier.last)) {
      return earlier.last;
    }
    await copies.create(recursive: true);
    final unfinished = File('${copies.path}/unfinished');
    try {
      await _copy(database, unfinished);
      if (!await sameBytes(database, unfinished)) {
        throw FileSystemException('The copy differs', unfinished.path);
      }
      final number = (earlier.isEmpty ? 0 : _number(earlier.last)!) + 1;
      return await unfinished.rename(
        '${copies.path}/${'$number'.padLeft(6, '0')}-version-$version.db',
      );
    } catch (_) {
      try {
        await _delete(unfinished);
      } on FileSystemException {
        // The first error counts. The next copy writes over it.
      }
      rethrow;
    }
  }

  /// Keeps the newest [kept] copies.
  Future<void> dropOldCopies() async {
    final all = finishedCopies();
    for (final copy in all.take(all.length > kept ? all.length - kept : 0)) {
      await _delete(copy);
    }
  }

  /// Puts [copy] in the place of the database, after what every state that
  /// comes back has to be told ([_beforeExchange]). This is the only way for a
  /// stored state to come back. With [keepOld] the file that was there goes to
  /// [damaged].
  Future<void> putBack(File copy, {bool keepOld = false}) async {
    final tell =
        _beforeExchange ?? (throw StateError('Only for looking at copies'));
    await tell(copy);
    await deleteNotes(copy);
    await _exchange(copy, keepOld: keepOld);
  }

  /// Takes back an update that failed: [copy] was made for it a moment ago and
  /// is still what the user has, byte for byte. So it is not told anything, and
  /// this needs no room on the phone. For nothing else.
  Future<void> undoUpdate(File copy) => _exchange(copy);

  Future<void> _exchange(File copy, {bool keepOld = false}) async {
    if (keepOld) {
      await _keepsOld.writeAsBytes(const [], flush: true);
    } else {
      // From an exchange that was cut off before it began.
      await _delete(_keepsOld);
    }
    await copy.rename(_puttingBack.path);
    await finishPuttingBack();
  }

  /// Puts the same as [copy] in the place of the database and keeps [copy].
  /// Before that [change] can write into the new one; it leaves it in one piece.
  Future<void> putCopyInPlace(
    File copy, {
    required Future<void> Function(File file) change,
    bool keepOld = false,
  }) async {
    await copies.create(recursive: true);
    final unfinished = File('${copies.path}/unfinished');
    try {
      // From a [change] that was cut off.
      await deleteNotes(unfinished);
      await _copy(copy, unfinished);
      if (!await sameBytes(copy, unfinished)) {
        throw FileSystemException('The copy differs', unfinished.path);
      }
      await change(unfinished);
      await deleteNotes(unfinished);
      await putBack(unfinished, keepOld: keepOld);
    } finally {
      await deleteNotes(unfinished);
      await _delete(unfinished);
    }
  }

  /// Goes on where [putBack] was cut off, if it was.
  Future<void> finishPuttingBack() async {
    if (!isPuttingBack) return;
    if (_keepsOld.existsSync()) {
      if (database.existsSync()) await _setAside();
      await _delete(_keepsOld);
    }
    // First the notes SQLite left beside the old file: beside another file
    // they would destroy it.
    await deleteNotes(database);
    await _puttingBack.rename(database.path);
  }

  /// Moves the database and its notes to [damaged]. The database goes last:
  /// as long as it is there, this starts again after it was cut off.
  Future<void> _setAside() async {
    await damaged.create(recursive: true);
    int? number(File file) =>
        switch (RegExp(r'^(\d{6})\.db$')
            .firstMatch(file.uri.pathSegments.last)) {
          null => null,
          final match => int.parse(match[1]!),
        };
    final earlier = [
      for (final file in damaged.listSync().whereType<File>()) ?number(file),
    ]..sort();
    String path(int number) =>
        '${damaged.path}/${'$number'.padLeft(6, '0')}.db';
    final next = path((earlier.lastOrNull ?? 0) + 1);
    for (final suffix in ['-journal', '-wal']) {
      final note = File('${database.path}$suffix');
      if (note.existsSync()) await note.rename('$next$suffix');
    }
    await database.rename(next);
    try {
      for (final old in earlier.reversed.skip(keptDamaged - 1)) {
        await deleteNotes(File(path(old)));
        await _delete(File(path(old)));
      }
    } on FileSystemException {
      // One too many does no harm.
    }
  }

  /// Copies the database with SQLite's notes beside it, so that SQLite can
  /// put the copy in order without touching the original. [who] keeps two
  /// parts of the app that look at the same time apart.
  Future<File> copyForLooking(String who) async {
    await deleteLooking(who);
    final looking = fileForLooking(who);
    await _copy(database, looking);
    for (final suffix in ['-journal', '-wal']) {
      final note = File('${database.path}$suffix');
      if (note.existsSync()) await _copy(note, File('${looking.path}$suffix'));
    }
    return looking;
  }

  Future<void> deleteLooking(String who) async {
    await deleteNotes(fileForLooking(who));
    await _delete(fileForLooking(who));
  }

  /// Where [copyForLooking] puts its copy.
  File fileForLooking(String who) => File('${database.path}.looking-$who');

  /// Whether SQLite has put everything into the one file.
  bool get isInOnePiece {
    final wal = File('${database.path}-wal');
    return !wal.existsSync() || wal.lengthSync() == 0;
  }

  /// Whether something beside the file may still have to go into it.
  bool get hasNotes => ['-journal', '-wal'].any((suffix) {
    final note = File('${database.path}$suffix');
    return note.existsSync() && note.lengthSync() > 0;
  });

  /// Once an update made its own copy, or the database is known to be whole.
  Future<void> deleteBeforeBackup() => _delete(beforeBackup);

  /// Deletes what SQLite left beside [file].
  static Future<void> deleteNotes(File file) async {
    for (final suffix in ['-journal', '-wal', '-shm']) {
      await _delete(File('${file.path}$suffix'));
    }
  }

  static Future<void> _delete(File file) async {
    try {
      await file.delete();
    } on PathNotFoundException {
      // Already gone.
    }
  }

  static Future<void> _copy(File from, File to) async {
    final source = await from.open();
    try {
      final target = await to.open(mode: FileMode.write);
      try {
        while (true) {
          final part = await source.read(_partSize);
          if (part.isEmpty) break;
          await target.writeFrom(part);
        }
        // Onto the disk, not only into the phone's memory.
        await target.flush();
      } finally {
        await target.close();
      }
    } finally {
      await source.close();
    }
  }

  static const _partSize = 1 << 20;

  /// Whether both files hold exactly the same.
  static Future<bool> sameBytes(File one, File other) async {
    if (await one.length() != await other.length()) return false;
    final a = await one.open();
    try {
      final b = await other.open();
      try {
        while (true) {
          final part = await a.read(_partSize);
          if (!_equal(part, await b.read(_partSize))) return false;
          if (part.isEmpty) return true;
        }
      } finally {
        await b.close();
      }
    } finally {
      await a.close();
    }
  }

  static bool _equal(Uint8List one, Uint8List other) {
    if (one.length != other.length) return false;
    for (var i = 0; i < one.length; i++) {
      if (one[i] != other[i]) return false;
    }
    return true;
  }
}
