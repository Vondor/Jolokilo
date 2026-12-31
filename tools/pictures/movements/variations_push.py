# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Variations of bench press, overhead press and triceps."""

from ..extras import free_arm
from ..parts import (
    FOREARM,
    PLATE,
    SHIN,
    SUPPORT,
    TORSO,
    UPPER_ARM,
    Leg,
    at,
    barbell,
    bench,
    disc,
    draw,
    drawn,
    dumbbell,
    front,
    front_arms,
    leg,
    line,
    machine,
    moving,
    plate_machine,
    pose,
    seat,
    smaller,
    smith,
    swing,
    up_down,
)
from .approved import bench_press
from .batch_2 import dips, incline_press, triceps_pushdown
from .batch_3 import overhead_triceps_extension


def dumbbell_bench_press(lowered):
    """Palms to the feet, so the dumbbell is seen from its end."""
    return bench_press(lowered, disc)


def dumbbell_bench_press_with_neutral_grip(lowered):
    """Palms facing each other, so the whole dumbbell is seen."""
    return bench_press(lowered, dumbbell)


def rail_beyond(at, plate=PLATE):
    """The upright of the machine on the side of the feet, away from what one lies
    or leans on."""
    return smith(at, plate, post=66)


def smith_machine_bench_press(lowered):
    return bench_press(lowered, rail_beyond, rail=True)


def close_grip_barbell_bench_press(lowered):
    return bench_press(lowered, close=True)


def incline_dumbbell_press(lowered):
    return incline_press(lowered, disc)


def incline_dumbbell_bench_with_palms_facing_in(lowered):
    return incline_press(lowered, dumbbell)


def decline_barbell_bench_press(lowered, load=barbell, rail=False, reach=None):
    """Head low, the legs held by pads; the bar comes to the lower chest. On a
    `rail` it moves straight up; `reach` says from the shoulder where the hands are
    instead."""
    hip, slope = (246, 266), 17
    shoulder = at(hip, slope + 180, TORSO)
    knee = at(hip, slope, 93)
    ankle = at(knee, -78, SHIN)
    hand = (shoulder[0] + 48, shoulder[1] - 32) if lowered else at(shoulder, 84, 121.9)
    if rail:
        hand = (shoulder[0] + 44, shoulder[1] - (34 if lowered else 113.6))
    if reach:
        hand = reach(shoulder)
    held = load(hand)
    under = [at(at(hip, slope - 90, 33), slope, along) for along in (-128, 84)]
    pads = [at(at(knee, -78, along), side, 25) for along, side in ((62, 12), (14, 192))]
    return draw(
        pose(hip, slope + 180, hand, Leg(knee, ankle, at(ankle, -4, 30)), elbow=-1),
        [
            *bench(*under, 146, 306),
            line([(312, 398), (380, 398)], 10, SUPPORT),
            line([(372, 398), pads[0]], 10, SUPPORT),
            *held.behind,
        ],
        held.near,
        [*held.front, ("dot", SUPPORT, pads[0], 13)],
    ) + up_down(410, lowered, 150)


def machine_bench_press(lowered, plates=False):
    """Sitting upright, the back at the pad: from level forearms with the elbows
    behind the body straight forward."""
    hip, lean = (166, 292), 94
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -120, UPPER_ARM)
    hand = at(elbow, 0, FOREARM) if lowered else at(shoulder, -14, 121.9)
    pivot = (shoulder[0] + 36, 62)
    frame = (90, 398), (90, 62), pivot
    if plates:
        held = plate_machine(pivot, hand, at(pivot, -52 if lowered else -22, 104), *frame)
    else:
        held = machine(pivot, hand, *frame, stack=90, lifted=0 if lowered else 40)
    return draw(
        pose(hip, lean, hand, leg(hip, (256, 386)), elbow=-1),
        [*held.behind, *seat(hip, lean)],
        held.near,
        held.front,
    ) + moving([(346, 210), (412, 210)], not lowered)


def leverage_chest_press(lowered):
    """The same press on a machine that is loaded with plates."""
    return machine_bench_press(lowered, plates=True)


def dumbbells_overhead(lowered, load, hip=(200, 200), **figure):
    """From the front: from ears height, forearms upright, to straight arms."""
    arms = front_arms(hip[0], hip[1] - TORSO, (84, -36) if lowered else (34, -121.8), -1)
    held = [load(hand) for *_, hand in arms]
    over = [shape for one in held for shape in (*one.near, *one.front)]
    return front(hip, arms, over=over, **figure)


def small_disc(at):
    return disc(at, 20)


def standing_dumbbell_press(lowered):
    return smaller(dumbbells_overhead(lowered, dumbbell), 0.8) + up_down(380, lowered, 180)


def standing_palms_in_dumbbell_press(lowered):
    return smaller(dumbbells_overhead(lowered, small_disc), 0.8) + up_down(380, lowered, 180)


def seated_dumbbell_press(lowered):
    x, low = hip = (200, 281)
    rest = [
        line([(x, low - 70), (x, low - 8)], 86, SUPPORT),
        line([(x, low + 26), (x, 398)], 10, SUPPORT),
        line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        line([(x - 30, low + 26), (x + 30, low + 26)], 20, SUPPORT),
    ]
    return smaller(
        dumbbells_overhead(lowered, dumbbell, hip, sitting=True, behind=rest), 0.96
    ) + up_down(390, lowered, 180)


def seated_barbell_military_press(lowered, load=barbell, reach=38):
    """Upright on a bench with a back rest: from the collarbones to straight arms."""
    hip, lean = (160, 292), 90
    shoulder = at(hip, lean, TORSO)
    up = (UPPER_ARM + FOREARM - 0.1) ** 2
    top = 4 if load is barbell else reach
    hand = (shoulder[0] + reach, shoulder[1] + 2) if lowered else (
        shoulder[0] + top, shoulder[1] - (up - top**2) ** 0.5
    )
    held = load(hand)
    return draw(
        pose(hip, lean, hand, leg(hip, (250, 386)), elbow=-1, neck=82),
        [*held.behind, *seat(hip, lean)],
        held.near,
        held.front,
    ) + up_down(350, lowered, 190)


def smith_machine_overhead_shoulder_press(lowered):
    return seated_barbell_military_press(lowered, rail_beyond, 30)


def machine_shoulder_military_press(lowered, plates=False):
    """From the height of the chin, the elbows under the hands, to straight arms."""
    hip, lean = (225 if plates else 190, 292), 92
    shoulder = at(hip, lean, TORSO)
    hand = (shoulder[0] + 41.6, shoulder[1] - 14) if lowered else at(shoulder, 84, 121.9)
    pivot = (84 if plates else 92, 155)
    frame = (pivot[0], 398), pivot
    if plates:
        held = plate_machine(pivot, hand, at(pivot, -8 if lowered else 32, 72), *frame)
    else:
        held = machine(pivot, hand, *frame, stack=92, lifted=0 if lowered else 50)
    return draw(
        pose(hip, lean, hand, leg(hip, (hip[0] + 90, 386)), elbow=-1),
        [*seat(hip, lean), *held.behind],
        held.near,
        held.front,
    ) + up_down(hip[0] + 170, lowered, 190)


def leverage_shoulder_press(lowered):
    """The same press on a machine that is loaded with plates."""
    return machine_shoulder_military_press(lowered, plates=True)


def triceps_pushdown_rope_attachment(lowered):
    return triceps_pushdown(lowered, roped=True)


def cable_rope_overhead_triceps_extension(lowered):
    return overhead_triceps_extension(lowered, roped=True)


def lying_triceps_press(lowered, to_chin=False):
    """The upper arms stay upright, the bar comes to the forehead or `to_chin`; then the
    head is off the end of the bench."""
    hip = (284, 288)
    shoulder = at(hip, 180, TORSO)
    elbow = at(shoulder, 72 if to_chin else 93, UPPER_ARM)
    low = 217 if to_chin else 190
    hand = at(elbow, low if lowered else 91, FOREARM)
    held = barbell(hand, 30)
    start = 172 if to_chin else 116
    return draw(
        pose(hip, 180, hand, leg(hip, (372, 386)), elbow=-1, neck=196 if to_chin else None),
        [*bench((start, 320), (300, 320), max(start + 14, 150), 280), *held.behind],
        front=held.front,
    ) + moving(swing(elbow, 96, 112, 166)[::-1], not lowered)


def lying_close_grip_barbell_triceps_press_to_chin(lowered):
    return lying_triceps_press(lowered, to_chin=True)


def one_above(hand):
    """One dumbbell in both hands, which lie under its upper end: that end stays
    visible above them."""
    return dumbbell((hand[0], hand[1] - 1), 90, 1.35, 16, 26)


def standing_dumbbell_triceps_extension(lowered):
    """The elbows stay up beside the head, the dumbbell goes behind it."""
    hip = (202, 203.05)
    elbow = at(at(hip, 88, TORSO), 88, UPPER_ARM)
    hand = at(elbow, 206 if lowered else 90, FOREARM)
    body = pose(hip, 88, hand, leg(hip, (200, 386)), elbow=-1, neck=74)
    held = one_above(hand).near
    shapes = draw(body, near=held)
    return smaller(shapes, 0.8) + up_down(350, lowered, 160)


def bench_dips(lowered):
    """Hands on the bench behind the back; the body goes down close to it."""
    hand = (150, 290)
    shoulder = (178, 232) if lowered else (158, 168.5)
    lean = 92
    hip = at(shoulder, lean + 180, TORSO)
    return draw(
        pose(hip, lean, hand, leg(hip, (303, 384), 62), elbow=-1),
        bench((60, 312), (146, 312), 78, 128),
    ) + up_down(380, lowered, 220)


def dips_triceps_version(lowered):
    """Trunk upright, elbows close to the body."""
    return dips(lowered, upright=True)


def tricep_dumbbell_kickback(lowered, one=False):
    """Bent forward with a held back, the upper arm level beside the body: only
    the forearm moves. With `one` arm the other hand lies on the thigh."""
    hip, lean = (140, 226), 24
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, 188, UPPER_ARM)
    turn = 274 if lowered else 190
    hand = at(elbow, turn, FOREARM)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    held = dumbbell(hand, turn + 90, 0.9).near
    other = free_arm(shoulder, (204, 262), 1) if one else []
    return draw(body, near=other, front=held) + moving(
        swing(elbow, 96, 254, 212), not lowered
    )


def standing_bent_over_one_arm_dumbbell_triceps_extension(lowered):
    return tricep_dumbbell_kickback(lowered, one=True)


MOVEMENTS = drawn(
    dumbbell_bench_press,
    dumbbell_bench_press_with_neutral_grip,
    smith_machine_bench_press,
    close_grip_barbell_bench_press,
    incline_dumbbell_press,
    incline_dumbbell_bench_with_palms_facing_in,
    decline_barbell_bench_press,
    machine_bench_press,
    leverage_chest_press,
    standing_dumbbell_press,
    standing_palms_in_dumbbell_press,
    seated_dumbbell_press,
    seated_barbell_military_press,
    smith_machine_overhead_shoulder_press,
    machine_shoulder_military_press,
    leverage_shoulder_press,
    triceps_pushdown_rope_attachment,
    cable_rope_overhead_triceps_extension,
    lying_triceps_press,
    lying_close_grip_barbell_triceps_press_to_chin,
    standing_dumbbell_triceps_extension,
    bench_dips,
    dips_triceps_version,
    tricep_dumbbell_kickback,
    standing_bent_over_one_arm_dumbbell_triceps_extension,
)
