// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Which exercises use a part of the body that hurts. In words:
/// `docs/PROGRESS_RULES.md`.
library;

import '../exercises/known_exercise.dart';
import '../model/choices.dart';

/// What the user can name, in the order of picture 4.6.
///
/// An exercise uses a part if it trains one of its [muscles], in whatever
/// role, or if its name has one of its [words]. The muscles alone miss a lot:
/// most of the list isn't checked yet, and what holds a weight is often not
/// named as trained. All of it is our own rough choice, not a finding about
/// what is good or bad for a part. In doubt an exercise counts. It is only used
/// to be silent about it, never to call one safe.
enum BodyRegion implements Stored {
  lowerBack(
    'lower_back',
    {
      TrainedMuscle.lowerBack,
      TrainedMuscle.abs,
      TrainedMuscle.sideAbs,
      // Hardly anything trains them without a load on the lower back.
      TrainedMuscle.glutes,
    },
    {
      ..._fromTheFloor,
      ..._throughTheLegs,
      ..._jumps,
      ..._bentOver,
      ..._overhead,
      ..._pushUps,
      'shrug',
      'chin_up',
      'chins',
      'mixed_grip_chin',
      'pull_up',
      'rope_climb',
      'calf_raise',
      'london_bridges',
      'over_head',
      'above_head',
      'standing_overhead',
      'return_push',
      'rack_delivery',
      'battling_rope',
      'hip_flexion',
      'bench_press_powerlifting',
    },
    except: {
      ..._restingRows,
      // Lying on a bench, or sitting without a weight on the shoulders.
      'anti_gravity_press',
      'calf_press_on_the_leg_press_machine',
      'middle_back_shrug',
      'barbell_seated_calf_raise',
      'dumbbell_seated_one_leg_calf_raise',
      'seated_calf_raise',
    },
  ),
  knee(
    'knee',
    {
      TrainedMuscle.frontThighs,
      TrainedMuscle.backThighs,
      TrainedMuscle.calves,
      TrainedMuscle.innerThighs,
      TrainedMuscle.outerHips,
    },
    {
      ..._fromTheFloor,
      ..._throughTheLegs,
      ..._jumps,
      ..._kneeling,
      'chest_push',
      'return_push',
      'backward_medicine_ball_throw',
      'slam',
      'overhead_slam',
      'spider_crawl',
      'rope_climb',
      'rack_delivery',
      'linear_jammer',
      'pirate_ships',
    },
  ),
  shoulder(
    'shoulder',
    {
      TrainedMuscle.frontShoulders,
      TrainedMuscle.sideShoulders,
      TrainedMuscle.rearShoulders,
      TrainedMuscle.chest,
      TrainedMuscle.lats,
      TrainedMuscle.upperBack,
    },
    {
      ..._fromTheFloor,
      ..._hanging,
      ..._onTheArms,
      'overhead',
      'triceps_extension',
      'tricep_extension',
      'triceps_press',
      'tricep_press',
      'skull',
      'skullcrusher',
      'chain_handle',
      'high_cable_curl',
      'high_pulley',
      'incline_dumbbell_curl',
      'incline_hammer_curl',
      'incline_inner_biceps_curl',
      'lying_supine_dumbbell_curl',
      'judo_flip',
      'sled',
      'yoke',
      'atlas',
      // The bar lies on the front of the shoulders.
      'front_squat',
      'front_barbell_squat',
    },
  ),
  elbow(
    'elbow',
    {TrainedMuscle.biceps, TrainedMuscle.triceps, TrainedMuscle.forearms},
    {
      ..._fromTheFloor,
      ..._hanging,
      ..._onTheArms,
      'row',
      'pull_up',
      'face_pull',
      'high_pull',
      'bench_pull',
      'crossover',
      'iron_cross',
      'butterfly',
      'throw',
      'slam',
      'ab_roller',
      'rollout',
      'windmill',
      'zercher',
      'cuban_press',
      'overhead',
      'power_stairs',
      'figure_8',
    },
    except: {'crunch_hands_overhead', 'stride_jump_crossover'},
  ),
  hip(
    'hip',
    {
      TrainedMuscle.glutes,
      TrainedMuscle.frontThighs,
      TrainedMuscle.backThighs,
      TrainedMuscle.innerThighs,
      TrainedMuscle.outerHips,
      TrainedMuscle.abs,
      TrainedMuscle.sideAbs,
    },
    {
      ..._fromTheFloor,
      ..._throughTheLegs,
      ..._jumps,
      ..._bentOver,
      ..._pushUps,
      'backward_medicine_ball_throw',
      'return_push',
      'rope_climb',
      'rack_delivery',
      'linear_jammer',
    },
    except: {..._restingRows, 'calf_press_on_the_leg_press_machine'},
  ),

  /// The app does not know which part it is, so it is careful with everything.
  other('other', {}, {});

  const BodyRegion(
    this.stored,
    this.muscles,
    this.words, {
    this.except = const {},
  });
  @override
  final String stored;
  final Set<TrainedMuscle> muscles;

  /// Beginnings of words in an exercise's id, so 'row' also finds "rows", but
  /// not "narrow".
  final Set<String> words;

  /// Ids of exercises that have one of the [words], but don't use the part.
  final Set<String> except;

  /// [other] for a part that this app does not know.
  static BodyRegion of(String stored) =>
      values.where((it) => it.stored == stored).firstOrNull ?? other;

  /// Whether [exercise] uses this part. One without known muscles might.
  bool isUsedBy(KnownExercise exercise) {
    if (this == other || exercise.muscles.isEmpty) return true;
    if (exercise.muscles.keys.any(muscles.contains)) return true;
    // The id of an own exercise says nothing. Its name may be an English one.
    final name = exercise.isOwn
        ? exercise.names.values.first.toLowerCase().replaceAll(
            RegExp('[^a-z0-9]+'),
            '_',
          )
        : exercise.id;
    if (except.contains(name)) return false;
    return words.any((it) => '_$name'.contains('_$it')) ||
        this == lowerBack && _isOverheadPress(exercise, name);
  }
}

/// Also one while sitting: the weight goes through the spine then, too.
bool _isOverheadPress(KnownExercise exercise, String name) =>
    exercise.muscles[TrainedMuscle.frontShoulders] == MuscleRole.main &&
    '_$name'.contains('_press');

/// A weight is lifted from the floor or swung, mostly with the whole body.
const _fromTheFloor = {
  'deadlift',
  'clean',
  'snatch',
  'jerk',
  'swing',
  'good_morning',
  'stiff_leg',
  'rack_pull',
};

const _throughTheLegs = {
  'squat',
  'lunge',
  'step_up',
  'leg_press',
  'thruster',
  'sled',
  'yoke',
};

/// Rows with the chest on a pad, and those straight up.
const _restingRows = {
  'dumbbell_incline_row',
  'leverage_high_row',
  'leverage_iso_row',
  'lying_cambered_barbell_row',
  'lying_t_bar_row',
  'dumbbell_one_arm_upright_row',
  'smith_machine_one_arm_upright_row',
  'smith_machine_upright_row',
  'standing_dumbbell_upright_row',
  'upright_cable_row',
  'upright_row',
  'upright_row_with_bands',
};

const _jumps = {
  'jump',
  'hop',
  'leap',
  'bound',
  'skipping',
  'box_skip',
  'sprint',
  'shuffle',
  'butt_kick',
  'push_off',
};

/// The trunk is held without anything to lean on.
const _bentOver = {
  'bent_over',
  'reverse_fly',
  'row',
  'tricep_dumbbell_kickback',
  'standing_concentration_curl',
  'mountain_climbers',
  'overhead_slam',
};

/// Thrown, or pressed with a swing.
const _overhead = {
  'linear_jammer',
  'overhead_press',
  'shoulder_press',
  'military_press',
  'push_press',
  'backward_medicine_ball_throw',
  'standing_two_arm_overhead_throw',
};

const _pushUps = {'push_up', 'pushup', 'body_tricep_press'};

const _kneeling = {'kneeling', 'on_knees', 'ab_roller', 'cable_crunch'};

const _hanging = {'hanging', 'wind_sprints', 'knee_hip_raise_on_parallel_bars'};

/// The arms carry the body.
const _onTheArms = {
  'plank',
  'side_bridge',
  'body_up',
  'mountain_climbers',
  'exercise_ball_pull_in',
  'suspended_reverse_crunch',
  'downward_facing_balance',
  'spider_crawl',
};
