// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../data/history/history_queries.dart';
import '../../domain/cardio/cardio_activity.dart';
import '../../domain/model/day.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workout/parts/workout_texts.dart';

/// Words about past workouts and cardio that more than one page needs.
extension HistoryTexts on AppLocalizations {
  String cardioName(CardioActivity activity) => switch (activity) {
    CardioActivity.running => cardioRunning,
    CardioActivity.cycling => cardioCycling,
    CardioActivity.rowing => cardioRowing,
    CardioActivity.walking => cardioWalking,
    CardioActivity.swimming => cardioSwimming,
    CardioActivity.other => cardioOtherName,
  };

  String nameOf(PastEntry entry) => switch (entry) {
    PastTraining(:final workout) => workout.planName ?? tabsTrain,
    PastCardio(:final entry) => cardioName(CardioActivity.of(entry.activity)),
  };

  /// "5.2 km, 35 min", or only the time.
  String cardioContent(CardioEntry entry, Formats formats) {
    final minutes = entry.durationSeconds ~/ 60;
    return switch (entry.distanceMetres) {
      null => cardioMinutes(minutes),
      final metres => cardioDistanceAndMinutes(
        formats.decimal(metres, decimals: 3),
        minutes,
      ),
    };
  }

  String contentOf(PastEntry entry, Formats formats) => switch (entry) {
    PastTraining(:final sets, :final minutes) => () {
      final done = sets == 0 ? historyOnlyWarmup : commonSets(sets);
      return minutes == null ? done : historyContent(done, minutes);
    }(),
    PastCardio(:final entry) => cardioContent(entry, formats),
  };
}

/// "Sunday", "yesterday", "24 Dec": in the last six days the weekday is what
/// people remember. [on] is for a day that stands by itself: "on Sunday".
String dayWords(
  BuildContext context,
  String day, {
  required Moment now,
  bool on = false,
}) {
  final texts = AppLocalizations.of(context);
  final date = DateTime.parse(day);
  const weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  final word = switch (daysSince(day, today: now.day)) {
    0 => 'today',
    1 => 'yesterday',
    > 1 && < 7 => weekdays[date.weekday - 1],
    _ => 'other',
  };
  final written = dateOf(context, day, now: now);
  return on ? texts.homeOnDay(word, written) : texts.homeDay(word, written);
}
