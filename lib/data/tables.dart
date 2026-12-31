// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Every table: its fields, and how a record becomes a row and back. The
/// layout itself is in `layout_v1.dart` and those after it, its description in
/// `docs/DATA_FORMAT.md`.
library;

import '../domain/model/choices.dart';
import '../domain/model/moment.dart';
import '../domain/model/records.dart';
import 'columns.dart';

/// How records of type [T] are stored.
final class RecordTable<T> {
  const RecordTable(
    this.name, {
    required this._read,
    required this._write,
    this.key = 'id',
    this.hasBin = false,
  });

  final String name;

  /// The column that names a row, or the owner for tables without own ids.
  final String key;

  /// Whether rows can be in the bin. Such rows are left out when reading,
  /// unless asked for.
  final bool hasBin;

  final T Function(Row row) _read;
  final List<Columns> Function(T record) _write;

  T recordOf(Row row) => _read(row);

  /// All columns of [record].
  Columns columnsOf(T record) => mergeColumns(_write(record));
}

/// Every table that holds records, owners before what belongs to them. The
/// one table missing here is `setting`.
final recordTables = <RecordTable<Object?>>[
  Exercises.table,
  MuscleUses.ofExercises,
  Folders.table,
  Plans.table,
  PlanExercises.table,
  SetGoalRows.ofPlans,
  Workouts.table,
  WorkoutExercises.table,
  MuscleUses.ofWorkouts,
  SetGoalRows.ofWorkouts,
  LoggedSets.table,
  RunningRests.table,
  CardioEntries.table,
  BodyParts.table,
  Measurements.table,
  ProgressTests.table,
  ProgressAnswers.table,
  CarefulWiths.table,
  BackupRuns.table,
];

abstract final class Exercises {
  static const id = Field<String>('id');
  static const ownName = Field<String?>('own_name');
  static const kind = ChoiceField<ExerciseKind>('kind');
  static const equipment = Field<String?>('equipment');
  static const checkState = ChoiceField<CheckState?>('check_state');
  static const deletion = DeletionField();

  static final table = RecordTable<Exercise>(
    'exercise',
    hasBin: true,
    read: (row) => Exercise(
      id: row.value(id),
      ownName: row.value(ownName),
      kind: row.choice(kind, ExerciseKind.values),
      equipment: row.value(equipment),
      checkState: row.choiceOrNull(checkState, CheckState.values),
      deletion: row.deletion,
    ),
    write: (it) => [
      id(it.id),
      ownName(it.ownName),
      kind(it.kind),
      equipment(it.equipment),
      checkState(it.checkState),
      deletion(it.deletion),
    ],
  );
}

abstract final class MuscleUses {
  static const muscle = ChoiceField<TrainedMuscle>('muscle');
  static const role = ChoiceField<MuscleRole>('role');

  static final ofExercises = _table('exercise_muscle', 'exercise_id');
  static final ofWorkouts = _table(
    'workout_exercise_muscle',
    'workout_exercise_id',
  );

  static RecordTable<MuscleUse> _table(String name, String owner) =>
      RecordTable(
        name,
        key: owner,
        read: (row) => MuscleUse(
          row.value(Field(owner)),
          row.choice(muscle, TrainedMuscle.values),
          row.choice(role, MuscleRole.values),
        ),
        write: (it) => [
          Field<String>(owner)(it.ownerId),
          muscle(it.muscle),
          role(it.role),
        ],
      );
}

abstract final class Folders {
  static const id = Field<String>('id');
  static const name = Field<String>('name');
  static const position = Field<int>('position');
  static const isCurrent = FlagField<bool>('is_current');
  static const deletion = DeletionField();

  static final table = RecordTable<Folder>(
    'folder',
    hasBin: true,
    read: (row) => Folder(
      id: row.value(id),
      name: row.value(name),
      position: row.value(position),
      isCurrent: row.flag(isCurrent),
      deletion: row.deletion,
    ),
    write: (it) => [
      id(it.id),
      name(it.name),
      position(it.position),
      isCurrent(it.isCurrent),
      deletion(it.deletion),
    ],
  );
}

abstract final class Plans {
  static const id = Field<String>('id');
  static const folderId = Field<String?>('folder_id');
  static const name = Field<String>('name');
  static const position = Field<int>('position');
  static const timesPerWeek = Field<int>('times_per_week');
  static const created = InstantField<DateTime>('created_utc_ms');
  static const archived = InstantField<DateTime?>('archived_utc_ms');
  static const deletion = DeletionField();

  static final table = RecordTable<Plan>(
    'plan',
    hasBin: true,
    read: (row) => Plan(
      id: row.value(id),
      folderId: row.value(folderId),
      name: row.value(name),
      position: row.value(position),
      timesPerWeek: row.value(timesPerWeek),
      created: row.instant(created),
      archived: row.instant(archived),
      deletion: row.deletion,
    ),
    write: (it) => [
      id(it.id),
      folderId(it.folderId),
      name(it.name),
      position(it.position),
      timesPerWeek(it.timesPerWeek),
      created(it.created),
      archived(it.archived),
      deletion(it.deletion),
    ],
  );
}

abstract final class PlanExercises {
  static const id = Field<String>('id');
  static const planId = Field<String>('plan_id');
  static const exerciseId = Field<String>('exercise_id');
  static const position = Field<int>('position');
  static const sets = Field<int>('sets');
  static const target = EffortField('weight_g', 'reps', 'duration_s');
  static const restSeconds = Field<int>('rest_s');
  static const weightInAllPlans = FlagField<bool>('weight_in_all_plans');

  /// The name in the file is older than what it holds: also a change of the
  /// repetitions or seconds alone.
  static const numbersChanged = InstantField<DateTime?>(
    'weight_changed_utc_ms',
  );

  static final table = RecordTable<PlanExercise>(
    'plan_exercise',
    read: (row) => PlanExercise(
      id: row.value(id),
      planId: row.value(planId),
      exerciseId: row.value(exerciseId),
      position: row.value(position),
      sets: row.value(sets),
      target: row.effort(target),
      restSeconds: row.value(restSeconds),
      weightInAllPlans: row.flag(weightInAllPlans),
      numbersChanged: row.instant(numbersChanged),
    ),
    write: (it) => [
      id(it.id),
      planId(it.planId),
      exerciseId(it.exerciseId),
      position(it.position),
      sets(it.sets),
      target(it.target),
      restSeconds(it.restSeconds),
      weightInAllPlans(it.weightInAllPlans),
      numbersChanged(it.numbersChanged),
    ],
  );
}

abstract final class SetGoalRows {
  static const position = Field<int>('position');
  static const goal = EffortField('weight_g', 'reps', 'duration_s');

  static final ofPlans = _table('plan_set_goal', 'plan_exercise_id');
  static final ofWorkouts = _table('workout_set_goal', 'workout_exercise_id');

  static RecordTable<SetGoal> _table(String name, String owner) => RecordTable(
    name,
    key: owner,
    read: (row) =>
        SetGoal(row.value(Field(owner)), row.value(position), row.effort(goal)),
    write: (it) => [
      Field<String>(owner)(it.ownerId),
      position(it.position),
      goal(it.goal),
    ],
  );
}

/// The end of a workout and its state are one thing: a workout runs until it
/// has an end.
final class EndField {
  const EndField();
  static const _moment = MomentField<Moment?>('ended');
  Columns call(Moment? value) => {
    ..._moment(value),
    'state':
        (value == null ? WorkoutState.running : WorkoutState.finished).stored,
  };
}

abstract final class Workouts {
  static const id = Field<String>('id');
  static const planId = Field<String?>('plan_id');
  static const folderId = Field<String?>('folder_id');
  static const planName = Field<String?>('plan_name');
  static const folderName = Field<String?>('folder_name');
  static const started = MomentField<Moment>('started');
  static const ended = EndField();
  static const note = Field<String?>('note');
  static const deletion = DeletionField();

  static final table = RecordTable<Workout>(
    'workout',
    hasBin: true,
    read: (row) => Workout(
      id: row.value(id),
      planId: row.value(planId),
      folderId: row.value(folderId),
      planName: row.value(planName),
      folderName: row.value(folderName),
      started: row.moment(started),
      ended: row.moment(EndField._moment),
      note: row.value(note),
      deletion: row.deletion,
    ),
    write: (it) => [
      id(it.id),
      planId(it.planId),
      folderId(it.folderId),
      planName(it.planName),
      folderName(it.folderName),
      started(it.started),
      ended(it.ended),
      note(it.note),
      deletion(it.deletion),
    ],
  );
}

final class PlannedField {
  const PlannedField();
  static const _sets = Field<int?>('planned_sets');
  static const _rest = Field<int?>('planned_rest_s');
  static const _target = EffortField(
    'planned_weight_g',
    'planned_reps',
    'planned_duration_s',
  );
  static const _changed = InstantField<DateTime?>(
    'planned_weight_changed_utc_ms',
  );

  Columns call(PlannedCopy? value) => {
    ..._sets(value?.sets),
    ..._rest(value?.restSeconds),
    ..._target(value?.target ?? const Effort()),
    ..._changed(value?.numbersChanged),
  };

  PlannedCopy? read(Row row) => switch (row.value(_sets)) {
    null => null,
    final sets => PlannedCopy(
      sets: sets,
      target: row.effort(_target),
      restSeconds: row.value(_rest)!,
      numbersChanged: row.instant(_changed),
    ),
  };
}

abstract final class WorkoutExercises {
  static const id = Field<String>('id');
  static const workoutId = Field<String>('workout_id');
  static const exerciseId = Field<String?>('exercise_id');
  static const exerciseName = Field<String>('exercise_name');
  static const kind = ChoiceField<ExerciseKind>('kind');
  static const position = Field<int>('position');
  static const planned = PlannedField();
  static const note = Field<String?>('note');

  static final table = RecordTable<WorkoutExercise>(
    'workout_exercise',
    read: (row) => WorkoutExercise(
      id: row.value(id),
      workoutId: row.value(workoutId),
      exerciseId: row.value(exerciseId),
      exerciseName: row.value(exerciseName),
      kind: row.choice(kind, ExerciseKind.values),
      position: row.value(position),
      planned: planned.read(row),
      note: row.value(note),
    ),
    write: (it) => [
      id(it.id),
      workoutId(it.workoutId),
      exerciseId(it.exerciseId),
      exerciseName(it.exerciseName),
      kind(it.kind),
      position(it.position),
      planned(it.planned),
      note(it.note),
    ],
  );
}

abstract final class LoggedSets {
  static const id = Field<String>('id');
  static const workoutExerciseId = Field<String>('workout_exercise_id');
  static const position = Field<int>('position');
  static const done = EffortField('weight_g', 'reps', 'duration_s');
  static const logged = MomentField<Moment>('logged');
  static const isWarmup = FlagField<bool>('is_warmup');
  static const warmupByUser = FlagField<bool?>('warmup_by_user');
  static const note = Field<String?>('note');
  static const from = ChoiceField<LoggedFrom>('logged_from');
  static const deletion = DeletionField();

  static final table = RecordTable<LoggedSet>(
    'logged_set',
    hasBin: true,
    read: (row) => LoggedSet(
      id: row.value(id),
      workoutExerciseId: row.value(workoutExerciseId),
      position: row.value(position),
      done: row.effort(done),
      logged: row.moment(logged),
      isWarmup: row.flag(isWarmup),
      warmupByUser: row.flag(warmupByUser),
      note: row.value(note),
      from: row.choice(from, LoggedFrom.values),
      deletion: row.deletion,
    ),
    write: (it) => [
      id(it.id),
      workoutExerciseId(it.workoutExerciseId),
      position(it.position),
      done(it.done),
      logged(it.logged),
      isWarmup(it.isWarmup),
      warmupByUser(it.warmupByUser),
      note(it.note),
      from(it.from),
      deletion(it.deletion),
    ],
  );
}

abstract final class RunningRests {
  static const workoutId = Field<String>('workout_id');
  static const setId = Field<String>('logged_set_id');
  static const started = InstantField<DateTime>('started_utc_ms');
  static const ends = InstantField<DateTime>('ends_utc_ms');

  static final table = RecordTable<RunningRest>(
    'running_rest',
    key: 'workout_id',
    read: (row) => RunningRest(
      workoutId: row.value(workoutId),
      setId: row.value(setId),
      started: row.instant(started),
      ends: row.instant(ends),
    ),
    write: (it) => [
      workoutId(it.workoutId),
      setId(it.setId),
      started(it.started),
      ends(it.ends),
    ],
  );
}

abstract final class CardioEntries {
  static const id = Field<String>('id');
  static const activity = Field<String>('activity');
  static const when = MomentField<Moment>('done');
  static const durationSeconds = Field<int>('duration_s');
  static const distanceMetres = Field<int?>('distance_m');
  static const note = Field<String?>('note');
  static const deletion = DeletionField();

  static final table = RecordTable<CardioEntry>(
    'cardio_entry',
    hasBin: true,
    read: (row) => CardioEntry(
      id: row.value(id),
      activity: row.value(activity),
      when: row.moment(when),
      durationSeconds: row.value(durationSeconds),
      distanceMetres: row.value(distanceMetres),
      note: row.value(note),
      deletion: row.deletion,
    ),
    write: (it) => [
      id(it.id),
      activity(it.activity),
      when(it.when),
      durationSeconds(it.durationSeconds),
      distanceMetres(it.distanceMetres),
      note(it.note),
      deletion(it.deletion),
    ],
  );
}

abstract final class BodyParts {
  static const id = Field<String>('id');
  static const ownName = Field<String?>('own_name');
  static const unit = ChoiceField<BodyUnit>('unit');
  static const position = Field<int>('position');
  static const deletion = DeletionField();

  static final table = RecordTable<BodyPart>(
    'body_part',
    hasBin: true,
    read: (row) => BodyPart(
      id: row.value(id),
      ownName: row.value(ownName),
      unit: row.choice(unit, BodyUnit.values),
      position: row.value(position),
      deletion: row.deletion,
    ),
    write: (it) => [
      id(it.id),
      ownName(it.ownName),
      unit(it.unit),
      position(it.position),
      deletion(it.deletion),
    ],
  );
}

abstract final class Measurements {
  static const id = Field<String>('id');
  static const bodyPartId = Field<String>('body_part_id');
  static const measured = Field<int>('value');
  static const when = MomentField<Moment>('measured');
  static const deletion = DeletionField();

  static final table = RecordTable<Measurement>(
    'measurement',
    hasBin: true,
    read: (row) => Measurement(
      id: row.value(id),
      bodyPartId: row.value(bodyPartId),
      value: row.value(measured),
      when: row.moment(when),
      deletion: row.deletion,
    ),
    write: (it) => [
      id(it.id),
      bodyPartId(it.bodyPartId),
      measured(it.value),
      when(it.when),
      deletion(it.deletion),
    ],
  );
}

abstract final class ProgressTests {
  static const id = Field<String>('id');
  static const exerciseId = Field<String>('exercise_id');
  static const planExerciseId = Field<String?>('plan_exercise_id');
  static const change = Field<String>('change');
  static const setsBefore = Field<int?>('sets_before');
  static const before = EffortField(
    'weight_before_g',
    'reps_before',
    'duration_before_s',
  );
  static const setsAfter = Field<int?>('sets_after');
  static const after = EffortField(
    'weight_after_g',
    'reps_after',
    'duration_after_s',
  );
  static const started = MomentField<Moment>('started');
  static const endsDay = Field<String>('ends_day');
  static const ended = MomentField<Moment?>('ended');
  static const result = Field<String?>('result');
  static const decision = Field<String?>('decision');

  static final table = RecordTable<ProgressTest>(
    'progress_test',
    read: (row) => ProgressTest(
      id: row.value(id),
      exerciseId: row.value(exerciseId),
      planExerciseId: row.value(planExerciseId),
      change: row.value(change),
      setsBefore: row.value(setsBefore),
      before: row.effort(before),
      setsAfter: row.value(setsAfter),
      after: row.effort(after),
      started: row.moment(started),
      endsDay: row.value(endsDay),
      ended: row.moment(ended),
      result: row.value(result),
      decision: row.value(decision),
    ),
    write: (it) => [
      id(it.id),
      exerciseId(it.exerciseId),
      planExerciseId(it.planExerciseId),
      change(it.change),
      setsBefore(it.setsBefore),
      before(it.before),
      setsAfter(it.setsAfter),
      after(it.after),
      started(it.started),
      endsDay(it.endsDay),
      ended(it.ended),
      result(it.result),
      decision(it.decision),
    ],
  );
}

abstract final class ProgressAnswers {
  static const id = Field<String>('id');
  static const exerciseId = Field<String?>('exercise_id');
  static const muscle = ChoiceField<TrainedMuscle?>('muscle');
  static const question = Field<String>('question');
  static const answer = Field<String?>('answer');
  static const asked = MomentField<Moment>('asked');
  static const askAgainDay = Field<String?>('ask_again_day');

  static final table = RecordTable<ProgressAnswer>(
    'progress_answer',
    read: (row) => ProgressAnswer(
      id: row.value(id),
      exerciseId: row.value(exerciseId),
      muscle: row.choiceOrNull(muscle, TrainedMuscle.values),
      question: row.value(question),
      answer: row.value(answer),
      asked: row.moment(asked),
      askAgainDay: row.value(askAgainDay),
    ),
    write: (it) => [
      id(it.id),
      exerciseId(it.exerciseId),
      muscle(it.muscle),
      question(it.question),
      answer(it.answer),
      asked(it.asked),
      askAgainDay(it.askAgainDay),
    ],
  );
}

abstract final class CarefulWiths {
  static const id = Field<String>('id');
  static const region = Field<String>('region');
  static const sinceDay = Field<String>('since_day');
  static const untilDay = Field<String?>('until_day');

  static final table = RecordTable<CarefulWith>(
    'careful_with',
    read: (row) => CarefulWith(
      id: row.value(id),
      region: row.value(region),
      sinceDay: row.value(sinceDay),
      untilDay: row.value(untilDay),
    ),
    write: (it) => [
      id(it.id),
      region(it.region),
      sinceDay(it.sinceDay),
      untilDay(it.untilDay),
    ],
  );
}

abstract final class BackupRuns {
  static const id = Field<String>('id');
  static const place = Field<String>('place');
  static const when = MomentField<Moment>('finished');
  static const failure = Field<String?>('failure');

  static final table = RecordTable<BackupRun>(
    'backup_run',
    read: (row) => BackupRun(
      id: row.value(id),
      place: row.value(place),
      when: row.moment(when),
      failure: row.value(failure),
    ),
    write: (it) => [
      id(it.id),
      place(it.place),
      when(it.when),
      failure(it.failure),
    ],
  );
}
