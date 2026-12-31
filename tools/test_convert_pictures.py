# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import math
import re
import shutil
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import convert_pictures as c
from pictures import extras, movements
from pictures import parts as m
from pictures.movements.batch_1 import romanian_deadlift, row


class Pictures(unittest.TestCase):
    def test_the_app_has_the_newest_drawings(self):
        self.assertEqual(c.outdated(c.TARGET), [], "Run: python3 tools/convert_pictures.py")

    def test_a_wrong_a_missing_and_a_left_over_file_are_found(self):
        with tempfile.TemporaryDirectory() as folder:
            copy = Path(folder) / "pictures"
            shutil.copytree(c.TARGET, copy)
            (copy / "movements/batch_1.g.dart").write_text("", encoding="utf-8")
            (copy / "movements.g.dart").unlink()
            (copy / "movements/gone.g.dart").write_text("", encoding="utf-8")
            self.assertEqual(
                c.outdated(copy),
                ["movements.g.dart", "movements/batch_1.g.dart", "movements/gone.g.dart"],
            )

    def test_no_exercise_is_drawn_twice(self):
        keys = [key for drawings in movements.BATCHES.values() for key in drawings]
        self.assertEqual(len(keys), len(set(keys)))

    def test_only_a_held_exercise_has_a_single_step(self):
        held = [key for key, draw in movements.MOVEMENTS.items() if len(c.steps(draw)) == 1]
        self.assertEqual(held, ["plank", "side_bridge", "plate_pinch", "balance_board",
                                "isometric_chest_squeezes", "crucifix"])

    def test_a_closed_curve_passes_through_every_point_and_ends_at_the_start(self):
        points = [(0, 0), (10, 0), (10, 10), (0, 10)]
        numbers = c.closed_curve(points, 0.17)
        self.assertEqual(len(numbers), 2 + 6 * len(points))
        pieces = [tuple(numbers[i : i + 2]) for i in range(6, len(numbers), 6)]
        self.assertEqual(pieces, points[1:] + points[:1])

    def test_a_straight_run_stays_straight(self):
        numbers = c.closed_curve([(0, 0), (10, 0), (20, 0), (10, 10)], 0.13)
        self.assertEqual([numbers[9], numbers[13]], [0, 0])

    def test_numbers_are_short(self):
        self.assertEqual(c.dart_numbers([1, 2.0, -0.04, 3.16]), "1, 2, 0, 3.2")

    def test_an_unknown_shape_stops_the_converter(self):
        with self.assertRaises(ValueError):
            c.dart_shape(("star", "figure", [], 0))

    def test_every_muscle_of_the_app_is_drawn(self):
        source = (c.TARGET / "muscle.dart").read_text(encoding="utf-8")
        names = re.findall(r"^  (\w+),", source.split("enum Muscle {")[1].split("}")[0], re.M)
        drawn = {m for m, _ in c.body.FRONT + c.body.BACK if m}
        self.assertEqual(len(names), 17)
        self.assertEqual(drawn, set(names))


VARIATIONS = {
    "with dumbbells": lambda lowered: romanian_deadlift(lowered, load=m.dumbbell),
    "with a small plate": lambda lowered: row(lowered, load=lambda at: m.barbell(at, 30)),
}


def limbs(shapes):
    """The lengths of the parts of the figure: {(width of the line, part): lengths}."""
    found = {}
    for kind, ink, points, width in shapes:
        if kind == "line" and ink == m.FIGURE:
            for part, ends in enumerate(zip(points, points[1:])):
                found.setdefault((width, part), []).append(math.dist(*ends))
    return found


def edges(shape):
    """Left, top, right and bottom of a shape."""
    kind, _, place, size = shape
    if kind == "bar":
        x, y, width, height = place
        return x, y, x + width, y + height
    points = [place] if kind == "dot" else place
    reach = {"dot": size, "line": size / 2}.get(kind, 0)
    xs, ys = zip(*points)
    return min(xs) - reach, min(ys) - reach, max(xs) + reach, max(ys) + reach


def depth(start, end, point):
    """How far the point lies below the line, seen from the back of the body."""
    (ax, ay), (bx, by), (px, py) = start, end, point
    return ((bx - ax) * (py - ay) - (by - ay) * (px - ax)) / math.dist(start, end)


class Movements(unittest.TestCase):
    # Approved as they are (D-006): in the bench press the elbows point at the
    # viewer, so the arms look shorter, and the squat was placed by hand.
    ROUNDED = {
        "bench_press": 30,
        "dumbbell_bench_press": 30,
        "dumbbell_bench_press_with_neutral_grip": 30,
        "smith_machine_bench_press": 30,
        "squat": 5,
        # Here, too, arms or thighs point at the viewer in one of the steps.
        "pushups": 50,
        "incline_push_up": 50,
        "decline_push_up": 50,
        "incline_dumbbell_flyes": 60,
        "butterfly": 40,
        "reverse_machine_flyes": 40,
        "arnold_dumbbell_press": 15,
        "face_pull": 55,
        "side_bridge": 15,
        "thigh_abductor": 60,
        "thigh_adductor": 60,
        "neck_press": 30,
        "one_arm_dumbbell_bench_press": 30,
        "low_cable_crossover": 30,
        "push_ups_with_feet_on_an_exercise_ball": 50,
        "cable_rear_delt_fly": 40,
        "band_pull_apart": 60,
        "low_pulley_row_to_neck": 55,
        "clean": 25,
        "power_clean": 25,
        "hang_clean": 25,
        # The fourth round; the first ones as the squat and the bench press above.
        "side_jackknife": 55,
        "pallof_press": 45,
        "pallof_press_with_rotation": 55,
        "russian_twist": 55,
        "standing_cable_wood_chop": 25,
        "standing_cable_lift": 25,
        "landmine_180s": 35,
        "squat_with_bands": 5,
        "squat_with_chains": 5,
        "reverse_band_power_squat": 5,
        "clean_from_blocks": 25,
        "power_clean_from_blocks": 25,
        "hang_clean_below_the_knees": 25,
        "split_clean": 25,
        "kettlebell_sumo_high_pull": 30,
        "incline_cable_flye": 35,
        "suspended_push_up": 20,
        "bench_press_with_chains": 30,
        "bench_press_with_bands": 30,
        "reverse_band_bench_press": 30,
        "chain_press": 30,
        "kettlebell_arnold_press": 10,
        "standing_bradford_press": 25,
        "bradford_rocky_presses": 25,
        "car_drivers": 40,
        # The fifth round: many of these are drawn half from the front.
        "elbow_to_knee": 60,
        "oblique_crunches": 35,
        "decline_oblique_crunch": 30,
        "alternate_heel_touchers": 55,
        "frog_sit_ups": 45,
        "oblique_crunches_on_the_floor": 55,
        "plate_twist": 35,
        "seated_barbell_twist": 40,
        "cable_russian_twists": 15,
        "kneeling_cable_crunch_with_alternating_oblique_twists": 45,
        "spider_crawl": 60,
        "advanced_kettlebell_windmill": 5,
        "bent_press": 5,
        "rack_delivery": 35,
        "smith_machine_hang_power_clean": 25,
        "monster_walk": 15,
        "mixed_grip_chin": 20,
        "one_arm_chin_up": 35,
        "middle_back_shrug": 20,
        "leverage_shrug": 25,
        "isometric_neck_exercise_front_and_back": 20,
        "isometric_neck_exercise_sides": 20,
        "incline_inner_biceps_curl": 40,
        "external_rotation": 30,
        "dumbbell_lying_supination": 30,
        "push_up_to_side_plank": 45,
        "around_the_worlds": 40,
        "cross_over_with_bands": 30,
        "back_flyes_with_bands": 20,
        "sled_reverse_flye": 35,
        "alternating_deltoid_raise": 20,
        "side_laterals_to_front_raise": 20,
        "dumbbell_scaption": 30,
        "dumbbell_raise": 5,
        "kettlebell_halo": 10,
        "kettlebell_pirate_ships": 30,
        "one_arm_incline_lateral_raise": 20,
        "barbell_incline_shoulder_raise": 20,
        "dumbbell_incline_shoulder_raise": 20,
        "smith_incline_shoulder_raise": 20,
        # The sixth round: worked out in space and seen from the front.
        "iron_cross": 50,
        "bodyweight_flyes": 15,
        "isometric_wipers": 25,
        "plyo_kettlebell_pushups": 35,
        "clock_push_up": 25,
        "decline_dumbbell_flyes": 30,
        "lateral_cone_hops": 25,
        "side_standing_long_jump": 25,
        "lateral_box_jump": 15,
        "lateral_bound": 60,
        "single_leg_lateral_hop": 25,
        "side_hop_sprint": 30,
        "side_to_side_box_shuffle": 25,
        "single_leg_stride_jump": 45,
        "alternate_leg_diagonal_bound": 40,
        "carioca_quick_step": 75,
        "rickshaw_deadlift": 20,
        "rickshaw_carry": 30,
        "yoke_walk": 35,
        "conans_wheel": 45,
        "log_lift": 25,
        "medicine_ball_full_twist": 35,
        "drop_push": 35,
        "incline_push_up_depth_jump": 35,
        "plyo_push_up": 35,
    }

    def steps(self):
        for drawings in (*movements.BATCHES.values(), VARIATIONS):
            for name, movement in drawings.items():
                yield name, movement(True), movement(False)

    def test_limbs_are_equally_long_in_both_steps(self):
        for name, *steps in self.steps():
            if name == "cable_judo_flip":  # first from the front, then from the side
                continue
            first, second = map(limbs, steps)
            self.assertEqual(first.keys(), second.keys(), name)
            for part in first:
                lengths = first[part] + second[part]
                difference = max(lengths) - min(lengths)
                self.assertLess(difference, self.ROUNDED.get(name, 0.01), f"{name}, {part}")

    def test_a_back_that_holds_a_weight_bent_forward_is_hollow_not_round(self):
        # Measured from the drawing: the back edge between buttocks and shoulders.
        found = set()
        for name, *steps in self.steps():
            for step in steps:
                for kind, ink, points, _ in step:
                    if kind != "curve" or ink != m.FIGURE or len(points) != len(m.TRUNK):
                        continue
                    found.add(name)
                    seat, *between, blades = points[1:6]
                    for point in between[1:]:
                        self.assertGreater(depth(seat, blades, point), 3, name)
        self.assertEqual(
            found & set(movements.MOVEMENTS),
            {
                "squat", "deadlift", "romanian_deadlift", "row", "back_extension",
                "front_barbell_squat", "goblet_squat", "dumbbell_squat", "bodyweight_squat",
                "smith_machine_squat", "barbell_squat_to_a_bench", "trap_bar_deadlift",
                "stiff_legged_barbell_deadlift", "stiff_legged_dumbbell_deadlift",
                "good_morning", "bent_over_two_dumbbell_row_with_palms_in",
                "smith_machine_bent_over_row", "one_arm_dumbbell_row", "seated_cable_rows",
                "t_bar_row_with_handle", "straight_arm_pulldown", "tricep_dumbbell_kickback",
                "box_squat", "pull_through", "one_arm_kettlebell_swings",
                "bent_over_two_dumbbell_row",
                "barbell_hack_squat", "clean", "clean_deadlift", "deficit_deadlift",
                "dumbbell_squat_to_a_bench", "freehand_jump_squat",
                "front_barbell_squat_to_a_bench", "front_squats_with_two_kettlebells",
                "hang_clean", "kettlebell_dead_clean", "kettlebell_one_legged_deadlift",
                "kettlebell_pistol_squat", "kettlebell_thruster", "kneeling_squat",
                "overhead_squat", "power_clean", "rack_pulls", "romanian_deadlift_from_deficit",
                "rope_straight_arm_pulldown",
                "seated_bent_over_two_arm_dumbbell_triceps_extension", "seated_good_mornings",
                "smith_machine_stiff_legged_deadlift", "snatch", "stiff_leg_barbell_good_morning",
                "two_arm_kettlebell_row", "zercher_squats",
                # The fourth round.
                "alternating_kettlebell_row", "band_good_morning", "battling_ropes",
                "box_squat_with_bands", "box_squat_with_chains", "clean_and_press",
                "clean_from_blocks", "clean_pull", "deadlift_with_bands", "deadlift_with_chains",
                "double_kettlebell_jerk", "double_kettlebell_push_press",
                "double_kettlebell_snatch", "dumbbell_clean",
                "elevated_cable_rows", "frankenstein_squat", "front_box_jump",
                "good_morning_off_pins", "hang_clean_below_the_knees", "hang_snatch",
                "hang_snatch_below_knees", "hanging_bar_good_morning", "kettlebell_hang_clean",
                "knee_tuck_jump", "muscle_snatch", "olympic_squat", "one_arm_kettlebell_jerk",
                "one_arm_kettlebell_push_press", "one_arm_kettlebell_snatch",
                "one_arm_kettlebell_split_jerk", "one_arm_kettlebell_split_snatch",
                "one_arm_overhead_kettlebell_squats", "one_arm_side_deadlift", "overhead_slam",
                "power_clean_from_blocks", "power_jerk", "power_snatch",
                "power_snatch_from_blocks", "push_press_behind_the_neck", "rack_pull_with_bands",
                "reverse_band_box_squat", "reverse_band_deadlift", "reverse_band_power_squat",
                "rocket_jump", "shotgun_row", "sled_drag_harness", "sled_push", "sled_row",
                "smith_machine_hip_raise", "smith_machine_pistol_squat", "snatch_balance",
                "snatch_from_blocks",
                "split_clean", "split_jerk", "split_jump", "split_snatch", "squat_with_bands",
                "squat_with_chains", "squats_with_bands", "standing_concentration_curl",
                "standing_long_jump", "two_arm_kettlebell_clean", "two_arm_kettlebell_jerk",
                # The fifth round.
                "band_good_morning_pull_through", "bottoms_up_clean_from_the_hang_position",
                "clean_and_jerk", "jerk_balance", "kneeling_jump_squat", "leverage_deadlift",
                "one_arm_kettlebell_clean_and_jerk", "one_arm_medicine_ball_slam",
                "one_arm_open_palm_kettlebell_clean", "open_palm_kettlebell_clean",
                "smith_machine_hang_power_clean", "squat_jerk", "straight_bar_bench_mid_rows",
                "weighted_jump_squat",
                # The sixth round.
                "atlas_stone_trainer", "atlas_stones", "backward_medicine_ball_throw",
                "bear_crawl_sled_drags", "bench_jump", "bench_sprint", "box_skip",
                "car_deadlift", "chest_push_from_3_point_stance",
                "chest_push_with_run_release", "circus_bell", "depth_jump_leap",
                "double_leg_butt_kick", "dumbbell_seated_box_jump", "fast_skipping",
                "forward_drag_with_press", "frog_hops", "front_cone_hops_or_hurdle_hops",
                "hurdle_hops", "keg_load", "kneeling_arm_drill",
                "linear_3_part_start_technique", "linear_depth_jump",
                "medicine_ball_scoop_throw", "moving_claw_series", "power_stairs",
                "quick_leap", "return_push_from_stance", "sandbag_load",
                "single_leg_butt_kick", "single_leg_hop_progression", "single_leg_push_off",
                "sledgehammer_swings", "tire_flip", "vertical_swing",
                # With one arm; the other hand lies on a leg or at the waist.
                "bent_over_one_arm_long_bar_row", "one_arm_kettlebell_row",
                "one_arm_long_bar_row", "seated_bent_over_one_arm_dumbbell_triceps_extension",
                "seated_one_arm_cable_pulley_rows",
                "standing_bent_over_one_arm_dumbbell_triceps_extension",
                "scissors_jump",
            },
        )

    def test_a_plate_lies_behind_head_and_arms_and_the_bar_beside_the_head(self):
        # D-040. The arms are painted after the head. Smaller discs are dumbbells.
        found = set()
        for name, *steps in self.steps():
            for step in steps:
                dots = [
                    (place, ink, layer, size)
                    for layer, (kind, ink, place, size) in enumerate(step)
                    if kind == "dot"
                ]
                # The largest dark dot of a picture, also where the figure is drawn small.
                head, _, head_layer, radius = max(
                    (d for d in dots if d[1] == m.FIGURE), key=lambda d: d[3]
                )
                for plate in [d for d in dots if d[1] == m.WEIGHT and d[3] > 24]:
                    found.add(name)
                    self.assertLess(plate[2], head_layer, name)
                    self.assertGreater(math.dist(plate[0], head), radius + 7, name)
        self.assertLessEqual(
            {"squat", "front_barbell_squat", "preacher_curl", "leverage_chest_press"}, found
        )

    def test_a_press_on_a_machine_starts_with_the_forearm_in_line_with_the_push(self):
        def forearm(name):
            step = movements.MOVEMENTS[name](True)
            return [points for kind, ink, points, width in step
                    if (kind, ink, width) == ("line", m.FIGURE, 20)][-1][1:]

        for name in ("machine_bench_press", "leverage_chest_press"):
            elbow, hand = forearm(name)
            self.assertAlmostEqual(elbow[1], hand[1], delta=1, msg=name)
            self.assertLess(elbow[0], hand[0], name)
        for name in ("machine_shoulder_military_press", "leverage_shoulder_press"):
            elbow, hand = forearm(name)
            self.assertAlmostEqual(elbow[0], hand[0], delta=1, msg=name)
            self.assertGreater(elbow[1], hand[1], name)

    def arm_of(self, name, lowered):
        """Shoulder, elbow and hand of the arm that lies on top."""
        return [points for kind, ink, points, width in movements.MOVEMENTS[name](lowered)
                if (kind, ink, width) == ("line", m.FIGURE, 20)][-1]

    def test_the_plates_of_a_machine_go_up_with_the_effort(self):
        for name in ("leverage_iso_row", "leverage_incline_chest_press", "leverage_chest_press",
                     "leverage_shoulder_press", "leverage_decline_chest_press",
                     "leverage_high_row", "lying_t_bar_row", "reverse_hyperextension",
                     "hack_squat"):
            low, high = (
                next(place[1] for kind, ink, place, size in movements.MOVEMENTS[name](lowered)
                     if (kind, ink) == ("dot", m.WEIGHT) and size > 24)
                for lowered in (True, False)
            )
            self.assertGreater(low, high + 15, name)

    def test_in_the_hack_squat_the_heels_can_stay_down_and_the_plate_is_in_sight(self):
        step = movements.MOVEMENTS["hack_squat"](True)
        legs = [points for kind, ink, points, width in step if ink == m.FIGURE and kind == "line"]
        (hip, knee), (_, ankle, toes) = legs[0], legs[1]

        def angle(start, end):
            return -math.degrees(math.atan2(end[1] - start[1], end[0] - start[0]))

        sole = angle(ankle, toes)
        self.assertAlmostEqual(angle(hip, knee), sole, delta=8)
        self.assertGreater(angle(ankle, knee) - sole, 60)
        self.assertLess(math.dist(ankle, knee) * math.cos(math.radians(angle(ankle, knee) - sole)),
                        m.FOOT + 1)
        plate, radius = next((place, size) for kind, ink, place, size in step
                             if (kind, ink) == ("dot", m.WEIGHT))
        for points in (points for points in legs if len(points) > 1):
            for start, end in zip(points, points[1:]):
                for share in (0, 0.25, 0.5, 0.75, 1):
                    self.assertGreater(math.dist(plate, m.between(start, end, share)), radius + 21)

    def test_the_elbows_are_where_they_push_or_pull_best(self):
        _, elbow, hand = self.arm_of("dip_machine", True)
        self.assertLess(elbow[1], hand[1] - 30)
        shoulder, elbow, hand = self.arm_of("inverted_row", False)
        self.assertGreater(hand[0], shoulder[0] + 30)
        self.assertGreater(elbow[1], max(shoulder[1], hand[1]) + 40)
        # Push-ups end with the hands beside the chest, not below the face.
        for name in ("pushups", "incline_push_up", "decline_push_up"):
            shoulder, elbow, hand = self.arm_of(name, True)
            self.assertLess(hand[0], shoulder[0], name)

    def test_in_a_curl_the_elbow_stays_below_the_shoulder(self):
        # An arm can bend to two sides; the wrong one puts the elbow into the head.
        found = 0
        for name, *steps in self.steps():
            if "curl" not in name or "leg_curl" in name:
                continue
            if name in ("high_cable_curls", "lying_cable_curl"):  # level, on the floor
                continue
            # Lying on the back, the upper arms point up, away from the head.
            up = name == "lying_close_grip_bar_curl_on_high_pulley"
            found += 1
            for step in steps:
                for kind, ink, points, width in step:
                    if (kind, ink, width) == ("line", m.FIGURE, 20) and len(points) == 3:
                        shoulder, elbow, _ = points
                        if up:
                            self.assertLess(elbow[1], shoulder[1] - 40, name)
                            self.assertLess(abs(elbow[0] - shoulder[0]), 10, name)
                        else:
                            self.assertGreater(elbow[1], shoulder[1] + 40, name)
        self.assertGreater(found, 20)

    def test_no_limb_that_points_at_the_viewer_looks_longer_than_it_is(self):
        # In the views from the front and half from the front a limb may look shorter.
        for batch in ("variations_4_core", "variations_4_pull", "variations_4_push",
                      "variations_5_core", "variations_5_legs", "variations_5_pull",
                      "variations_5_push"):
            for name, movement in movements.BATCHES[batch].items():
                for lowered in (True, False):
                    for (width, part), lengths in limbs(movement(lowered)).items():
                        if width == 20 and part < 2:
                            longest = (m.UPPER_ARM, m.FOREARM)[part]
                            self.assertLess(max(lengths), longest + 3, f"{name}, {part}")

    def test_no_limb_of_the_sixth_round_is_longer_than_it_is(self):
        # Measured against the head, because many of these figures are drawn smaller.
        for batch in ("variations_6_jumps", "variations_6_rest", "variations_6_sideways",
                      "variations_6_strongman", "variations_6_throws"):
            for name, movement in movements.BATCHES[batch].items():
                for lowered in (True, False):
                    step = movement(lowered)
                    share = max(size for kind, ink, _, size in step
                                if (kind, ink) == ("dot", m.FIGURE)) / 24
                    for (width, part), lengths in limbs(step).items():
                        real = {20: (m.UPPER_ARM, m.FOREARM), 24: (m.THIGH, m.SHIN),
                                28: (m.THIGH,)}.get(round(width / share), ())
                        if part < len(real):
                            self.assertLess(max(lengths), real[part] * share + 1,
                                            f"{name}, {part}")

    def test_in_a_jump_both_feet_are_clearly_off_the_floor(self):
        floor = edges(m.FLOOR)[1]
        for name in ("hurdle_hops", "front_cone_hops_or_hurdle_hops", "bench_jump", "frog_hops",
                     "double_leg_butt_kick", "quick_leap", "single_leg_butt_kick",
                     "single_leg_hop_progression", "single_leg_push_off", "vertical_swing",
                     "lateral_cone_hops", "side_standing_long_jump", "lateral_bound",
                     "single_leg_lateral_hop", "single_leg_stride_jump",
                     "alternate_leg_diagonal_bound", "medicine_ball_scoop_throw"):
            lowest = max(edges(shape)[3] for shape in movements.MOVEMENTS[name](False)[1:]
                         if shape[1] == m.FIGURE)
            self.assertLess(lowest, floor - 20, name)

    def test_only_the_forearm_moves_when_the_upper_arm_turns(self):
        for name in ("external_rotation_with_band", "external_rotation_with_cable",
                     "internal_rotation_with_band", "cable_internal_rotation"):
            _, elbow, below = self.arm_of(name, True)
            _, same, above = self.arm_of(name, False)
            self.assertEqual(elbow, same, name)
            self.assertGreater(abs(above[0] - below[0]), 100, name)

    def test_the_hands_of_the_pallof_press_go_another_way_than_the_cable(self):
        _, _, near = self.arm_of("pallof_press", True)
        _, _, far = self.arm_of("pallof_press", False)
        self.assertGreater(math.dist(near, far), 45)
        way = math.atan2(far[1] - near[1], far[0] - near[0])
        pulley = next(shape[2][0] for shape in movements.MOVEMENTS["pallof_press"](False)
                      if shape[:2] == ("line", m.WEIGHT) and shape[3] == 5)
        cable = math.atan2(pulley[1] - far[1], pulley[0] - far[0])
        self.assertGreater(math.degrees(abs(way - cable)), 45)

    def test_a_knee_bends_to_the_side_of_the_toes(self):
        # Seen from the side; measured from the line between hip and ankle.
        other_way = set()
        for name, *steps in self.steps():
            for step in steps:
                for thigh, shin in zip(step, step[1:]):
                    if any(shape[:2] != ("line", m.FIGURE) for shape in (thigh, shin)):
                        continue
                    if len(thigh[2]) != 2 or len(shin[2]) != 3 or thigh[2][1] != shin[2][0]:
                        continue
                    hip, (knee, ankle, toes) = thigh[2][0], shin[2]
                    bend, foot = depth(hip, ankle, knee), depth(hip, ankle, toes)
                    if abs(bend) > 4 and abs(foot) > 4 and bend * foot < 0:
                        other_way.add(name)
        self.assertEqual(
            other_way,
            {
                # Kneeling, the back of the foot lies on the floor or a bench.
                "ab_roller", "barbell_ab_rollout_on_knees", "cable_crunch",
                "floor_glute_ham_raise", "glute_kickback", "kneeling_squat",
                "one_arm_dumbbell_row", "palms_up_barbell_wrist_curl_over_a_bench",
                "palms_up_dumbbell_wrist_curl_over_a_bench",
                # The foot behind lies on a bench, or both on a ball.
                "smith_single_leg_split_squat", "split_squat_with_dumbbells",
                "exercise_ball_pull_in",
                # Sitting with the heels up, so the toes point down.
                "barbell_seated_calf_raise", "dumbbell_seated_one_leg_calf_raise",
                "seated_calf_raise",
                # The fourth round: kneeling; a foot on a bench or in a strap.
                "barbell_rollout_from_bench", "kneeling_high_pulley_row",
                "kneeling_single_arm_high_pulley_row", "natural_glute_ham_raise",
                "one_leg_barbell_squat", "suspended_split_squat",
                # Hanging free, the toes point away.
                "muscle_up",
                # The fifth round: kneeling.
                "kneeling_cable_triceps_extension",
                "kneeling_jump_squat",
                # The sixth round: kneeling.
                "chest_push_single_response", "kneeling_arm_drill",
            },
        )

    def test_in_a_smith_machine_the_bar_stays_on_its_rail(self):
        found = 0
        from_the_front = {"smith_machine_behind_the_back_shrug", "smith_machine_upright_row",
                          "smith_machine_one_arm_upright_row"}
        for name, *steps in self.steps():
            if not name.startswith("smith_"):
                continue
            found += 1
            if name in from_the_front:
                for step in steps:
                    frame = next(place for kind, ink, place, _ in step[1:] if ink == m.SUPPORT
                                 and kind == "line" and len(place) == 4)
                    sleeves = [place for kind, ink, place, _ in step if ink == m.SUPPORT
                               and kind == "line" and len(place) == 2
                               and place[0][0] == place[1][0]]
                    self.assertEqual([place[0][0] for place in sleeves],
                                     [frame[0][0], frame[2][0]], name)
                    bars = [place for kind, ink, place, _ in step if ink == m.WEIGHT
                            and kind == "line" and place[0][1] == place[1][1]]
                    self.assertTrue(bars, name)
                    for sleeve in sleeves:
                        self.assertAlmostEqual((sleeve[0][1] + sleeve[1][1]) / 2, bars[0][0][1],
                                               msg=name)
                continue
            plates = [
                next(place for kind, ink, place, _ in step if (kind, ink) == ("dot", m.WEIGHT))
                for step in steps
            ]
            rails = [next(place for kind, ink, place, _ in step[1:] if ink == m.SUPPORT
                          and kind == "line" and place[0][0] == place[1][0]
                          and place[1][1] - place[0][1] > 300) for step in steps]
            self.assertAlmostEqual(plates[0][0], plates[1][0], delta=1.5, msg=name)
            for plate, rail in zip(plates, rails):
                self.assertAlmostEqual(plate[0], rail[0][0], msg=name)
        self.assertEqual(found, 19)

    def test_in_the_romanian_deadlift_the_hips_go_back_and_the_bar_stays_close(self):
        def places(step):
            leg = next(points for *_, points, width in step if width == 34)
            grip = next(place for kind, _, place, _ in step[::-1] if kind == "dot")
            return *leg, grip

        *_, top = places(romanian_deadlift(False))
        hip, knee, ankle, grip = places(romanian_deadlift(True))
        self.assertLess(hip[0], ankle[0] - 50)
        self.assertLess(abs(knee[0] - ankle[0]), 12)
        self.assertLess(grip[0] - ankle[0], 25)
        self.assertGreater(grip[1], knee[1])
        self.assertGreater(grip[1], top[1])

    def test_nothing_leaves_the_sheet(self):
        width, height = m.SHEET
        for name, *steps in self.steps():
            for shape in [shape for step in steps for shape in step]:
                left, top, right, bottom = edges(shape)
                inside = left >= 4 and top >= 4 and right <= width - 4 and bottom <= height - 4
                self.assertTrue(inside, f"{name}: {shape}")

    def test_only_the_floor_is_as_low_as_the_floor(self):
        floor = edges(m.FLOOR)[1]
        for name, *steps in self.steps():
            for step in steps:
                if step[0][0] == "polygon":
                    continue  # a piece of floor: see the next test
                for shape in step[1:]:
                    self.assertLessEqual(edges(shape)[3], floor + 1.5, f"{name}: {shape}")

    def test_a_lift_ends_standing_upright(self):
        # Except where the split or the drop under the bar is what the exercise is about.
        for name in ("clean", "power_clean", "hang_clean", "power_clean_from_blocks", "snatch",
                     "power_snatch", "power_snatch_from_blocks", "clean_and_jerk", "power_jerk",
                     "squat_jerk", "smith_machine_hang_power_clean", "two_arm_kettlebell_jerk",
                     "double_kettlebell_jerk", "one_arm_kettlebell_jerk",
                     "one_arm_kettlebell_clean_and_jerk", "kneeling_jump_squat",
                     "kettlebell_turkish_get_up_lunge_style",
                     "kettlebell_turkish_get_up_squat_style"):
            step = movements.MOVEMENTS[name](False)
            hip, knee, ankle = next(points for kind, ink, points, _ in step
                                    if (kind, ink) == ("line", m.CARD) and len(points) == 3)
            straight = math.dist(hip, knee) + math.dist(knee, ankle)
            self.assertGreater(math.dist(hip, ankle), 0.99 * straight, name)

    def test_whoever_is_seen_from_above_is_on_a_piece_of_floor(self):
        """Otherwise the figure seems to fly over the line."""
        def inside(corners, x, y):
            sides = [
                (bx - ax) * (y - ay) - (by - ay) * (x - ax)
                for (ax, ay), (bx, by) in zip(corners, [*corners[1:], corners[0]])
            ]
            return all(side > 0 for side in sides) or all(side < 0 for side in sides)

        views = []
        plain = extras.View.__init__

        def noted(view, x, y, turn=55, tilt=12):
            views.append(turn)
            plain(view, x, y, turn, tilt)

        # In these jumps to the side, seen from the front, the feet stand on the line.
        on_the_line = {
            "lateral_cone_hops", "side_standing_long_jump", "lateral_box_jump", "lateral_bound",
            "single_leg_lateral_hop", "side_to_side_box_shuffle", "single_leg_stride_jump",
            "carioca_quick_step", "medicine_ball_full_twist",
        }
        # In the air or on a bench, the feet too.
        off_the_floor = {"side_hop_sprint", "decline_oblique_crunch", "external_rotation",
                         "decline_dumbbell_flyes"}
        found = set()
        with mock.patch.object(extras.View, "__init__", noted):
            for name, movement in movements.MOVEMENTS.items():
                views.clear()
                steps = [movement(lowered) for lowered in (True, False)]
                for step in steps:
                    self.assertEqual(step[0][0] == "polygon", step[0] != m.FLOOR, name)
                if steps[0][0] == m.FLOOR:
                    if views:
                        self.assertIn(name, on_the_line)
                        self.assertLessEqual(set(views), {0, 90}, name)
                    continue
                found.add(name)
                for step in steps:
                    _, ink, corners, _ = step[0]
                    self.assertEqual(ink, m.SUPPORT, name)
                    if name in off_the_floor:
                        continue
                    lowest = max(
                        (point for kind, ink, points, _ in step
                         if (kind, ink) == ("line", m.FIGURE) for point in points),
                        key=lambda point: point[1],
                    )
                    self.assertTrue(inside(corners, *lowest), f"{name}: {lowest}")
        self.assertLessEqual({"elbow_to_knee", "frog_sit_ups", "spider_crawl"}, found)

    def test_nothing_covers_the_number_of_the_step(self):
        # Middle and radius as in lib/pictures/exercise_picture.dart.
        for name, *steps in self.steps():
            for shape in [shape for step in steps for shape in step]:
                left, top, _, _ = edges(shape)
                self.assertFalse(left < 42 + 24 and top < 40 + 24, f"{name}: {shape}")

    def test_a_limb_that_is_too_short_stops_the_drawing(self):
        with self.assertRaises(ValueError):
            m.leg((200, 100), (200, 386))


if __name__ == "__main__":
    unittest.main()
