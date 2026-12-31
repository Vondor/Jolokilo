// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Where something hurts, and for which exercises the app therefore suggests
/// nothing more. In words: `docs/PROGRESS_RULES.md`.
library;

import '../exercises/known_exercise.dart';
import '../model/choices.dart';
import '../model/day.dart';
import '../model/moment.dart';
import '../model/records.dart';
import 'questions.dart';

/// What the user can name, in the order of picture 4.6.
///
/// [muscles] are those that move or hold this part. That is our own rough
/// choice, not a finding about what is good or bad for it. It is only used to
/// be silent about an exercise, never to call one safe.
enum BodyRegion implements Stored {
  lowerBack('lower_back', {TrainedMuscle.lowerBack, TrainedMuscle.abs}),
  knee('knee', {
    TrainedMuscle.frontThighs,
    TrainedMuscle.backThighs,
    TrainedMuscle.calves,
  }),
  shoulder('shoulder', {
    TrainedMuscle.frontShoulders,
    TrainedMuscle.sideShoulders,
    TrainedMuscle.rearShoulders,
    TrainedMuscle.chest,
    TrainedMuscle.lats,
    TrainedMuscle.upperBack,
  }),
  elbow('elbow', {
    TrainedMuscle.biceps,
    TrainedMuscle.triceps,
    TrainedMuscle.forearms,
  }),
  hip('hip', {
    TrainedMuscle.glutes,
    TrainedMuscle.frontThighs,
    TrainedMuscle.backThighs,
    TrainedMuscle.innerThighs,
    TrainedMuscle.outerHips,
    TrainedMuscle.abs,
  }),

  /// The app does not know which part it is, so it is careful with everything.
  other('other', {});

  const BodyRegion(this.stored, this.muscles);
  @override
  final String stored;
  final Set<TrainedMuscle> muscles;

  /// [other] for a part that this app does not know.
  static BodyRegion of(String stored) =>
      values.where((it) => it.stored == stored).firstOrNull ?? other;

  /// Whether [exercise] uses this part, as main or helping muscle. One without
  /// known muscles might.
  bool isUsedBy(KnownExercise exercise) =>
      this == other ||
      exercise.muscles.isEmpty ||
      MuscleRole.values
          .where((it) => it != MuscleRole.light)
          .expand(exercise.musclesWith)
          .any(muscles.contains);
}

/// The parts the user is careful with today, in the order of the page.
List<BodyRegion> carefulRegions(
  Iterable<CarefulWith> careful, {
  required Moment now,
}) {
  final open = {
    for (final it in careful)
      if (it.untilDay == null || daysSince(it.untilDay!, today: now.day) <= 0)
        BodyRegion.of(it.region),
  };
  return [...BodyRegion.values.where(open.contains)];
}

/// Whether the user's last word about why it goes down here was pain. "Not now"
/// is no word about it.
bool hurtsHere(Iterable<ProgressAnswer> answers) =>
    newestAnswer(
      answers.where(
        (it) =>
            it.question == QuestionKind.whyWeaker.stored && it.answer != null,
      ),
    )?.answer ==
    WeakerReason.pain.stored;

/// Whether nothing more may be suggested for [exercise]: it uses a part the
/// user is careful with, or the user said that it hurts.
bool isCarefulWith(
  KnownExercise exercise, {
  required Iterable<ProgressAnswer> answers,
  required List<BodyRegion> regions,
}) => hurtsHere(answers) || regions.any((it) => it.isUsedBy(exercise));

/// Whether pain in [exercise] is over once the user is not careful with
/// [ended] any more, but still with [left]. The app stores where it hurts and
/// in which exercise, but not which of them belong together. So it is over when
/// the exercise uses the part that is fine again, and for all with the last one.
bool isPainOver(
  KnownExercise exercise, {
  required BodyRegion ended,
  required List<BodyRegion> left,
}) => left.isEmpty || ended != BodyRegion.other && ended.isUsedBy(exercise);
