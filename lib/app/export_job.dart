// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart';

import '../data/database_problem.dart';
import '../data/export/export_file.dart';
import '../platform/files/save_window.dart';
import 'services.dart';

/// Why there is or is not a file now.
enum ExportOutcome {
  saved,
  notChecked,
  cancelled,
  placeFull,
  failed,
  noWindow,

  /// The phone has no room for making the file.
  phoneFull,

  /// The file could not be made for another reason.
  notMade,
}

final class ExportResult {
  const ExportResult(
    this.outcome, {
    this.name,
    this.counts,
    this.isLeftBehind = false,
  });

  final ExportOutcome outcome;

  /// The name of the file at its place.
  final String? name;

  /// What is in the file; null if none was made.
  final ExportCounts? counts;

  /// An unfinished file could not be removed.
  final bool isLeftBehind;
}

/// Makes the file with everything in it and lets the user pick a place for it.
/// Only one at a time.
class ExportJob extends ChangeNotifier {
  ExportJob(this._services, this._window);

  final AppServices _services;
  final SaveWindow _window;

  bool get isRunning => _isRunning;
  var _isRunning = false;

  /// Null if [isStillWanted] said no after the file was made: then the window
  /// is not opened.
  Future<ExportResult?> run({
    required String language,
    required bool Function() isStillWanted,
  }) async {
    if (_isRunning) throw StateError('Already running');
    _isRunning = true;
    notifyListeners();
    File? file;
    try {
      final now = DateTime.now();
      final ExportCounts counts;
      try {
        file = await _window.newFile();
        counts = await writeExport(
          _services.database,
          file: file,
          exercises: await _services.exerciseList,
          language: language,
          now: now,
        );
      } catch (error, trace) {
        final isFull = isPhoneFull(error);
        if (!isFull) _report(error, trace);
        return ExportResult(
          isFull ? ExportOutcome.phoneFull : ExportOutcome.notMade,
        );
      }
      if (!isStillWanted()) return null;
      final SaveResult result;
      try {
        result = await _window.save(
          file,
          name: exportFileName(now),
          mimeType: 'application/json',
        );
      } catch (error, trace) {
        _report(error, trace);
        return ExportResult(ExportOutcome.failed, isLeftBehind: true);
      }
      return ExportResult(
        switch (result.outcome) {
          SaveOutcome.saved => ExportOutcome.saved,
          SaveOutcome.notChecked => ExportOutcome.notChecked,
          SaveOutcome.cancelled => ExportOutcome.cancelled,
          SaveOutcome.full => ExportOutcome.placeFull,
          SaveOutcome.failed => ExportOutcome.failed,
          SaveOutcome.noWindow => ExportOutcome.noWindow,
        },
        name: result.name ?? exportFileName(now),
        counts: counts,
        isLeftBehind: result.isLeftBehind,
      );
    } finally {
      _remove(file);
      _isRunning = false;
      notifyListeners();
    }
  }

  /// Usually gone already.
  static void _remove(File? file) {
    try {
      if (file != null && file.existsSync()) file.deleteSync();
    } on FileSystemException {
      // It lies inside the app and is replaced the next time.
    }
  }

  /// Only the kind of the error: its text can hold what the user stored.
  static void _report(Object error, StackTrace trace) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: 'Saving as a file: ${error.runtimeType}',
          stack: trace,
        ),
      );
}

/// `Jolokilo-2026-12-29.json`. A second one on that day gets a number from
/// Android.
String exportFileName(DateTime now) =>
    'Jolokilo-${now.toIso8601String().split('T').first}.json';
