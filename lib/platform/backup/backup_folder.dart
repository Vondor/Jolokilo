// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'backup_place.dart';

/// What became of the question for a folder.
enum FolderChoice {
  chosen,

  /// The user closed the window. A folder chosen before stays.
  cancelled,

  /// This Android has no window for choosing a folder.
  noWindow,

  /// Android did not give the app the lasting right to use the folder. A folder
  /// chosen before stays.
  failed,
}

/// A folder on the phone or its memory card that the user picks in Android's
/// own window. The app gets access to this folder and to nothing else, also
/// after a restart of the phone, so it needs no permission. The other half is
/// `BackupFolder.kt`.
///
/// Before a folder is chosen, everything fails with [PlaceProblem.gone]. A
/// folder that is gone stays chosen until [forget] or [choose], because a
/// memory card may come back.
///
/// While a file is written it has another name, which ends in `.part`. If the
/// phone goes off then, that file stays until the folder is used next.
///
/// There are two of it at most, with a right of its own each: this one, and the
/// [visit].
class BackupFolder implements BackupPlace {
  const BackupFolder() : _looks = false;
  const BackupFolder._visit() : _looks = true;

  /// One that the user picks only to look for a backup, while the backups go on
  /// into this one. Nothing is written or deleted there.
  BackupFolder get visit => const BackupFolder._visit();

  final bool _looks;

  static const _channel = MethodChannel('jolokilo/backup_folder');

  /// By [_looks].
  static final _questions = <bool, Future<FolderChoice>>{};

  Future<T?> _invoke<T>(String method, [Map<String, Object>? arguments]) =>
      _channel.invokeMethod<T>(
        method,
        _looks ? {...?arguments, 'looks': true} : arguments,
      );

  /// Opens Android's window. A second tap while it opens gets the same answer.
  ///
  /// If Android ends the app behind the window, the folder is stored all the
  /// same, but nobody waits for this answer any more: ask [name] after a start.
  ///
  /// Android writes the lasting right down only about 10 seconds later. If the
  /// phone goes off before that, the folder is [PlaceProblem.gone].
  Future<FolderChoice> choose() => _questions[_looks] ??= _choose()
      .whenComplete(() => unawaited(_questions.remove(_looks)));

  Future<FolderChoice> _choose() async {
    final answer = await _ask(() => _invoke<String>('choose'));
    return FolderChoice.values.asNameMap()[answer] ?? FolderChoice.failed;
  }

  /// The name of the chosen folder for the screen, also while it is gone. Null
  /// if none is chosen. Like everything else it waits for its turn, which can
  /// take long behind a big file.
  Future<String?> name() => _ask(() => _invoke<String>('name'));

  /// Gives the right to use the folder back to Android. The files stay.
  Future<void> forget() => _ask(() => _invoke<void>('forget'));

  @override
  Future<List<PlacedFile>> list() => _ask(() async {
    final files = (await _invoke<List<Object?>>('list'))!
        .cast<Map<Object?, Object?>>();
    return [
      for (final file in files)
        (name: file['name']! as String, bytes: file['bytes']! as int),
    ];
  });

  @override
  Future<void> write(String name, File from) => _ask(
    () => _invoke<void>('write', {'name': name, 'path': from.absolute.path}),
  );

  @override
  Future<void> read(String name, File to) => _ask(
    () => _invoke<void>('read', {'name': name, 'path': to.absolute.path}),
  );

  @override
  Future<void> delete(String name) =>
      _ask(() => _invoke<void>('delete', {'name': name}));

  static Future<T> _ask<T>(Future<T> Function() question) async {
    try {
      return await question();
    } on PlatformException catch (error) {
      throw PlaceException(
        PlaceProblem.values.asNameMap()[error.code] ?? PlaceProblem.failed,
        '${error.code}: ${error.message}',
      );
    } on MissingPluginException catch (error) {
      throw PlaceException(PlaceProblem.failed, error.message);
    }
  }
}
