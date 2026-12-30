// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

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
class BackupFolder implements BackupPlace {
  const BackupFolder();

  static const _channel = MethodChannel('jolokilo/backup_folder');
  static Future<FolderChoice>? _question;

  /// Opens Android's window. A second tap while it opens gets the same answer.
  ///
  /// If Android ends the app behind the window, the folder is stored all the
  /// same, but nobody waits for this answer any more: ask [name] after a start.
  ///
  /// Android writes the lasting right down only about 10 seconds later. If the
  /// phone goes off before that, the folder is [PlaceProblem.gone].
  Future<FolderChoice> choose() => _question ??= _choose().whenComplete(() {
    _question = null;
  });

  Future<FolderChoice> _choose() async {
    final answer = await _ask(() => _channel.invokeMethod<String>('choose'));
    return FolderChoice.values.asNameMap()[answer] ?? FolderChoice.failed;
  }

  /// The name of the chosen folder for the screen, also while it is gone. Null
  /// if none is chosen. Like everything else it waits for its turn, which can
  /// take long behind a big file.
  Future<String?> name() => _ask(() => _channel.invokeMethod<String>('name'));

  /// Gives the right to use the folder back to Android. The files stay.
  Future<void> forget() => _ask(() => _channel.invokeMethod<void>('forget'));

  @override
  Future<List<PlacedFile>> list() => _ask(() async {
    final files = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'list',
    );
    return [
      for (final file in files!)
        (name: file['name']! as String, bytes: file['bytes']! as int),
    ];
  });

  @override
  Future<void> write(String name, File from) => _ask(
    () => _channel.invokeMethod<void>('write', {
      'name': name,
      'path': from.absolute.path,
    }),
  );

  @override
  Future<void> read(String name, File to) => _ask(
    () => _channel.invokeMethod<void>('read', {
      'name': name,
      'path': to.absolute.path,
    }),
  );

  @override
  Future<void> delete(String name) =>
      _ask(() => _channel.invokeMethod<void>('delete', {'name': name}));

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
