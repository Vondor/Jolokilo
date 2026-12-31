# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Third round for the belly."""

import math

from ..parts import (
    CARD,
    FOOT,
    FOREARM,
    SHIN,
    SUPPORT,
    THIGH,
    TORSO,
    UPPER_ARM,
    WEIGHT,
    Leg,
    at,
    barbell,
    bench,
    dot,
    draw,
    drawn,
    kneeling,
    leg,
    line,
    moving,
    pose,
    smaller,
    swing,
)
from .variations_2_core import LYING, curled, limb

ARM = UPPER_ARM + FOREARM - 0.1


def crunch_legs_on_exercise_ball(lowered):
    """The calves lie on the ball."""
    return curled(lowered, limb(LYING, 86, -2), behind=[dot((302, 347), 54, SUPPORT)])


def crunch_with(lowered, hip, hand, load=(), away=150):
    """The crunch with the arms somewhere else; `hand` says where, from the
    shoulder and the slant of the back."""
    lean, neck = (180, 176) if lowered else (146, 138)
    waist = at(hip, 180, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    held = hand(shoulder, lean)
    ankle = (hip[0] + 112, 386)
    return draw(
        pose(hip, lean, held, leg(hip, ankle), elbow=-1, neck=neck, low=180),
        near=load(held) if load else (),
    ) + moving(swing(waist, away, 164, 164 - 4800 / away), not lowered)


def crunch_hands_overhead(lowered):
    """The straight arms stay in line with the back."""

    def hand(shoulder, lean):
        return at(shoulder, lean - 3, ARM)

    return crunch_with(lowered, (272, 379), hand, away=196)


def weighted_crunches(lowered):
    """A ball held at the chest."""

    def hand(shoulder, lean):
        return at(at(shoulder, lean + 180, 62), lean - 62, FOREARM)

    return crunch_with(
        lowered, LYING, hand, lambda at: [dot(at, 29, CARD), dot(at, 24, WEIGHT)]
    )


def bent_knee_hip_raise(lowered):
    """The knees stay bent: from just above the floor to the chest, until the hips
    leave the floor."""
    shoulder = (132, 379)
    lean = 180 if lowered else 198
    hip = at(shoulder, lean - 180, TORSO)
    legs = limb(hip, 48, -44) if lowered else limb(hip, 122, 30)
    return draw(pose(hip, lean, at(shoulder, -4, 121.8), legs, elbow=-1, neck=176)) + moving(
        swing((234, 379), 200, 28, 54), not lowered
    )


def leg_pull_in(lowered):
    """On the floor: from stretched legs the knees come to the chest."""
    hip = (214, 379)
    legs = limb(hip, 4, 0) if lowered else limb(hip, 112, 0)
    return draw(
        pose(hip, 180, at(at(hip, 180, TORSO), -4, 121.8), legs, elbow=-1, neck=176)
    ) + moving([(320, 300), (386, 300)], lowered)


def seated_flat_bench_leg_pull_in(lowered):
    """Sitting across a bench and holding on to it: legs out, then knees and
    chest towards each other."""
    hip, lean = (188, 292), 126 if lowered else 104
    legs = limb(hip, -6, -6) if lowered else limb(hip, 50, -22)
    return draw(
        pose(hip, lean, (150, 312), legs, elbow=-1, neck=108 if lowered else 92),
        bench((112, 324), (226, 324), 132, 206),
    ) + moving([(300, 210), (366, 210)], lowered)


def dead_bug(lowered):
    """The back stays on the floor; one leg stretches out while the other one waits
    above the hip."""
    hip = (204, 379)
    waits = limb(hip, 90, 0)
    legs = [waits] if lowered else [limb(hip, 12, 6), waits]
    hand = at(at(hip, 180, TORSO), 88, ARM)
    return draw(pose(hip, 180, hand, *legs, elbow=-1, neck=176)) + moving(
        [(330, 240), (396, 240)], not lowered
    )


def mountain_climbers(lowered):
    """From the push-up position one knee comes under the chest."""
    ankle, slope = (62, 361), 19
    knee = at(ankle, slope, SHIN)
    hip = at(knee, slope, THIGH)
    shoulder = at(hip, slope, TORSO)
    straight = Leg(knee, ankle, at(ankle, -82, FOOT))
    legs = [straight] if lowered else [straight, limb(hip, -27, 190, 70)]
    return draw(
        pose(hip, slope, (shoulder[0] + 2, 387), *legs, elbow=-1, neck=slope + 6)
    ) + moving([(180, 210), (246, 190)], not lowered)


def exercise_ball_pull_in(lowered):
    """Hands on the floor, shins on the ball: the knees roll it to the chest."""
    shoulder, hand = (344, 268), (350, 388)
    if lowered:
        hip = at(shoulder, 186, TORSO)
        knee = at(hip, 186, THIGH)
        ankle, ball = at(knee, 185, SHIN), (112, 354)
    else:
        hip = at(shoulder, 154, TORSO)
        knee = at(hip, -48, THIGH)
        ankle, ball = at(knee, 183, SHIN), (258, 354)
    lean = 6 if lowered else -26
    return draw(
        pose(hip, lean, hand, Leg(knee, ankle, at(ankle, 200, 28)), elbow=-1, neck=4),
        [dot(ball, 49, SUPPORT)],
    ) + moving([(150, 200), (216, 200)], not lowered)


def hanging_pike(lowered):
    """Hanging: from bent knees the legs stretch up to the bar."""
    grip = (170, -36)
    shoulder = at(grip, -90, ARM)
    lean = 96 if lowered else 118
    hip = at(shoulder, lean + 180, TORSO)
    legs = limb(hip, 0, -88, 80) if lowered else limb(hip, 80, 80, 60)
    post = 84
    return smaller(
        draw(
            pose(hip, lean, grip, legs, elbow=-1, neck=80),
            [
                line([(post, -36), (post, 398)], 10, SUPPORT),
                line([grip, (post, -36)], 10, SUPPORT),
            ],
            front=[dot(grip, 14, CARD), dot(grip, 10, SUPPORT)],
        ),
        0.76,
    ) + moving(swing((206, 246), 170, -14, 26), not lowered)


def barbell_ab_rollout_on_knees(lowered):
    """Kneeling: far out with a held back, then the hips pull the bar back until it
    is below the shoulders."""
    knee, high = (136, 386), 353
    hip = at(knee, 40 if lowered else 90, THIGH)
    lean = 4 if lowered else math.degrees(math.asin((hip[1] - high + 121.5) / TORSO))
    shoulder = at(hip, lean, TORSO)
    hand = (shoulder[0] + math.sqrt(121.9**2 - (high - shoulder[1]) ** 2), high)
    body = pose(hip, lean, hand, kneeling(hip, knee), elbow=-1, neck=lean + 6)
    return smaller(draw(body, *barbell(hand)), 0.86) + moving([(320, 190), (386, 190)], lowered)


MOVEMENTS = drawn(
    crunch_hands_overhead,
    crunch_legs_on_exercise_ball,
    weighted_crunches,
    bent_knee_hip_raise,
    leg_pull_in,
    seated_flat_bench_leg_pull_in,
    dead_bug,
    mountain_climbers,
    exercise_ball_pull_in,
    hanging_pike,
    barbell_ab_rollout_on_knees,
)
