// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/exercises/known_exercise.dart';
import '../../domain/model/choices.dart';
import '../../domain/model/day.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/muscles/set_limits.dart';
import '../../domain/muscles/trained_sets.dart';
import '../../domain/progress/careful.dart';
import '../../domain/progress/questions.dart';
import '../../domain/progress/too_much.dart';
import '../../domain/progress/trend.dart';
import '../database.dart';
import '../exercises/exercise_library.dart';
import '../exercises/exercise_list.dart';
import '../new_id.dart';
import '../plans/plan_store.dart' show Undo;
import '../tables.dart';
import 'progress_queries.dart';

/// What the hint "Maybe too much" is decided from. What it says depends on the
/// day, so a page asks again when another one begins.
final class TooMuchFacts {
  const TooMuchFacts._(
    this._workouts,
    this._limits,
    this._trends,
    this._answers,
    this._careful,
    this._tests,
  );

  final List<TrainedWorkout> _workouts;
  final MuscleLimits _limits;
  final Map<String, Trend> _trends;
  final List<ProgressAnswer> _answers;
  final List<CarefulWith> _careful;

  /// With what they are about.
  final List<(ProgressTest, KnownExercise)> _tests;

  TooMuch? hint(Moment now) {
    final regions = carefulRegions(_careful, now: now);
    return maybeTooMuch(
      _workouts,
      _limits,
      trends: _trends,
      isCareful: (KnownExercise it) => isCarefulWith(
        it,
        answers: _answers.where((answer) => answer.exerciseId == it.id),
        regions: regions,
      ),
      tested: [
        for (final (test, exercise) in _tests)
          if (isRunning(test, now)) exercise,
      ],
      answers: _answers,
      now: now,
    );
  }

  LighterWeek? lighterWeek(Moment now) => lighterWeekNow(_answers, now: now);
}

/// The hint "Maybe too much" and what the user says to it. No plan is changed
/// here.
final class TooMuchStore {
  const TooMuchStore(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// [workouts] are those of the last [weeksForTooMuch] weeks or more.
  Future<TooMuchFacts> read(
    ExerciseList list, {
    required List<TrainedWorkout> workouts,
    required MuscleLimits limits,
  }) async {
    final now = _now();
    final (answers, careful, tests) = await _database.readTogether(
      (reader) async => (
        await reader.all(ProgressAnswers.table),
        await reader.all(CarefulWiths.table),
        await reader.all(ProgressTests.table),
      ),
    );
    // Most people never get so far, and then nothing more is read.
    final isNever = musclesOverLimit(workouts, limits, now: now).isEmpty;
    return TooMuchFacts._(
      workouts,
      limits,
      isNever
          ? const {}
          : {
              for (final it in await _database.progressOfAll(list, now: now))
                it.exercise.id: it.trend,
            },
      answers,
      careful,
      [
        if (!isNever)
          for (final it in tests)
            if (isRunning(it, now))
              if (await _database.knownExercise(it.exerciseId, list)
                  case final exercise?)
                (it, exercise),
      ],
    );
  }

  /// The lighter week that is on, or null.
  Future<LighterWeek?> lighterWeek() async => lighterWeekNow(
    await _database.read.all(
      ProgressAnswers.table,
      where: [ProgressAnswers.question(tooMuchQuestion)],
    ),
    now: _now(),
  );

  /// [answer] is `answerFine` or [answerLighterWeek].
  Future<Undo> answer(TrainedMuscle muscle, String answer) {
    final now = _now();
    final id = newId();
    return _database.write((writer) async {
      await writer.add(
        ProgressAnswers.table,
        ProgressAnswer(
          id: id,
          muscle: muscle,
          question: tooMuchQuestion,
          answer: answer,
          asked: now,
          askAgainDay: dayAfter(now.day, restingAfter(answer)),
        ),
      );
      return () =>
          _database.write((writer) => writer.erase(ProgressAnswers.table, id));
    });
  }

  /// The hint rests as long as after a whole week.
  Future<Undo> endEarly(LighterWeek week) {
    Future<void> set(String answer) => _database.write(
      (writer) => writer.change(ProgressAnswers.table, week.answerId, [
        ProgressAnswers.answer(answer),
      ]),
    );
    return set(answerLighterWeekEnded).then(
      (_) =>
          () => set(answerLighterWeek),
    );
  }
}
