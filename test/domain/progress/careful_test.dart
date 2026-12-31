// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/data/exercises/exercise_library.dart';
import 'package:jolokilo/domain/exercises/known_exercise.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/domain/progress/careful.dart';

import '../../support/services.dart';
import 'made_up_people.dart';

/// Which exercises a part must cover and which not, besides the basic ones.
/// Named, because the muscles in the list are often not checked yet.
const _covered = {
  BodyRegion.lowerBack: (
    uses: '''
trap_bar_deadlift leverage_deadlift cable_deadlifts kettlebell_one_legged_deadlift
one_leg_barbell_squat front_squats_with_two_kettlebells barbell_hack_squat
hack_squat zercher_squats split_squat_with_dumbbells smith_machine_squat
lunge barbell_lunge elevated_back_lunge barbell_step_ups leg_press
clean_from_blocks power_clean_from_blocks bottoms_up_clean_from_the_hang_position
snatch_balance clean_shrug double_kettlebell_snatch one_arm_kettlebell_split_snatch
one_arm_kettlebell_clean_and_jerk double_kettlebell_jerk squat_jerk
one_arm_kettlebell_swings vertical_swing sledgehammer_swings
overhead_press standing_dumbbell_press standing_barbell_press_behind_neck
push_press kettlebell_thruster seated_barbell_military_press
two_arm_kettlebell_military_press single_arm_linear_jammer
seated_barbell_twist dumbbell_side_bend russian_twist side_bridge
good_morning seated_good_mornings glute_ham_raise reverse_hyperextension
hip_thrust barbell_glute_bridge bent_over_two_dumbbell_row t_bar_row_with_handle
alternating_kettlebell_row barbell_rear_delt_row reverse_fly shrug
farmers_walk yoke_walk atlas_stones atlas_stone_trainer log_lift tire_flip
keg_load sandbag_load sled_push sled_row standing_barbell_calf_raise
rocket_jump depth_jump_leap single_leg_hop_progression overhead_slam pushups
pull_up chin_up plank crunch hanging_leg_raise''',
    usesNot: '''
bench_press dumbbell_bench_press fly dips leg_extension leg_curl seated_leg_curl
seated_calf_raise calf_press biceps_curl preacher_curl triceps_pushdown
lat_pulldown side_raise upright_row lying_t_bar_row dumbbell_incline_row
middle_back_shrug reverse_machine_flyes face_pull wrist_curl''',
  ),
  BodyRegion.knee: (
    uses: '''
trap_bar_deadlift split_squats power_clean_from_blocks hip_thrust
one_arm_kettlebell_clean_and_jerk monster_walk thigh_abductor thigh_adductor
cable_hip_adduction rocket_jump box_skip sled_row sled_overhead_backward_walk
barbell_ab_rollout_on_knees kneeling_high_pulley_row spider_crawl
backward_medicine_ball_throw farmers_walk seated_calf_raise
single_arm_linear_jammer kettlebell_pirate_ships''',
    usesNot: '''
overhead_press row side_raise crunch triceps_pushdown shrug chin_up
hanging_leg_raise wrist_curl fly''',
  ),
  BodyRegion.shoulder: (
    uses: '''
overhead_triceps_extension standing_dumbbell_triceps_extension
ez_bar_skullcrusher seated_triceps_press
overhead_cable_curl incline_dumbbell_curl plank side_bridge hanging_leg_raise
knee_hip_raise_on_parallel_bars power_clean_from_blocks trap_bar_deadlift
romanian_deadlift one_arm_overhead_kettlebell_squats overhead_squat
yoke_walk atlas_stone_trainer shrug face_pull external_rotation pullover
body_up exercise_ball_pull_in front_barbell_squat front_squat_clean_grip
front_squats_with_two_kettlebells''',
    usesNot: '''
leg_press leg_extension calf_raise hip_thrust triceps_pushdown
tricep_dumbbell_kickback hammer_curl preacher_curl wrist_curl crunch''',
  ),
  BodyRegion.elbow: (
    uses: '''
deadlift romanian_deadlift trap_bar_deadlift leverage_deadlift shrug row
inverted_row leverage_high_row elevated_cable_rows face_pull
kettlebell_sumo_high_pull one_arm_kettlebell_swings upright_row fly
cable_crossover butterfly hanging_leg_raise plank side_bridge mountain_climbers
zercher_squats clean_from_blocks double_kettlebell_snatch farmers_walk
overhead_slam backward_medicine_ball_throw ab_roller cuban_press
advanced_kettlebell_windmill kettlebell_figure_8''',
    usesNot: '''
leg_press leg_extension leg_curl hip_thrust calf_raise crunch leg_raise
front_dumbbell_raise straight_arm_pulldown lunge''',
  ),
  BodyRegion.hip: (
    uses: '''
row bent_over_two_dumbbell_row alternating_kettlebell_row reverse_fly
deadlift trap_bar_deadlift one_arm_kettlebell_clean_and_jerk
power_clean_from_blocks leg_curl leg_press leg_extension thigh_abductor
thigh_adductor monster_walk side_bridge russian_twist crunch leg_raise
rocket_jump sled_row overhead_slam backward_medicine_ball_throw
hip_flexion_with_band farmers_walk single_arm_linear_jammer''',
    usesNot: '''
overhead_press triceps_pushdown lat_pulldown side_raise shrug calf_raise
seated_calf_raise fly lying_t_bar_row wrist_curl''',
  ),
};

void main() {
  late List<KnownExercise> all;
  KnownExercise known(String id) => all.firstWhere((it) => it.id == id);

  setUpAll(() async {
    final folder = Directory.systemTemp.createTempSync('jolokilo');
    final services = await servicesIn(folder);
    all = await services.database.knownExercises(await services.exerciseList);
    await services.database.close();
    folder.deleteSync(recursive: true);
  });

  for (final MapEntry(key: region, value: (:uses, :usesNot))
      in _covered.entries) {
    test('$region: exercises by name, from the real list', () {
      List<String> ids(String some) => some.trim().split(RegExp(r'\s+'));
      expect(
        [
          for (final id in ids(uses))
            if (!region.isUsedBy(known(id))) id,
        ],
        isEmpty,
        reason: 'missed',
      );
      expect(
        [
          for (final id in ids(usesNot))
            if (region.isUsedBy(known(id))) id,
        ],
        isEmpty,
        reason: 'plainly not used',
      );
    });
  }

  test('lower back: every exercise of a kind that loads it', () {
    final kinds = RegExp(
      '(^|_)(deadlift|clean|snatch|jerk|swing|squat|lunge|leg_press|shrug|'
      'good_morning|bent_over|shoulder_press|military_press|push_press|carry|'
      'walk|stone|load|jump|sled)',
    );
    final some = all.where((it) => kinds.hasMatch(it.id)).toList();
    expect(some.length, greaterThan(180));
    expect(
      {
        for (final it in some)
          if (!BodyRegion.lowerBack.isUsedBy(it)) it.id,
      },
      // Lying, sitting, and light steps with a band.
      {
        'calf_press_on_the_leg_press_machine',
        'middle_back_shrug',
        'monster_walk',
      },
    );
  });

  test('an own exercise is known by its English name, too', () {
    KnownExercise own(String name) => KnownExercise.own(
      id: 'some-id',
      name: name,
      kind: ExerciseKind.weightAndReps,
      muscles: const {TrainedMuscle.frontThighs: MuscleRole.main},
    );
    expect(BodyRegion.lowerBack.isUsedBy(own('Heavy Trap-Bar Deadlift')), true);
    expect(BodyRegion.lowerBack.isUsedBy(own('Leg extension')), false);
  });

  test('which basic movements use which part, from the real list', () {
    for (final (region, uses, usesNot) in const [
      (
        BodyRegion.lowerBack,
        ['romanian_deadlift', 'squat', 'deadlift', 'row', 'back_extension'],
        ['bench_press', 'leg_extension', 'biceps_curl'],
      ),
      (
        BodyRegion.knee,
        ['squat', 'leg_press', 'leg_extension', 'leg_curl', 'calf_raise'],
        ['bench_press', 'pull_up'],
      ),
      (
        BodyRegion.shoulder,
        ['bench_press', 'overhead_press', 'side_raise', 'pull_up', 'dips'],
        ['squat', 'leg_curl', 'biceps_curl'],
      ),
      (
        BodyRegion.elbow,
        ['biceps_curl', 'triceps_pushdown', 'bench_press', 'pull_up'],
        ['squat', 'side_raise'],
      ),
      (
        BodyRegion.hip,
        ['squat', 'hip_thrust', 'romanian_deadlift', 'lunge'],
        ['bench_press', 'biceps_curl'],
      ),
      (BodyRegion.other, ['squat', 'biceps_curl'], <String>[]),
    ]) {
      for (final id in uses) {
        expect(region.isUsedBy(known(id)), isTrue, reason: '$region, $id');
      }
      for (final id in usesNot) {
        expect(region.isUsedBy(known(id)), isFalse, reason: '$region, $id');
      }
    }
  });

  test('a part that this app does not know stops everything', () {
    expect(BodyRegion.of('left_big_toe'), BodyRegion.other);
    const unknown = KnownExercise(
      id: 'x',
      names: {'en': 'X'},
      kind: ExerciseKind.weightAndReps,
      muscles: {},
      checkState: CheckState.notChecked,
    );
    expect(BodyRegion.knee.isUsedBy(unknown), isTrue);
  });

  test('careful up to and including the last day', () {
    CarefulWith it(String region, String? until) => CarefulWith(
      id: region,
      region: region,
      sinceDay: onDay(1).day,
      untilDay: until,
    );
    expect(
      carefulRegions([
        it('hip', null),
        it('knee', onDay(9).day),
        it('lower_back', onDay(10).day),
      ], now: onDay(10)),
      [BodyRegion.lowerBack, BodyRegion.hip],
    );
  });

  test('"not now" after pain does not end the care', () {
    ProgressAnswer it(int day, String? answer) => ProgressAnswer(
      id: '$day',
      exerciseId: 'x',
      question: 'why_weaker',
      answer: answer,
      asked: onDay(day),
    );
    expect(hurtsHere([it(1, 'pain'), it(2, null)]), isTrue);
    expect(hurtsHere([it(1, 'pain'), it(2, 'pain_over')]), isFalse);
    expect(hurtsHere(const []), isFalse);
  });
}
