// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/services.dart';

enum SaveOutcome {
  /// The whole file is there: Android read it back and compared it.
  saved,

  /// Everything was written without an error, but the place does not let the
  /// app read it back.
  notChecked,

  /// The user closed the window.
  cancelled,

  /// No room left at the place.
  full,

  /// The place did not take the file, or not all of it.
  failed,

  /// This Android has no window for choosing a place.
  noWindow,

  /// The user picked a file that is already there, and it can't be kept safe
  /// while the new one is written. It was not touched.
  taken,
}

/// What became of the file that was there before, after a failure.
enum OlderFile {
  kept,
  lost,

  /// The place does not let the app look whether it is there and whole.
  notChecked,
}

final class SaveResult {
  const SaveResult(
    this.outcome, {
    this.name,
    this.isLeftBehind = false,
    this.olderFile,
  });

  final SaveOutcome outcome;

  /// The name the user gave the file.
  final String? name;

  /// After a failure: an unfinished file could not be removed.
  final bool isLeftBehind;

  /// Null if there was none, or if nothing went wrong.
  final OlderFile? olderFile;
}

/// Android's own window for saving a document. The user picks the place; the
/// app gets access to that one new file and to nothing else, so it needs no
/// permission. The other half is `SaveWindow.kt`.
class SaveWindow {
  const SaveWindow();

  static const _channel = MethodChannel('jolokilo/save_window');

  /// An empty place inside the app for the file of [save]. Android may clear
  /// it when the phone is full.
  Future<File> newFile() async {
    final file = File((await _channel.invokeMethod<String>('newFile'))!);
    if (file.existsSync()) await file.delete();
    return file;
  }

  /// Asks where to, copies [file] there and compares. [file] must come from
  /// [newFile] and is gone afterwards, whatever happens.
  Future<SaveResult> save(
    File file, {
    required String name,
    required String mimeType,
  }) async {
    final answer = (await _channel.invokeMapMethod<String, Object?>('save', {
      'name': name,
      'mimeType': mimeType,
      'size': file.lengthSync(),
    }))!;
    return SaveResult(
      SaveOutcome.values.byName(answer['outcome']! as String),
      name: answer['name'] as String?,
      isLeftBehind: answer['isLeftBehind'] as bool? ?? false,
      olderFile: switch (answer['olderFile']) {
        final String it => OlderFile.values.byName(it),
        _ => null,
      },
    );
  }
}
