// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What the app asks after a workout, at most one question, and what it may
/// suggest. In words: `docs/PROGRESS_RULES.md`.
library;

import '../model/choices.dart';
import '../model/day.dart';
import '../model/moment.dart';
import '../model/records.dart';
import '../workout/effort_rules.dart';
import 'trend.dart';

enum QuestionKind implements Stored {
  /// A test is over: look at the result.
  testResult('test_result'),

  /// "You're getting weaker here. Do you know why?"
  whyWeaker('why_weaker'),

  /// "You're not getting stronger here. Try ...?"
  tryChange('try_change');

  const QuestionKind(this.stored);
  @override
  final String stored;
}

/// What the user can answer to [QuestionKind.whyWeaker].
enum WeakerReason implements Stored {
  pain('pain'),
  illOrBreak('ill_or_break'),
  sleepStressFood('sleep_stress_food'),
  onPurpose('on_purpose'),
  unknown('unknown');

  const WeakerReason(this.stored);
  @override
  final String stored;

  /// Whether the trend starts afresh that day, because the reason explains
  /// what was before and says nothing about what comes.
  bool get startsAfresh => this == illOrBreak || this == onPurpose;

  /// Only while performance falls, never as a routine, and not where the
  /// reason is known to be something else.
  bool get maySuggestLighterWeek => this == sleepStressFood || this == unknown;
}

/// What can be tried for eight weeks. One at a time.
enum ProgressChange implements Stored {
  moreSets('more_sets'),
  moreWeight('more_weight'),

  /// More repetitions, or longer for an exercise in seconds.
  longerSets('longer_sets'),
  fewerSets('fewer_sets');

  const ProgressChange(this.stored);
  @override
  final String stored;
}

/// What is needed to ask about one exercise.
final class AskedExercise {
  const AskedExercise({
    required this.exerciseId,
    required this.trend,
    this.tests = const [],
    this.answers = const [],
    this.isCareful = false,
    this.hasManySets = false,
  });

  final String exerciseId;
  final Trend trend;

  /// Tests and answers of this exercise, in any order.
  final List<ProgressTest> tests;
  final List<ProgressAnswer> answers;

  /// It loads a body part that hurts.
  final bool isCareful;

  /// Its main muscle already gets "a lot" of sets.
  final bool hasManySets;
}

final class ProgressQuestion {
  const ProgressQuestion._(
    this.kind,
    this.exercise, {
    this.test,
    this.changes = const [],
  });

  final QuestionKind kind;
  final AskedExercise exercise;

  /// For [QuestionKind.testResult].
  final ProgressTest? test;

  /// For [QuestionKind.tryChange]: the first is suggested, the next ones come
  /// with "Suggest something else".
  final List<ProgressChange> changes;
}

/// The one question after a workout, or null. [exercises] are those of the
/// workout in their order, and any other with a test that is over.
///
/// A test that is over comes first, then the exercise that fell most, then the
/// first that stands still. The others wait for another workout. Where something
/// hurts the user is not asked why it goes down.
ProgressQuestion? questionAfterWorkout(
  List<AskedExercise> exercises, {
  required Moment now,
}) {
  for (final it in exercises) {
    if (!_mayAsk(QuestionKind.testResult, it, now)) continue;
    for (final test in it.tests) {
      if (test.ended == null && daysSince(test.endsDay, today: now.day) >= 0) {
        return ProgressQuestion._(QuestionKind.testResult, it, test: test);
      }
    }
  }
  final falling = [
    for (final it in exercises)
      if (it.trend.state == TrendState.falling &&
          !it.isCareful &&
          _mayAsk(QuestionKind.whyWeaker, it, now))
        it,
  ];
  if (falling.isNotEmpty) {
    return ProgressQuestion._(
      QuestionKind.whyWeaker,
      falling.reduce((a, b) => b.trend.percent < a.trend.percent ? b : a),
    );
  }
  for (final it in exercises) {
    if (it.trend.state != TrendState.flat ||
        it.tests.any((test) => isOpen(test, now) || _justEnded(test, now)) ||
        !_mayAsk(QuestionKind.tryChange, it, now)) {
      continue;
    }
    final changes = changesToTry(it);
    if (changes.isNotEmpty) {
      return ProgressQuestion._(QuestionKind.tryChange, it, changes: changes);
    }
  }
  return null;
}

/// What may be suggested for an exercise that stands still, the best first.
/// Nothing if it loads a body part that hurts. What was tried before comes
/// last.
List<ProgressChange> changesToTry(AskedExercise exercise) {
  if (exercise.isCareful) return const [];
  final newest = exercise.trend.from.lastOrNull?.best;
  // Within what the user does: long sets stay long sets (D-010), and 0 kg is
  // the own body.
  final heavier =
      (newest?.weightGrams ?? 0) == 0 || SetWord.of(newest!.reps) == .endurance
      ? ProgressChange.longerSets
      : ProgressChange.moreWeight;
  final changes = exercise.hasManySets
      ? [ProgressChange.fewerSets, heavier]
      : [ProgressChange.moreSets, heavier, ProgressChange.fewerSets];
  final tried = {for (final it in exercise.tests) it.change};
  return [
    ...changes.where((it) => !tried.contains(it.stored)),
    ...changes.where((it) => tried.contains(it.stored)),
  ];
}

bool _mayAsk(QuestionKind kind, AskedExercise it, Moment now) {
  final answers = it.answers.where((it) => it.question == kind.stored);
  final newest = newestAnswer(answers);
  if (newest == null) return true;
  // "Never again" stays, also if the clock was ahead when it was said.
  if (newest.askAgainDay == null) return false;
  final counting = newestAnswer(_notFromTheFuture(answers, now));
  if (counting == null) return true;
  final again = counting.askAgainDay;
  return again != null && daysSince(again, today: now.day) >= 0;
}

/// Whether a test runs or waits for the user's decision. One from the future
/// was started while the phone's clock was ahead. It would forbid every
/// suggestion until that day.
bool isOpen(ProgressTest test, Moment now) =>
    test.ended == null && !test.started.utc.isAfter(now.utc);

/// Whether a test still goes on. From its last day on it only waits for the
/// user's decision.
bool isRunning(ProgressTest test, Moment now) =>
    isOpen(test, now) && daysSince(test.endsDay, today: now.day) < 0;

/// After a test the next suggestion waits, so that it stands on mostly new
/// workouts.
bool _justEnded(ProgressTest test, Moment now) => switch (test.ended) {
  final ended? when !ended.utc.isAfter(now.utc) =>
    daysSince(ended.day, today: now.day) < recentDays,
  _ => false,
};

/// Stored as an answer to [QuestionKind.whyWeaker] when the user is not careful
/// any more. What was before says nothing about what comes, so the trend starts
/// afresh that day.
const painOver = 'pain_over';

/// What the user can answer to [QuestionKind.tryChange] besides trying it.
const answerFine = 'fine';

/// How long a question that was put off with "Not now" rests: until the next
/// week of training.
const putOffDays = 7;

/// An answer from the future was given while the phone's clock was ahead. Its
/// days are wrong and could silence an exercise for years.
Iterable<ProgressAnswer> _notFromTheFuture(
  Iterable<ProgressAnswer> answers,
  Moment now,
) => answers.where((it) => !it.asked.utc.isAfter(now.utc));

/// Null if there are none.
ProgressAnswer? newestAnswer(Iterable<ProgressAnswer> answers) {
  ProgressAnswer? newest;
  for (final it in answers) {
    if (newest == null || it.asked.utc.isAfter(newest.asked.utc)) newest = it;
  }
  return newest;
}

/// How long the same question about the same exercise rests after an answer.
/// It is long enough that the next one stands on mostly new workouts.
int restingDays(QuestionKind kind) => switch (kind) {
  QuestionKind.testResult || QuestionKind.whyWeaker => recentDays,
  QuestionKind.tryChange => longDays,
};

/// The day from which [trendOf] counts, or null: the newest day on which the
/// user said that a fall was on purpose, or came from being ill or a break, or
/// that nothing hurts any more.
String? countFromDay(Iterable<ProgressAnswer> answers, {required Moment now}) {
  final fresh = {
    for (final it in WeakerReason.values)
      if (it.startsAfresh) it.stored,
    painOver,
  };
  return newestAnswer(
    _notFromTheFuture(answers, now).where(
      (it) =>
          it.question == QuestionKind.whyWeaker.stored &&
          fresh.contains(it.answer),
    ),
  )?.asked.day;
}
