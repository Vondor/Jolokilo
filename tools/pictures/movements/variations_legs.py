# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Variations of squat, deadlift, lunge and calf raise."""

import math

from ..extras import bare_bar
from ..parts import (
    CARD,
    FIGURE,
    FOOT,
    PLATE,
    SHIN,
    SUPPORT,
    THIGH,
    TORSO,
    UPPER_ARM,
    WEIGHT,
    Leg,
    at,
    bar,
    barbell,
    barbell_front,
    bench,
    between,
    dot,
    draw,
    drawn,
    dumbbell,
    front_arms,
    front_wide,
    hang,
    hips,
    joint,
    kettlebell,
    leg,
    line,
    moving,
    on_back,
    pose,
    smaller,
    smith,
    up_down,
)
from .batch_1 import heels, lunge, on_toes

NOTHING = [], [], []


def squatting(lowered, hold, load, lean=66, low=(162, 332), behind=()):
    """The deep squat; `hold` says, from hip and lean, where the hands are and to
    which side the elbow bends, or where it is."""
    hip, lean = (low, lean) if lowered else ((198, 206), 86)
    hand, elbow = hold(hip, lean)
    held = load(hand) if load else NOTHING
    side = elbow if isinstance(elbow, int) else 1
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=side, hollow=True)
    if side != elbow:
        body = body._replace(elbow=elbow)
    return draw(body, [*behind, *held[0]], held[1], held[2]) + up_down(
        350, lowered, 310 if lowered else 200
    )


def on_shoulders(hip, lean):
    return on_back(hip, lean), 1


def on_chest(hip, lean):
    """The bar lies on the front of the shoulders, below the chin.

    The elbows point forward. The hands are wider apart than the elbows, so from
    the side the forearm looks shorter than it is.
    """
    shoulder = at(hip, lean, TORSO)
    return at(shoulder, lean - 68, 29), at(shoulder, lean - 95, UPPER_ARM)


def front_barbell_squat(lowered):
    return squatting(lowered, on_chest, barbell, 74, (172, 332))


def goblet_squat(lowered):
    """The weight close to the chest, the elbows below the hands."""
    def hold(hip, lean):
        return at(at(hip, lean, TORSO), -22, 44), -1

    return squatting(lowered, hold, kettlebell, 72, (168, 332))


def dumbbell_squat(lowered):
    def hold(hip, lean):
        return hang(hip, lean, -90), -1

    return squatting(lowered, hold, dumbbell, 62, (160, 318))


def bodyweight_squat(lowered):
    """The arms point forward for balance."""
    def hold(hip, lean):
        return hang(hip, lean, 4), -1

    return squatting(lowered, hold, None, 60)


def smith_machine_squat(lowered):
    """The bar stays on its rail, so the hips move under it."""
    (x, y), lean = ((157, 332), 66) if lowered else ((190, 206), 89)
    hip = (x + 185 - on_back((x, y), lean)[0], y)
    hand = on_back(hip, lean)
    body = pose(hip, lean, hand, leg(hip, (212, 386)), hollow=True)
    return draw(body, *smith(hand)) + up_down(350, lowered, 310 if lowered else 200)


def barbell_squat_to_a_bench(lowered):
    """The hips go back until they touch the bench: thighs level, not deeper."""
    return squatting(
        lowered, on_shoulders, barbell, 56, (136, 303), bench((92, 334), (152, 334), 104, 140)
    )


def sumo_deadlift(lowered):
    """From the front: feet wide, knees over them, the hands between the legs."""
    x, feet = 200, 92
    low, torso = (296, 64) if lowered else (222, 102)
    y = low - torso
    arms = front_arms(x, y, (28, 121.4))
    return front_wide(
        (x, low), torso, arms, feet, over=barbell_front(x, arms[0][-1][1])
    ) + up_down(400, lowered, 200)


def trap_bar_deadlift(lowered):
    """Standing inside the bar: the weight is beside the feet, the trunk more upright."""
    hip, lean = ((139, 300), 42) if lowered else ((198, 203.05), 88)
    hand = hang(hip, lean, -90)
    frame = line([(hand[0] - 62, hand[1]), (hand[0] + 62, hand[1])], 8, WEIGHT)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    held = barbell(hand)
    return draw(body, held.behind, [line(frame[2], 14, CARD), frame], held.front) + up_down(
        350, lowered
    )


def stiff_legged_barbell_deadlift(lowered, load=barbell):
    """The knees keep their small bend, so the bar gets deeper than in the
    Romanian deadlift. Here, too, the hips go back."""
    hip, lean = ((150, 211), 4) if lowered else ((198, 203.05), 88)
    hand = hang(hip, lean, -103 if lowered else -83)
    body = pose(
        hip, lean, hand, leg(hip, (200, 386)), elbow=-1, neck=14 if lowered else None, hollow=True
    )
    return draw(body, *load(hand)) + hips(72 if lowered else 98, hip[1], lowered)


def stiff_legged_dumbbell_deadlift(lowered):
    return stiff_legged_barbell_deadlift(lowered, dumbbell)


def wide_stance_stiff_legs(lowered):
    """From the front, where one sees how far apart the feet are: the legs stay almost
    straight, the trunk comes down level and points at the viewer."""
    x, low, feet = 220, 222, 100
    torso = -4 if lowered else TORSO
    y = low - torso
    arms = front_arms(x, y, (50, 121), -1)
    held = barbell_front(x, y + 121, 142, PLATE - 2)
    shapes = front_wide((x, low), torso, arms, feet, over=held)
    return shapes + up_down(420, lowered, 200)


def good_morning(lowered):
    """The bare bar lies on the upper back while the hips go back."""
    hip, lean = ((144, 215), 18) if lowered else ((198, 203.05), 88)
    hand = on_back(hip, lean, 80 if lowered else 65)
    body = pose(
        hip, lean, hand, leg(hip, (200, 386)), neck=24 if lowered else None, hollow=True
    )
    return draw(body, *bare_bar(hand)) + hips(62 if lowered else 98, hip[1], lowered)


def barbell_lunge(lowered):
    return lunge(lowered, barbell, on_shoulders=True)


def dumbbell_rear_lunge(lowered):
    """One foot steps back and returns beside the other; the arrows show its way."""
    ankle = (270, 386)
    hip = (173, 300) if lowered else (268, 203.05)
    other = leg(hip, (49, 364), -65) if lowered else leg(hip, ankle)
    hand = hang(hip, 88, -90)
    way = [(124, 318), (62, 318)] if lowered else [(218, 384), (152, 384)]
    return draw(
        pose(hip, 88, hand, other, leg(hip, ankle), elbow=-1), *dumbbell(hand)
    ) + moving(way, lowered)


def split_squat_with_dumbbells(lowered):
    """The back foot lies on a bench; the front foot does the work."""
    hip = (188, 300) if lowered else (192, 222)
    legs = leg(hip, (82, 312), 200), leg(hip, (258, 386))
    hand = hang(hip, 86, -90)
    held = dumbbell(hand)
    return draw(
        pose(hip, 86, hand, *legs, elbow=-1),
        bench((36, 340), (100, 340), 48, 88),
        held.near,
    ) + up_down(370, lowered)


def dumbbell_step_ups(lowered, load=dumbbell, on_shoulders=False):
    """The whole foot on the box; the leg on the box lifts the body."""
    step = (258, 314)
    hip = (176, 214) if lowered else (256, 314 - 182.9)
    other = leg(hip, (160, 386) if lowered else step)
    lean = 80 if lowered else 88
    hand = on_back(hip, lean) if on_shoulders else hang(hip, lean, -90)
    held = load(hand)
    elbow = 1 if on_shoulders else -1
    shapes = draw(
        pose(hip, lean, hand, other, leg(hip, step), elbow=elbow),
        [bar(216, 332, 100, 72, 4, SUPPORT), *held[0]],
        held[1],
        held[2],
    )
    return smaller(shapes, 0.8) + up_down(380, lowered, 220)


def seated_calf_raise(lowered):
    """Knees bent, the pad on the thighs; only the heels move."""
    ball, foot = (262, 366), 20 if lowered else -42
    ankle = at(ball, foot + 180, FOOT)
    hip = (150, 292)
    knee = joint(hip, ankle, THIGH, SHIN, 1)
    pad = (knee[0] - 10, knee[1] - 28)
    pivot = (372, 300)
    plate = between(pad, pivot, 0.62)
    cushion = [(pad[0] - 20, pad[1]), (pad[0] + 20, pad[1])]
    return draw(
        pose(hip, 80, (pad[0] - 8, pad[1] - 8), Leg(knee, ankle, ball), elbow=-1),
        [
            *bench((112, 323), (186, 323), 124, 174),
            bar(248, 379, 66, 25, 4, SUPPORT),
            line([ball, (280, 366)], 22, FIGURE),
            line([pivot, (pivot[0], 398)], 10, SUPPORT),
            line([pad, pivot], 8, WEIGHT),
            dot(plate, 30, WEIGHT),
            dot(plate, 7, CARD),
            dot(pivot, 10, SUPPORT),
        ],
        front=[line(cushion, 26, CARD), line(cushion, 16, WEIGHT)],
    ) + moving([(200, 392), (200, 352)], not lowered)


def standing_dumbbell_calf_raise(lowered):
    hip, feet, block = on_toes(lowered)
    hand = hang(hip, 88, -90)
    held = dumbbell(hand)
    shapes = draw(pose(hip, 88, hand, feet, elbow=-1), block, held.near)
    return smaller(shapes, 0.88) + heels(lowered)


def smith_machine_calf_raise(lowered):
    """The hips give way a little, because the bar stays on its rail."""
    hip, feet, block = on_toes(lowered)
    lean = 90 + math.degrees((hip[0] - 192) / TORSO)
    hand = on_back(hip, lean)
    held = smith(hand, top=-40, post=66)
    shapes = draw(pose(hip, lean, hand, feet), [*held.behind, *block], [], held.front)
    return smaller(shapes, 0.88) + heels(lowered)


MOVEMENTS = drawn(
    front_barbell_squat,
    goblet_squat,
    dumbbell_squat,
    bodyweight_squat,
    smith_machine_squat,
    barbell_squat_to_a_bench,
    sumo_deadlift,
    trap_bar_deadlift,
    stiff_legged_barbell_deadlift,
    wide_stance_stiff_legs,
    stiff_legged_dumbbell_deadlift,
    good_morning,
    barbell_lunge,
    dumbbell_rear_lunge,
    split_squat_with_dumbbells,
    dumbbell_step_ups,
    seated_calf_raise,
    standing_dumbbell_calf_raise,
    smith_machine_calf_raise,
)
