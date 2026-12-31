// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/exercises/known_exercise.dart';
import '../../domain/model/choices.dart';
import '../../domain/model/day.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/muscles/set_limits.dart';
import '../../domain/muscles/trained_sets.dart';
import '../../domain/plans/set_goals.dart';
import '../../domain/progress/careful.dart';
import '../../domain/progress/exercise_progress.dart';
import '../../domain/progress/open_test.dart';
import '../../domain/progress/plan_change.dart';
import '../../domain/progress/questions.dart';
import '../../domain/progress/test_result.dart';
import '../../domain/progress/trend.dart';
import '../../domain/workout/effort_rules.dart';
import '../columns.dart';
import '../database.dart';
import '../exercises/exercise_library.dart';
import '../exercises/exercise_list.dart';
import '../muscles/limits_store.dart';
import '../muscles/trained_workouts.dart';
import '../new_id.dart';
import '../plans/plan_goals.dart';
import '../plans/plan_store.dart' show Undo;
import '../tables.dart';
import 'progress_queries.dart';

/// One exercise with its test and what could be tried.
final class ExerciseToTry {
  const ExerciseToTry(
    this.progress, {
    this.test,
    this.back = const WaysBack(),
    this.hurts = false,
    this.carefulWith = const [],
    this.suggestions = const [],
    this.isTooMuch = false,
    this.setsDiffer = false,
    this.alsoTested = const [],
  });

  final ExerciseProgress progress;

  /// The one that runs or waits for the user's decision.
  final OpenTest? test;

  /// What going back from the [test] would change.
  final WaysBack back;

  /// Whether something hurts, so that nothing more is suggested.
  final bool hurts;

  /// Every part the user is careful with, also one that this exercise does not
  /// use.
  final List<BodyRegion> carefulWith;

  /// The best first. Empty during a test, where something hurts, and unless
  /// the exercise stands still.
  final List<SuggestedChange> suggestions;

  /// Whether its main muscle already gets "a lot" of sets.
  final bool isTooMuch;

  /// Whether nothing is suggested because a plan has a goal for each set.
  final bool setsDiffer;

  /// Other exercises whose test is not over.
  final List<KnownExercise> alsoTested;
}

/// A place in a plan that still has what a test put there. The plan may be in
/// the archive or the bin by now; that changes nothing, but has to be said.
typedef WayBack = ({
  ProgressTest record,
  String planName,
  bool isArchived,
  bool isInBin,
});

/// What going back from a test does.
final class WaysBack {
  const WaysBack({
    this.changes = const [],
    this.changedByUser = const [],
    this.isExact = true,
  });

  final List<WayBack> changes;

  /// The plans where the user changed these numbers since. They are left alone.
  final List<String> changedByUser;

  /// Whether every plan is then as it was before the test. Not if the user
  /// changed anything since at one of the places, or took one out of its plan.
  final bool isExact;
}

/// The question after a workout.
typedef WorkoutQuestion = ({QuestionKind kind, ExerciseGlance exercise});

/// Changes that are tried for eight weeks, and the questions about them.
/// Nothing in a plan changes but by [start] and [end], which the user asks for.
final class TestStore {
  const TestStore(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// Null if the exercise was erased for good.
  Future<ExerciseToTry?> read(String exerciseId, ExerciseList list) async {
    final now = _now();
    final progress = await _database.progressOf(exerciseId, list, now: now);
    if (progress == null) return null;
    final (tests, answers, careful) = await _database.readTogether(
      (reader) async => (
        await reader.all(ProgressTests.table),
        await reader.all(
          ProgressAnswers.table,
          where: [ProgressAnswers.exerciseId(exerciseId)],
        ),
        await reader.all(CarefulWiths.table),
      ),
    );
    final its = [...tests.where((it) => it.exerciseId == exerciseId)];
    final test = OpenTest.of(its, now: now);
    final regions = carefulRegions(careful, now: now);
    final hurts = isCarefulWith(
      progress.exercise,
      answers: answers,
      regions: regions,
    );
    if (test != null || progress.trend.state != TrendState.flat) {
      return ExerciseToTry(
        progress,
        test: test,
        back: test == null ? const WaysBack() : await _back(test),
        hurts: hurts,
        carefulWith: regions,
      );
    }
    final isTooMuch = await _hasManySets(progress.exercise, list, now);
    final places = await _placesOf(progress);
    return ExerciseToTry(
      progress,
      hurts: hurts,
      carefulWith: regions,
      isTooMuch: isTooMuch,
      setsDiffer: !hurts && haveDifferentSets(places),
      suggestions: suggestedChanges(
        changesToTry(
          AskedExercise(
            exerciseId: exerciseId,
            trend: progress.trend,
            tests: its,
            answers: answers,
            isCareful: hurts,
            hasManySets: isTooMuch,
          ),
        ),
        places: places,
        values: progress.values,
      ),
      alsoTested: [
        for (final id in {
          for (final it in tests)
            if (isOpen(it, now) && daysSince(it.endsDay, today: now.day) < 0)
              it.exerciseId,
        })
          ?await _database.knownExercise(id, list),
      ],
    );
  }

  /// Of the last two weeks, so that one full or empty week does not decide.
  Future<bool> _hasManySets(
    KnownExercise exercise,
    ExerciseList list,
    Moment now,
  ) async {
    const period = TrainedPeriod.fourteenDays;
    final limits = await _database.muscleLimits();
    final balance = trainedBalance(
      await _database.trainedWorkouts(list, now: now, weeks: period.weeks),
      period: period,
      now: now,
    );
    return exercise.musclesWith(MuscleRole.main).any((muscle) {
      final sets = balance.muscles[muscle]?.perWeek;
      return sets != null && limits.of(muscle).levelOf(sets) == MuscleLevel.lot;
    });
  }

  /// In the plans that are neither in the archive nor in the bin.
  Future<List<PlaceInPlan>> _placesOf(ExerciseProgress progress) =>
      _database.readTogether((reader) async {
        final planOf = {
          for (final row in await reader.sql(
            'SELECT DISTINCT w.id, w.plan_id FROM workout w '
            'JOIN workout_exercise e ON e.workout_id = w.id '
            'WHERE e.exercise_id = ? AND w.plan_id IS NOT NULL',
            [progress.exercise.id],
          ))
            row.value(Workouts.id): row.value(Workouts.planId),
        };
        return [
          for (final row in await reader.sql(
            'SELECT plan_exercise.*, plan.name AS plan_name '
            'FROM plan_exercise JOIN plan ON plan.id = plan_exercise.plan_id '
            'WHERE exercise_id = ? '
            'AND archived_utc_ms IS NULL AND deleted_utc_ms IS NULL '
            'ORDER BY plan.position, plan.created_utc_ms, plan.id, '
            'plan_exercise.position, plan_exercise.rowid',
            [progress.exercise.id],
          ))
            if (await reader.withGoals(PlanExercises.table.recordOf(row)) case (
              row: final place,
              :final goals,
            ))
              PlaceInPlan(
                place,
                goals: goals,
                planName: row.value(_planName),
                done: [
                  for (final it in progress.values.reversed)
                    if (planOf[it.workoutId] == place.planId) it,
                ],
              ),
        ];
      });

  /// Changes the plans as [wanted] says and starts the eight weeks. Null, and
  /// nothing is changed, if the plans are not as the user saw them any more or
  /// if another test of the exercise has begun.
  Future<Undo?> start(String exerciseId, SuggestedChange wanted) {
    final now = _now();
    final ids = [for (final _ in wanted.places) newId()];
    return _database.write((writer) async {
      final tests = await _testsOf(writer, exerciseId);
      if (tests.any((it) => isOpen(it, now))) return null;
      final rows = <PlanRow>[];
      for (final PlaceChange(:place) in wanted.places) {
        if (place == null) continue;
        final row = await writer.one(PlanExercises.table, place.row.id);
        if (row == null) return null;
        final found = await writer.withGoals(row);
        // The second is only for a suggestion that didn't come from here.
        if (!found.goals.isSameAs(place.goals) || found.goals.differ) {
          return null;
        }
        final plan = (await writer.one(Plans.table, row.planId))!;
        if (plan.archived != null || plan.deletion != null) return null;
        rows.add(found);
      }
      for (final it in tests) {
        // Started while the phone's clock was ahead, so it would begin a
        // second time one day.
        if (it.ended == null) {
          await writer.change(ProgressTests.table, it.id, [
            ProgressTests.ended(now),
            ProgressTests.decision(TestDecision.wrongClock.stored),
          ]);
        }
      }
      for (final (index, it) in wanted.places.indexed) {
        final PlaceChange(:place, :before, :after) = it;
        await writer.add(
          ProgressTests.table,
          ProgressTest(
            id: ids[index],
            exerciseId: exerciseId,
            planExerciseId: place?.row.id,
            change: wanted.change.stored,
            // The plan's own numbers, so that going back is really back.
            setsBefore: before.sets,
            before: before.effort,
            setsAfter: after.sets,
            after: after.effort,
            started: now,
            endsDay: endOfTest(now.day),
          ),
        );
        if (place == null) continue;
        await _setNumbers(
          writer,
          place.row.id,
          sets: before.sets == after.sets ? null : after.sets,
          effort: before.effort.isSameAs(after.effort) ? null : after.effort,
          changed: now.utc,
        );
      }
      return () => _database.write((writer) async {
        for (final id in ids) {
          final test = await writer.one(ProgressTests.table, id);
          if (test == null || test.ended != null) continue;
          final old = rows
              .where((it) => it.row.id == test.planExerciseId)
              .firstOrNull;
          await _putBack(writer, test, old);
          await writer.erase(ProgressTests.table, id);
        }
      });
    });
  }

  Future<WaysBack> _back(OpenTest test) => _database.readTogether((
    reader,
  ) async {
    final changes = <WayBack>[];
    final changedByUser = <String>[];
    var isExact = true;
    for (final record in test.records) {
      final id = record.planExerciseId;
      final row = id == null ? null : await reader.one(PlanExercises.table, id);
      if (row == null) {
        isExact = false;
        continue;
      }
      final (row: _, :goals) = await reader.withGoals(row);
      isExact = isExact && record.isAllOf(goals);
      final plan = (await reader.one(Plans.table, row.planId))!;
      if (record.isStillIn(goals)) {
        changes.add((
          record: record,
          planName: plan.name,
          isArchived: plan.archived != null,
          isInBin: plan.deletion != null,
        ));
      } else {
        changedByUser.add(plan.name);
      }
    }
    return WaysBack(
      changes: changes,
      changedByUser: changedByUser,
      isExact: isExact,
    );
  });

  /// Ends [test] with what the user decided. [outcome] is what was shown, or
  /// null if it was stopped before its end.
  Future<Undo> end(
    OpenTest test, {
    required bool goBack,
    TestOutcome? outcome,
  }) {
    final now = _now();
    return _database.write((writer) async {
      final changed = <(ProgressTest, PlanRow?)>[];
      for (final ProgressTest(:id) in test.records) {
        final record = await writer.one(ProgressTests.table, id);
        if (record == null || record.ended != null) continue;
        await writer.change(ProgressTests.table, id, [
          ProgressTests.ended(now),
          ProgressTests.result(outcome?.stored),
          ProgressTests.decision(
            (goBack ? TestDecision.back : TestDecision.keep).stored,
          ),
        ]);
        final row = !goBack || record.planExerciseId == null
            ? null
            : await writer.one(PlanExercises.table, record.planExerciseId!);
        final found = row == null ? null : await writer.withGoals(row);
        if (found != null && record.isStillIn(found.goals)) {
          await _setNumbers(
            writer,
            found.row.id,
            sets: record.setsBack,
            effort: record.effortBack,
            changed: now.utc,
          );
          changed.add((record, found));
        } else {
          changed.add((record, null));
        }
      }
      return () => _database.write((writer) async {
        for (final (record, old) in changed) {
          if (await writer.one(ProgressTests.table, record.id) == null) {
            continue;
          }
          await writer.change(ProgressTests.table, record.id, [
            ProgressTests.ended(null),
            ProgressTests.result(null),
            ProgressTests.decision(null),
          ]);
          if (old == null) continue;
          final row = await writer.one(PlanExercises.table, old.row.id);
          if (row == null) continue;
          final left = SetGoals.same(
            record.setsBack ?? old.goals.sets,
            record.effortBack ?? old.goals.target,
          );
          // What the user did after that is newer.
          if (!(await writer.withGoals(row)).goals.isSameAs(left)) continue;
          await _setNumbers(
            writer,
            row.id,
            sets: old.goals.sets,
            effort: old.goals.target,
            changed: old.row.numbersChanged,
          );
        }
      });
    });
  }

  /// What to ask when this workout is done, or null.
  Future<WorkoutQuestion?> questionAfter(
    String workoutId,
    ExerciseList list,
  ) async {
    final now = _now();
    final (done, tests, answers, careful) = await _database.readTogether(
      (reader) async => (
        [
          for (final row in await reader.sql(
            'SELECT e.exercise_id FROM workout_exercise e '
            'JOIN logged_set s ON s.workout_exercise_id = e.id '
            'WHERE e.workout_id = ? AND e.exercise_id IS NOT NULL '
            'AND s.deleted_utc_ms IS NULL '
            'AND coalesce(s.warmup_by_user, s.is_warmup) = 0 '
            'GROUP BY e.exercise_id ORDER BY min(e.position)',
            [workoutId],
          ))
            row.value(const Field<String>('exercise_id')),
        ],
        await reader.all(ProgressTests.table),
        await reader.all(ProgressAnswers.table),
        await reader.all(CarefulWiths.table),
      ),
    );
    final glances = {
      for (final it in await _database.progressOfAll(list, now: now))
        it.exercise.id: it,
    };
    final ids = {
      ...done,
      for (final it in tests)
        if (OpenTest.of([it], now: now)?.isOver(now) ?? false) it.exerciseId,
    };
    final regions = carefulRegions(careful, now: now);
    final askable = [
      for (final id in ids)
        if (glances[id] case final glance?)
          if ([...answers.where((it) => it.exerciseId == id)] case final its)
            AskedExercise(
              exerciseId: id,
              trend: glance.trend,
              tests: [...tests.where((it) => it.exerciseId == id)],
              answers: its,
              isCareful: isCarefulWith(
                glance.exercise,
                answers: its,
                regions: regions,
              ),
            ),
    ];
    while (true) {
      final question = questionAfterWorkout(askable, now: now);
      if (question == null) return null;
      final id = question.exercise.exerciseId;
      if (question.kind != QuestionKind.tryChange ||
          (await read(id, list))!.suggestions.isNotEmpty) {
        return (kind: question.kind, exercise: glances[id]!);
      }
      // There is nothing to try here, such as where the sets differ. That must
      // not keep the question about another exercise away for ever.
      askable.remove(question.exercise);
    }
  }

  /// "I'm fine with this": no question about it for three months.
  Future<void> isFine(String exerciseId) => _answer(
    QuestionKind.tryChange,
    exerciseId,
    answer: answerFine,
    days: restingDays(QuestionKind.tryChange),
  );

  /// "Not now".
  Future<void> putOff(QuestionKind kind, String exerciseId) =>
      _answer(kind, exerciseId, answer: null, days: putOffDays);

  Future<void> _answer(
    QuestionKind kind,
    String exerciseId, {
    required String? answer,
    required int days,
  }) {
    final now = _now();
    final id = newId();
    return _database.write(
      (writer) => writer.add(
        ProgressAnswers.table,
        ProgressAnswer(
          id: id,
          exerciseId: exerciseId,
          question: kind.stored,
          answer: answer,
          asked: now,
          askAgainDay: dayAfter(now.day, days),
        ),
      ),
    );
  }

  static const _planName = Field<String>('plan_name');

  static Future<List<ProgressTest>> _testsOf(
    Reader reader,
    String exerciseId,
  ) => reader.all(
    ProgressTests.table,
    where: [ProgressTests.exerciseId(exerciseId)],
  );

  /// The place as it was before [test], unless the user changed it since.
  static Future<void> _putBack(
    Writer writer,
    ProgressTest test,
    PlanRow? old,
  ) async {
    if (old == null) return;
    final row = await writer.one(PlanExercises.table, old.row.id);
    if (row == null) return;
    if (!test.isStillIn((await writer.withGoals(row)).goals)) return;
    await _setNumbers(
      writer,
      row.id,
      sets: test.setsBack == null ? null : old.goals.sets,
      effort: test.effortBack == null ? null : old.goals.target,
      changed: old.row.numbersChanged,
    );
  }

  /// Null leaves the number as it is. Only for a place where all sets are the
  /// same, see [TestChange.isStillIn]. [changed] goes with the [effort]: from
  /// then on the plan counts more than the last workout.
  ///
  /// A friend's place where the user never trained the exercise keeps its mark
  /// instead: only the test changed it, so its weight is still not the user's
  /// and going back leaves nothing behind. It needs no time, a workout there
  /// starts from the plan anyway. Where he did train it, only the time brings
  /// the new numbers into the next workout, also after going back.
  static Future<void> _setNumbers(
    Writer writer,
    String id, {
    required int? sets,
    required Effort? effort,
    required DateTime? changed,
  }) async {
    if (sets == null && effort == null) return;
    final row = (await writer.one(PlanExercises.table, id))!;
    await writer.setGoals(
      id,
      SetGoals.same(sets ?? row.sets, effort ?? row.target),
    );
    if (effort != null &&
        !(row.hasFriendsWeight && !await _isTrained(writer, row))) {
      await writer.change(PlanExercises.table, id, [
        PlanExercises.numbersChanged(changed),
      ]);
    }
  }

  /// Whether a workout with this plan could be the last time of the exercise,
  /// now or later: one that still runs, or whose sets are in the bin, counts.
  static Future<bool> _isTrained(Reader reader, PlanExercise place) async {
    final found = await reader.sql(
      'SELECT 1 FROM workout w '
      'JOIN workout_exercise e ON e.workout_id = w.id '
      "WHERE w.plan_id = ? AND e.exercise_id = ? AND (w.state <> 'finished' "
      'OR EXISTS (SELECT 1 FROM logged_set s '
      'WHERE s.workout_exercise_id = e.id)) LIMIT 1',
      [place.planId, place.exerciseId],
    );
    return found.isNotEmpty;
  }
}
