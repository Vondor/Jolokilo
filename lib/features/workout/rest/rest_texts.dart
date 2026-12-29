// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../../domain/model/records.dart';
import '../../../domain/workout/workout_view.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../platform/rest/rest_notice.dart';
import '../../exercises/exercise_texts.dart';

/// Words that the page, the notification and its buttons share.
extension RestTexts on AppLocalizations {
  /// "set 3 of 4", or "Incline press, set 1 of 3" [inFull].
  String restSetName(ExerciseView exercise, {required bool inFull}) {
    final number = exercise.next.number;
    final planned = exercise.setsPlanned;
    // Sets beyond the plan: not "set 5 of 4".
    final set = planned == null || number > planned
        ? restSet(number)
        : restSetOf(number, planned);
    return inFull ? restSetIn(exercise.exercise.exerciseName, set) : set;
  }
}

/// What Android shows for the rest of [view], which can also be over. Every
/// text makes sense alone: a watch shows it, too, without the app. No body
/// data in here, it is on the lock screen.
///
/// Null if there is no rest, or nothing to rest for.
RestNotice? restNoticeOf(
  WorkoutView view,
  AppLocalizations texts, {
  required bool vibrates,
}) {
  final rest = view.rest;
  final next = view.upNext;
  if (rest == null || next == null || view.workout.ended != null) return null;
  final set = texts.restSetName(next, inFull: true);
  final numbers = next.next.numbers;
  return RestNotice(
    workoutId: view.workout.id,
    setId: rest.setId,
    started: rest.started,
    ends: rest.ends,
    vibrates: vibrates,
    language: texts.localeName,
    words: {
      RestWord.countdownChannel: texts.restCountdownName,
      RestWord.countdownTitle: texts.workoutRest,
      RestWord.countdownText: texts.restNext(set),
      RestWord.overChannel: texts.restIsOver,
      RestWord.overTitle: texts.restIsOver,
      RestWord.overText: next.next.isReady
          ? texts.restSetWith(set, texts.effort(numbers))
          : set,
      RestWord.failedText: texts.restFailed,
      RestWord.doneButton: next.isSameAgain
          ? texts.restDoneSame
          : texts.restDone,
      RestWord.moreButton: texts.restMore,
    },
    done: next.next.isReady
        ? SetToLog(
            next.exercise.id,
            next.next.place,
            weightGrams: numbers.weightGrams,
            reps: numbers.reps,
            seconds: numbers.seconds,
          )
        : null,
  );
}

extension OldNotice on RestNotice {
  /// In place of this notice, whose "Done" was tapped when what it said was no
  /// longer true. Without that button; a tap on the notice opens the app.
  RestNotice notSaved(AppLocalizations texts) => RestNotice(
    workoutId: workoutId,
    setId: setId,
    started: started,
    ends: ends,
    vibrates: vibrates,
    language: language,
    words: {...words, RestWord.overText: texts.restNothingSaved},
  );
}

/// "+ 30 s" and "− 30 s", on the page and in the notification.
const restStep = Duration(seconds: 30);

extension SetOfNotice on SetToLog {
  Effort get effort =>
      Effort(weightGrams: weightGrams, reps: reps, seconds: seconds);
}
