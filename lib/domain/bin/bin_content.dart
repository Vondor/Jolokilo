// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../body/body_measure.dart';
import '../model/records.dart';
import 'bin_time.dart' as time;

/// Something in the bin that was deleted by itself, with everything that went
/// there together with it.
sealed class BinThing {
  const BinThing({required this.deletion, required this.counted});

  /// Unlike every other thing, also of another kind.
  String get key;
  final Deletion deletion;

  /// How much of its time is over, see `bin_time.dart`.
  final Duration counted;

  int get daysLeft => time.daysLeft(counted);

  /// How many things go if this is erased. Sets that were removed from a
  /// workout before it was deleted belong to it and are not counted.
  int get size => 1;

  /// Whether it can be erased at all.
  bool get canGo => true;
}

final class BinFolder extends BinThing {
  const BinFolder(
    this.folder, {
    required this.plans,
    required super.deletion,
    required super.counted,
  });

  final Folder folder;

  /// Those that were deleted together with it.
  final List<Plan> plans;

  @override
  String get key => 'folder ${folder.id}';

  @override
  int get size => 1 + plans.length;
}

final class BinPlan extends BinThing {
  const BinPlan(this.plan, {required super.deletion, required super.counted});

  final Plan plan;

  @override
  String get key => 'plan ${plan.id}';
}

/// One of the user's own.
final class BinExercise extends BinThing {
  const BinExercise(
    this.exercise, {
    required this.stillIn,
    required super.deletion,
    required super.counted,
  });

  final Exercise exercise;

  /// The names of the plans outside the bin that have it. As long as there is
  /// one, the exercise stays and its time does not run.
  final List<String> stillIn;

  @override
  String get key => 'exercise ${exercise.id}';

  @override
  bool get canGo => stillIn.isEmpty;
}

final class BinWorkout extends BinThing {
  const BinWorkout(
    this.workout, {
    required super.deletion,
    required super.counted,
  });

  final Workout workout;

  @override
  String get key => 'workout ${workout.id}';
}

/// A set that was removed by itself, during or after its workout.
final class BinSet extends BinThing {
  const BinSet(
    this.set, {
    required this.exercise,
    required this.workout,
    required super.deletion,
    required super.counted,
  });

  final LoggedSet set;
  final WorkoutExercise exercise;
  final Workout workout;

  @override
  String get key => 'logged_set ${set.id}';
}

final class BinCardio extends BinThing {
  const BinCardio(
    this.entry, {
    required super.deletion,
    required super.counted,
  });

  final CardioEntry entry;

  @override
  String get key => 'cardio_entry ${entry.id}';
}

/// Something the user measured.
final class BinMeasurement extends BinThing {
  const BinMeasurement(
    this.entry, {
    required this.measure,
    required super.deletion,
    required super.counted,
  });

  final Measurement entry;
  final BodyMeasure measure;

  @override
  String get key => 'measurement ${entry.id}';
}

/// What the page of the bin shows.
final class BinContent {
  const BinContent(this.things);

  /// What was deleted last comes first.
  final List<BinThing> things;

  /// How many things "Empty the bin now" erases.
  int get canGo =>
      things.where((it) => it.canGo).fold(0, (sum, it) => sum + it.size);

  int get size => things.fold(0, (sum, it) => sum + it.size);

  /// The lines of the page: everything by itself, only the sets of one workout
  /// together, so that somebody who removed twenty still finds the plan below.
  List<List<BinThing>> get lines {
    final lines = <List<BinThing>>[];
    final ofWorkout = <String, List<BinThing>>{};
    for (final it in things) {
      if (it is BinSet) {
        final sets = ofWorkout[it.workout.id];
        if (sets != null) {
          sets.add(it);
          continue;
        }
        lines.add(ofWorkout[it.workout.id] = [it]);
      } else {
        lines.add([it]);
      }
    }
    return lines;
  }
}
