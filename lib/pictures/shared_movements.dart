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
};
