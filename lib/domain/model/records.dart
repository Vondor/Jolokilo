// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What the app stores, one class per table. Only data, no rules: rules live
/// beside this folder, the SQL behind it in `lib/data/`. Units and the meaning
/// of every value: `docs/DATA_FORMAT.md`.
library;

import 'choices.dart';
import 'moment.dart';

/// When something went to the bin. [withId] names the thing it went there
/// with, for example the folder of a plan; null if it was deleted by itself.
final class Deletion {
  Deletion(DateTime time, {this.withId})
    : time = DateTime.fromMillisecondsSinceEpoch(
        time.millisecondsSinceEpoch,
        isUtc: true,
      );
  final DateTime time;
  final String? withId;

  /// The [withId] of an exercise or plan that was erased for good while past
  /// workouts still have it. Nothing of it is left but its id, by which they
  /// know that they belong together, for "last time".
  static const erased = 'erased';

  bool get isErased => withId == erased;
}

/// Weight and repetitions or seconds, planned or lifted. Which of them are set
/// depends on the kind of exercise.
final class Effort {
  const Effort({this.weightGrams, this.reps, this.seconds});
  final int? weightGrams;
  final int? reps;
  final int? seconds;
}

/// An exercise of the app ([ownName] is null, [id] is its permanent key, its
/// names are in the app's exercise list) or one of the user's own.
final class Exercise {
  const Exercise({
    required this.id,
    required this.kind,
    this.ownName,
    this.equipment,
    this.checkState,
    this.deletion,
  });
  final String id;
  final String? ownName;
  final ExerciseKind kind;
  final String? equipment;

  /// Null for the user's own exercises.
  final CheckState? checkState;
  final Deletion? deletion;

  bool get isOwn => ownName != null;
}

/// One muscle of an exercise, or its copy in a workout; [ownerId] is the id of
/// the exercise or of the workout exercise.
final class MuscleUse {
  const MuscleUse(this.ownerId, this.muscle, this.role);
  final String ownerId;
  final TrainedMuscle muscle;
  final MuscleRole role;
}

final class Folder {
  const Folder({
    required this.id,
    required this.name,
    required this.position,
    this.isCurrent = false,
    this.deletion,
  });
  final String id;
  final String name;
  final int position;

  /// Marked "Training now". At most one folder is.
  final bool isCurrent;
  final Deletion? deletion;
}

final class Plan {
  const Plan({
    required this.id,
    required this.folderId,
    required this.name,
    required this.position,
    required this.created,
    this.timesPerWeek = 1,
    this.archived,
    this.deletion,
  });
  final String id;
  final String? folderId;
  final String name;
  final int position;
  final int timesPerWeek;
  final DateTime created;

  /// Since when it is in the archive.
  final DateTime? archived;
  final Deletion? deletion;
}

final class PlanExercise {
  const PlanExercise({
    required this.id,
    required this.planId,
    required this.exerciseId,
    required this.position,
    required this.sets,
    required this.target,
    required this.restSeconds,
    this.weightInAllPlans = false,
    this.numbersChanged,
  });
  final String id;
  final String planId;
  final String exerciseId;
  final int position;
  final int sets;

  /// The goal of every set, or that of the heaviest one if they differ: then
  /// there is a [SetGoal] for each. `SetGoals` puts both together.
  final Effort target;
  final int restSeconds;
  final bool weightInAllPlans;

  /// When the user last changed weight, repetitions or seconds of any set in
  /// the plan. Null if never, also for a weight that came by itself from "Use
  /// this weight in all my plans"; or [byFriend].
  final DateTime? numbersChanged;

  /// Stands in [numbersChanged] of a place with weights that came with a file
  /// from somebody else, until the user changes them. Never a time to show, and
  /// before every real one, so whatever compares it finds "not changed since".
  /// Fixed for ever: it is in databases and backups.
  static final byFriend = DateTime.utc(1900);

  bool get hasFriendsWeight => isByFriend(numbersChanged);

  static bool isByFriend(DateTime? changed) =>
      changed != null && changed.isAtSameMomentAs(byFriend);
}

/// The goal of one set, in a plan or in the copy a workout has of it;
/// [ownerId] is the id of the plan exercise or of the workout exercise. There
/// are only some if the sets differ, see `SetGoals`.
final class SetGoal {
  const SetGoal(this.ownerId, this.position, this.goal);
  final String ownerId;

  /// 1 for the first set. Warm-ups have none and don't count.
  final int position;
  final Effort goal;
}

final class Workout {
  const Workout({
    required this.id,
    required this.planId,
    required this.folderId,
    required this.planName,
    required this.folderName,
    required this.started,
    this.ended,
    this.note,
    this.deletion,
  });
  final String id;

  /// Only links back; they may become null. The names are copies.
  final String? planId;
  final String? folderId;
  final String? planName;
  final String? folderName;
  final Moment started;

  /// Null while the workout is running.
  final Moment? ended;
  final String? note;
  final Deletion? deletion;

  WorkoutState get state =>
      ended == null ? WorkoutState.running : WorkoutState.finished;
}

/// What the plan asked for when the workout started.
final class PlannedCopy {
  const PlannedCopy({
    required this.sets,
    required this.target,
    required this.restSeconds,
    this.numbersChanged,
  });
  final int sets;

  /// As [PlanExercise.target].
  final Effort target;
  final int restSeconds;
  final DateTime? numbersChanged;
}

final class WorkoutExercise {
  const WorkoutExercise({
    required this.id,
    required this.workoutId,
    required this.exerciseId,
    required this.exerciseName,
    required this.kind,
    required this.position,
    this.planned,
    this.note,
  });
  final String id;
  final String workoutId;

  /// Only a link back; it may become null.
  final String? exerciseId;

  /// Copies, together with the muscles in [MuscleUse].
  final String exerciseName;
  final ExerciseKind kind;
  final int position;

  /// Null for an exercise added during the workout.
  final PlannedCopy? planned;
  final String? note;
}

final class LoggedSet {
  const LoggedSet({
    required this.id,
    required this.workoutExerciseId,
    required this.position,
    required this.done,
    required this.logged,
    this.isWarmup = false,
    this.warmupByUser,
    this.note,
    this.from = LoggedFrom.app,
    this.deletion,
  });
  final String id;
  final String workoutExerciseId;

  /// 1 for the first set of the exercise. A place is taken only once.
  final int position;
  final Effort done;
  final Moment logged;

  /// As the app computed it. [warmupByUser] wins when it is not null.
  final bool isWarmup;
  final bool? warmupByUser;
  final String? note;
  final LoggedFrom from;
  final Deletion? deletion;
}

/// The rest that is running now; a workout has at most one.
final class RunningRest {
  const RunningRest({
    required this.workoutId,
    required this.setId,
    required this.started,
    required this.ends,
  });
  final String workoutId;

  /// The set it follows.
  final String setId;
  final DateTime started;
  final DateTime ends;
}

final class CardioEntry {
  const CardioEntry({
    required this.id,
    required this.activity,
    required this.when,
    required this.durationSeconds,
    this.distanceMetres,
    this.note,
    this.deletion,
  });
  final String id;
  final String activity;
  final Moment when;
  final int durationSeconds;
  final int? distanceMetres;
  final String? note;
  final Deletion? deletion;
}

/// Something that can be measured: of the app ([ownName] is null, [id] is its
/// permanent key) or added by the user.
final class BodyPart {
  const BodyPart({
    required this.id,
    required this.unit,
    required this.position,
    this.ownName,
    this.deletion,
  });
  final String id;
  final String? ownName;
  final BodyUnit unit;
  final int position;
  final Deletion? deletion;
}

final class Measurement {
  const Measurement({
    required this.id,
    required this.bodyPartId,
    required this.value,
    required this.when,
    this.deletion,
  });
  final String id;
  final String bodyPartId;

  /// In the unit of the body part.
  final int value;
  final Moment when;
  final Deletion? deletion;
}

/// One change tried for some weeks.
final class ProgressTest {
  const ProgressTest({
    required this.id,
    required this.exerciseId,
    required this.change,
    required this.started,
    required this.endsDay,
    this.planExerciseId,
    this.setsBefore,
    this.before = const Effort(),
    this.setsAfter,
    this.after = const Effort(),
    this.ended,
    this.result,
    this.decision,
  });
  final String id;
  final String exerciseId;

  /// The place in a plan that was changed; it may become null.
  final String? planExerciseId;
  final String change;
  final int? setsBefore;
  final Effort before;
  final int? setsAfter;
  final Effort after;
  final Moment started;

  /// The planned last day, as `2026-12-29`.
  final String endsDay;
  final Moment? ended;
  final String? result;

  /// What the user did with it.
  final String? decision;
}

/// A question the app asked about an exercise or a muscle.
final class ProgressAnswer {
  const ProgressAnswer({
    required this.id,
    required this.question,
    required this.asked,
    this.exerciseId,
    this.muscle,
    this.answer,
    this.askAgainDay,
  });
  final String id;
  final String? exerciseId;
  final TrainedMuscle? muscle;
  final String question;

  /// Null if the user did not want to answer.
  final String? answer;
  final Moment asked;

  /// From this day on the app may ask again; null means never.
  final String? askAgainDay;
}

/// A body region that hurts, for example `knee`.
final class CarefulWith {
  const CarefulWith({
    required this.id,
    required this.region,
    required this.sinceDay,
    this.untilDay,
  });
  final String id;
  final String region;
  final String sinceDay;

  /// Null as long as it lasts.
  final String? untilDay;
}

final class BackupRun {
  const BackupRun({
    required this.id,
    required this.place,
    required this.when,
    this.failure,
  });
  final String id;
  final String place;
  final Moment when;

  /// Null if the backup worked, otherwise a short name of the reason.
  final String? failure;
}
