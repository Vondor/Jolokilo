// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/exercises/known_exercise.dart';
import '../../domain/model/day.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/progress/careful.dart';
import '../../domain/progress/questions.dart';
import '../columns.dart';
import '../database.dart';
import '../exercises/exercise_library.dart';
import '../exercises/exercise_list.dart';
import '../new_id.dart';
import '../plans/plan_store.dart' show Undo;
import '../tables.dart';

/// A place of the exercise in a plan that is in use.
typedef PlanPlace = ({String id, String planName});

/// What the page about pain shows.
final class CarefulView {
  const CarefulView({
    required this.regions,
    required this.exercises,
    this.exercise,
    this.hurts = false,
    this.places = const [],
  });

  final List<BodyRegion> regions;

  /// Those the user has done or has in a plan in use, and for which nothing
  /// more is suggested. [exercise] comes first if it is one of them, then the
  /// one done last.
  final List<KnownExercise> exercises;

  /// The one the page was opened from. Null from the settings, or if it was
  /// erased.
  final KnownExercise? exercise;

  /// Whether the app is careful with [exercise].
  final bool hurts;

  /// Where [exercise] stands in the plans that are in use.
  final List<PlanPlace> places;
}

/// The user's answers to "Do you know why?", and where something hurts. No plan
/// is changed here.
final class CarefulStore {
  const CarefulStore(this._database, {this._now = Moment.now});

  final JolokiloDatabase _database;
  final Moment Function() _now;

  /// The parts the user is careful with today.
  Future<List<BodyRegion>> regions() async =>
      carefulRegions(await _database.read.all(CarefulWiths.table), now: _now());

  Future<CarefulView> read(ExerciseList list, {String? exerciseId}) async {
    final now = _now();
    final (careful, answers, order, places) = await _database.readTogether(
      (reader) async => (
        await reader.all(CarefulWiths.table),
        await reader.all(
          ProgressAnswers.table,
          where: [ProgressAnswers.question(QuestionKind.whyWeaker.stored)],
        ),
        [
          for (final row in await reader.sql(
            'SELECT exercise_id, max(done) AS done FROM ('
            'SELECT e.exercise_id, w.started_utc_ms AS done '
            'FROM workout_exercise e JOIN workout w ON w.id = e.workout_id '
            'WHERE w.deleted_utc_ms IS NULL AND e.exercise_id IS NOT NULL '
            'UNION ALL SELECT x.exercise_id, 0 FROM plan_exercise x '
            'JOIN plan p ON p.id = x.plan_id '
            'WHERE p.archived_utc_ms IS NULL AND p.deleted_utc_ms IS NULL'
            ') GROUP BY exercise_id ORDER BY done DESC, exercise_id',
          ))
            row.value(const Field<String>('exercise_id')),
        ],
        [
          if (exerciseId != null)
            for (final row in await reader.sql(
              'SELECT x.id, p.name AS plan_name '
              'FROM plan_exercise x JOIN plan p ON p.id = x.plan_id '
              'WHERE x.exercise_id = ? '
              'AND p.archived_utc_ms IS NULL AND p.deleted_utc_ms IS NULL '
              'ORDER BY p.position, p.created_utc_ms, p.id, x.position, x.rowid',
              [exerciseId],
            ))
              (
                id: row.value(PlanExercises.id),
                planName: row.value(const Field<String>('plan_name')),
              ),
        ],
      ),
    );
    final regions = carefulRegions(careful, now: now);
    bool isCareful(KnownExercise it) => isCarefulWith(
      it,
      answers: answers.where((answer) => answer.exerciseId == it.id),
      regions: regions,
    );
    final known = {
      for (final it in await _database.knownExercises(list)) it.id: it,
    };
    final exercise = exerciseId == null
        ? null
        : await _database.knownExercise(exerciseId, list);
    final hurts = exercise != null && isCareful(exercise);
    return CarefulView(
      regions: regions,
      exercises: [
        if (hurts) exercise,
        for (final id in order)
          if (known[id] case final it? when id != exerciseId && isCareful(it))
            it,
      ],
      exercise: exercise,
      hurts: hurts,
      places: places,
    );
  }

  /// From now on the app is careful with [region]. [exerciseId] is where the
  /// user noticed it.
  Future<void> careFor(BodyRegion region, {String? exerciseId}) {
    final now = _now();
    return _database.write((writer) async {
      final rows = await writer.all(CarefulWiths.table);
      if (!carefulRegions(rows, now: now).contains(region)) {
        await writer.add(
          CarefulWiths.table,
          CarefulWith(id: newId(), region: region.stored, sinceDay: now.day),
        );
      }
      if (exerciseId != null) await _hurts(writer, exerciseId, now);
    });
  }

  /// [region] is fine again. For exercises where the user had named pain the
  /// trend then starts afresh, see [isPainOver]. What was only entered today is
  /// taken back as if it had not been there.
  Future<void> fineAgain(BodyRegion region, ExerciseList list) async {
    final now = _now();
    final known = {
      for (final it in await _database.knownExercises(list)) it.id: it,
    };
    await _database.write((writer) async {
      for (final it in await writer.all(CarefulWiths.table)) {
        final isOpen =
            it.untilDay == null || daysSince(it.untilDay!, today: now.day) <= 0;
        if (!isOpen || BodyRegion.of(it.region) != region) continue;
        // One from today, or from a clock that was ahead, lasted no day.
        if (daysSince(it.sinceDay, today: now.day) <= 0) {
          await writer.erase(CarefulWiths.table, it.id);
        } else {
          await writer.change(CarefulWiths.table, it.id, [
            CarefulWiths.untilDay(dayAfter(now.day, -1)),
          ]);
        }
      }
      final left = carefulRegions(
        await writer.all(CarefulWiths.table),
        now: now,
      );
      final byExercise = <String, List<ProgressAnswer>>{};
      for (final it in await writer.all(
        ProgressAnswers.table,
        where: [ProgressAnswers.question(QuestionKind.whyWeaker.stored)],
      )) {
        if (it.exerciseId case final id?) (byExercise[id] ??= []).add(it);
      }
      for (final MapEntry(key: id, value: answers) in byExercise.entries) {
        final exercise = known[id];
        if (!hurtsHere(answers)) continue;
        if (exercise == null
            ? left.isNotEmpty
            : !isPainOver(exercise, ended: region, left: left)) {
          continue;
        }
        for (final it in answers) {
          if (it.answer == WeakerReason.pain.stored &&
              daysSince(it.asked.day, today: now.day) <= 0) {
            await writer.erase(ProgressAnswers.table, it.id);
          }
        }
        if (hurtsHere(answers.where((it) => it.asked.day != now.day))) {
          await _add(writer, id, painOver, now, days: 0);
        }
      }
    });
  }

  /// The user is careful already, and now says that it hurts here, too.
  Future<void> hurts(String exerciseId) {
    final now = _now();
    return _database.write((writer) => _hurts(writer, exerciseId, now));
  }

  /// Any other answer to "Do you know why?". It rests for six weeks then.
  Future<Undo> answer(String exerciseId, WeakerReason reason) {
    final now = _now();
    return _database.write((writer) async {
      final id = await _add(writer, exerciseId, reason.stored, now);
      return () =>
          _database.write((writer) => writer.erase(ProgressAnswers.table, id));
    });
  }

  static Future<void> _hurts(
    Writer writer,
    String exerciseId,
    Moment now,
  ) async {
    final answers = await writer.all(
      ProgressAnswers.table,
      where: [ProgressAnswers.exerciseId(exerciseId)],
    );
    if (hurtsHere(answers)) return;
    await _add(writer, exerciseId, WeakerReason.pain.stored, now);
  }

  static Future<String> _add(
    Writer writer,
    String exerciseId,
    String answer,
    Moment now, {
    int? days,
  }) async {
    final id = newId();
    await writer.add(
      ProgressAnswers.table,
      ProgressAnswer(
        id: id,
        exerciseId: exerciseId,
        question: QuestionKind.whyWeaker.stored,
        answer: answer,
        asked: now,
        askAgainDay: dayAfter(
          now.day,
          days ?? restingDays(QuestionKind.whyWeaker),
        ),
      ),
    );
    return id;
  }
}
