// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Exercises that show the drawing of another one, by their permanent keys.
///
/// Only where a lifter would see the same picture: same position, same
/// equipment, and the difference (width of the stance or grip, which way the
/// palms face, pace) can't be seen from where the drawing looks. The name, also
/// the one read aloud, stays that of the exercise itself.
const sharedMovements = <String, String>{
  'barbell_full_squat': 'squat',
  'narrow_stance_squats': 'squat',
  'speed_squats': 'squat',
  'wide_stance_barbell_squat': 'squat',
  'front_squat_clean_grip': 'front_barbell_squat',
  'narrow_stance_leg_press': 'leg_press',
  'axle_deadlift': 'deadlift',
  'narrow_stance_hack_squats': 'hack_squat',

  'wide_grip_barbell_bench_press': 'bench_press',
  'close_grip_ez_bar_press': 'close_grip_barbell_bench_press',
  'hammer_grip_incline_db_bench_press':
      'incline_dumbbell_bench_with_palms_facing_in',
  'wide_grip_decline_barbell_bench_press': 'decline_barbell_bench_press',
  'dumbbell_shoulder_press': 'seated_dumbbell_press',
  'barbell_shoulder_press': 'seated_barbell_military_press',

  'decline_smith_press': 'smith_machine_decline_press',
  'push_up_wide': 'pushups',
  'incline_push_up_medium': 'incline_push_up',
  'incline_push_up_wide': 'incline_push_up',
  'push_ups_with_feet_elevated': 'decline_push_up',

  'reverse_grip_bent_over_rows': 'row',
  'bent_over_two_arm_long_bar_row': 't_bar_row_with_handle',
  'underhand_cable_pulldowns': 'close_grip_front_lat_pulldown',
  'v_bar_pulldown': 'close_grip_front_lat_pulldown',

  'reverse_barbell_curl': 'barbell_curl',
  'reverse_cable_curl': 'standing_biceps_cable_curl',
  'seated_palms_down_barbell_wrist_curl': 'wrist_curl',
  'triceps_pushdown_v_bar_attachment': 'triceps_pushdown',
  'reverse_grip_triceps_pushdown': 'triceps_pushdown',
  'ez_bar_skullcrusher': 'lying_triceps_press',
  'standing_dumbbell_reverse_curl': 'biceps_curl',
  'machine_bicep_curl': 'machine_preacher_curls',
  'seated_dumbbell_palms_down_wrist_curl':
      'seated_dumbbell_palms_up_wrist_curl',
  'seated_one_arm_dumbbell_palms_up_wrist_curl':
      'seated_dumbbell_palms_up_wrist_curl',
  'seated_one_arm_dumbbell_palms_down_wrist_curl':
      'seated_dumbbell_palms_up_wrist_curl',
  'parallel_bar_dip': 'dips',

  'one_arm_kettlebell_clean': 'kettlebell_dead_clean',

  'barbell_guillotine_bench_press': 'neck_press',
  'reverse_triceps_bench_press': 'close_grip_barbell_bench_press',
  'incline_dumbbell_flyes_with_a_twist': 'incline_dumbbell_flyes',
  'incline_push_up_reverse_grip': 'incline_push_up_close_grip',
  'dumbbell_lying_rear_lateral_raise': 'lying_rear_delt_raise',
  'dumbbell_lying_one_arm_rear_lateral_raise': 'lying_one_arm_lateral_raise',
  'one_arm_supinated_dumbbell_triceps_extension':
      'one_arm_pronated_dumbbell_triceps_extension',
  'dumbbell_one_arm_triceps_extension':
      'standing_one_arm_dumbbell_triceps_extension',
  'seated_bent_over_one_arm_dumbbell_triceps_extension':
      'seated_bent_over_two_arm_dumbbell_triceps_extension',
  'standing_bent_over_one_arm_dumbbell_triceps_extension':
      'tricep_dumbbell_kickback',
  'standing_bent_over_two_arm_dumbbell_triceps_extension':
      'tricep_dumbbell_kickback',

  'one_arm_kettlebell_row': 'two_arm_kettlebell_row',
  'one_arm_long_bar_row': 't_bar_row_with_handle',
  'bent_over_one_arm_long_bar_row': 't_bar_row_with_handle',
  'seated_one_arm_cable_pulley_rows': 'seated_cable_rows',
  'cable_rope_rear_delt_rows': 'low_pulley_row_to_neck',

  'alternate_hammer_curl': 'hammer_curl',
  'alternate_incline_dumbbell_curl': 'incline_dumbbell_curl',
  'flexor_incline_dumbbell_curls': 'incline_dumbbell_curl',
  'zottman_curl': 'biceps_curl',
  'standing_inner_biceps_curl': 'biceps_curl',
  'seated_dumbbell_inner_biceps_curl': 'seated_dumbbell_curl',
  'two_arm_dumbbell_preacher_curl': 'one_arm_dumbbell_preacher_curl',
  'zottman_preacher_curl': 'one_arm_dumbbell_preacher_curl',
  'standing_one_arm_cable_curl': 'standing_biceps_cable_curl',
  'overhead_cable_curl': 'high_cable_curls',
  'palms_down_wrist_curl_over_a_bench':
      'palms_up_barbell_wrist_curl_over_a_bench',
  'palms_down_dumbbell_wrist_curl_over_a_bench':
      'palms_up_dumbbell_wrist_curl_over_a_bench',
  'seated_two_arm_palms_up_low_pulley_wrist_curl': 'cable_wrist_curl',

  'rope_crunch': 'cable_crunch',
  'seated_leg_tucks': 'seated_flat_bench_leg_pull_in',

  'speed_box_squat': 'box_squat_with_bands',
  'wide_stance_stiff_legs': 'stiff_legged_barbell_deadlift',
  'snatch_deadlift': 'clean_deadlift',
  'snatch_pull': 'clean_pull',
  'clean_shrug': 'shrug',
  'heaving_snatch_balance': 'snatch_balance',
  'scissors_jump': 'split_jump',
  'split_squats': 'split_jump',
  '3_4_sit_up': 'sit_up',
  'v_bar_pullup': 'chin_up',
  'kipping_muscle_up': 'muscle_up',
  'pushups_close_and_wide_hand_positions': 'pushups',
  'power_partials': 'side_raise',
  'one_arm_kettlebell_para_press':
      'one_arm_kettlebell_military_press_to_the_side',
  'lying_close_grip_barbell_triceps_press_to_chin': 'lying_triceps_press',
  'standing_low_pulley_one_arm_triceps_extension': 'overhead_triceps_extension',

  'double_kettlebell_alternating_hang_clean': 'alternating_hang_clean',
  'dumbbell_lying_supination': 'external_rotation',

  'box_jump_multiple_response': 'front_box_jump',
  'chest_push_multiple_response': 'chest_push_single_response',
  'catch_and_overhead_throw': 'standing_two_arm_overhead_throw',
  'stride_jump_crossover': 'side_to_side_box_shuffle',
};
