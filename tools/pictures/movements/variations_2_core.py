# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Variations of crunch, leg raise and plank."""

import math

from ..parts import (
    CARD,
    FIGURE,
    FLOOR,
    FOOT,
    FOREARM,
    NECK,
    SHIN,
    SHOULDERS,
    SUPPORT,
    THIGH,
    TORSO,
    UPPER_ARM,
    WEIGHT,
    Leg,
    Load,
    at,
    bench,
    cable_tower,
    clock,
    curve,
    disc,
    dot,
    draw,
    drawn,
    fold,
    front_legs,
    front_limbs,
    kneeling,
    leg,
    line,
    machine,
    moving,
    pose,
    rope,
    seat,
    smaller,
    swing,
    up_down,
)

LYING = (232, 379)


def limb(hip, thigh, shin, foot=75):
    """A leg by the angles of thigh and shin; the foot is turned from the shin."""
    knee = at(hip, thigh, THIGH)
    ankle = at(knee, shin, SHIN)
    return Leg(knee, ankle, at(ankle, shin + foot, FOOT))


def behind_head(shoulder, neck):
    """The hand at the back of the head, the elbow in front of it."""
    return at(at(shoulder, neck, 42), neck - 90, 8)


def sit_up(lowered):
    """The whole back leaves the floor, until it makes a V with the thighs."""
    lean = 180 if lowered else 122
    hand = behind_head(at(LYING, lean, TORSO), lean)
    return draw(pose(LYING, lean, hand, leg(LYING, (344, 386)), elbow=-1, neck=lean - 4)) + moving(
        swing(LYING, 186, 160, 130), not lowered
    )


def curled(lowered, legs, hip=LYING, slope=0, behind=()):
    """The crunch with other legs: only the shoulder blades come up."""
    flat = 180 + slope
    lean, neck = (flat, flat - 4) if lowered else (flat - 34, flat - 42)
    waist = at(hip, flat, TORSO / 2)
    hand = behind_head(at(waist, lean, TORSO / 2), neck)
    return draw(pose(hip, lean, hand, legs, elbow=-1, neck=neck, low=flat), behind) + moving(
        swing(waist, 150, flat - 16, flat - 48), not lowered
    )


def tuck_crunch(lowered):
    """The thighs upright and the shins level, as if on an invisible chair."""
    return curled(lowered, limb(LYING, 90, 0))


def decline_crunch(lowered):
    """On a bench whose lower end is at the head; pads hold the legs."""
    slope, hip = 17, (262, 262)
    legs = limb(hip, slope, -78, 74)
    under = [at(at(hip, slope - 90, 33), slope, along) for along in (-172, 80)]
    pads = [at(at(legs.knee, -78, along), side, 25) for along, side in ((62, 12), (14, 192))]
    held = [
        *bench(*under, 134, 318),
        line([(326, 398), (394, 398)], 10, SUPPORT),
        line([(386, 398), pads[0]], 10, SUPPORT),
    ]
    return [*curled(lowered, legs, hip, slope, held), dot(pads[0], 13, SUPPORT)]


def exercise_ball_crunch(lowered):
    """The lower back lies on the ball, the feet stand on the floor."""
    hip = (246, 292)
    ball = dot((210, 353), 50, SUPPORT)
    return curled(lowered, leg(hip, (332, 386)), hip, 6, [ball])


def reverse_crunch(lowered):
    """The hips leave the floor and the knees come to the chest; the shoulders
    and the arms stay down."""
    shoulder = (132, 379)
    lean = 180 if lowered else 198
    hip = at(shoulder, lean - 180, TORSO)
    legs = limb(hip, 90, 0) if lowered else limb(hip, 122, 30)
    return draw(pose(hip, lean, at(shoulder, -4, 121.8), legs, elbow=-1, neck=176)) + moving(
        swing((234, 379), 200, 28, 54), not lowered
    )


def flat_bench_leg_pull_in(lowered):
    """On a bench: from stretched legs the knees come to the chest, the shins
    stay level."""
    hip = (206, 286)
    legs = limb(hip, 0, 0) if lowered else limb(hip, 116, 0)
    return draw(
        pose(hip, 180, (212, 319), legs, elbow=-1), bench((40, 318), (216, 318), 70, 190)
    ) + moving([(310, 240), (376, 240)], lowered)


def hanging_leg_raise(lowered):
    """From the side: the straight legs rise until they are level."""
    grip = (170, -36)
    shoulder = at(grip, -90, UPPER_ARM + FOREARM - 0.1)
    hip = at(shoulder, 272 if lowered else 276, TORSO)
    turn = -88 if lowered else 0
    post = 84
    return smaller(
        draw(
            pose(hip, 92 if lowered else 96, grip, limb(hip, turn, turn, 60), elbow=-1, neck=80),
            [line([(post, -36), (post, 398)], 10, SUPPORT), line([grip, (post, -36)], 10, SUPPORT)],
            front=[dot(grip, 14, CARD), dot(grip, 10, SUPPORT)],
        ),
        0.76,
    ) + moving(swing((190, 246), 178, -52, -16), not lowered)


def knee_hip_raise_on_parallel_bars(lowered):
    """The back at the pad, the forearms on the rests: the knees come up."""
    hip = (182, 172)
    shoulder = at(hip, 90, TORSO)
    elbow = at(shoulder, -84, UPPER_ARM)
    hand = at(elbow, 2, FOREARM)
    legs = limb(hip, -88, -92, 60) if lowered else limb(hip, 6, -90)
    rest = [(elbow[0] - 14, elbow[1] + 20), (elbow[0] + 62, elbow[1] + 20)]
    shapes = draw(
        pose(hip, 90, hand, legs, elbow=-1),
        [
            line([(128, 58), (128, 398)], 10, SUPPORT),
            line([(96, 399), (216, 399)], 10, SUPPORT),
            line([(146, 64), (146, 180)], 20, SUPPORT),
        ],
        [line(rest, 20, CARD), line(rest, 12, SUPPORT)],
    )
    return smaller(shapes, 0.88) + moving(swing(hip, 184, -46, -12), not lowered)


def cable_crunch(lowered):
    """Kneeling: the hips stay, the back rounds and the elbows go to the thighs."""
    hip = (168, 294)
    low, lean = (84, 76) if lowered else (62, -4)
    waist = at(hip, low, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    neck = 66 if lowered else -34
    hand = at(at(shoulder, neck, NECK), neck - 34 if lowered else neck + 62, 48 if lowered else 42)
    held = cable_tower(hand, 0 if lowered else 70, (300, 48), 418)
    return draw(
        pose(hip, lean, hand, kneeling(hip), elbow=-1, neck=neck, low=low),
        *rope(held, hand, -94 if lowered else 200),
    ) + up_down(366, not lowered, 150)


def ab_crunch_machine(lowered):
    """Handles beside the head, the shins behind pads: chest and knees come
    towards each other."""
    hip = (170, 292)
    low, lean = (92, 92) if lowered else (84, 46)
    shoulder = at(at(hip, low, TORSO / 2), lean, TORSO / 2)
    neck = 90 if lowered else 40
    hand = at(at(shoulder, neck, NECK), neck - 58, 42)
    legs = limb(hip, -2, -88) if lowered else limb(hip, 20, -74)
    pivot, below = (118, 214), (166, 352)
    corner = at(pivot, 91 if lowered else 50, 148)
    shin = at(at(legs.knee, -88 if lowered else -74, 56), 0, 24)
    held = machine(
        pivot, corner, (76, 398), (76, 214), pivot, stack=76, lifted=0 if lowered else 40
    )
    return draw(
        pose(hip, lean, hand, legs, elbow=-1, neck=neck, low=low),
        [
            *held.behind,
            line([pivot, corner, hand], 8, WEIGHT),
            *seat(hip, 92),
            line([below, shin], 8, WEIGHT),
            dot(below, 9, SUPPORT),
        ],
        front=[
            dot(hand, 14, CARD),
            dot(hand, 10, WEIGHT),
            dot(shin, 15, CARD),
            dot(shin, 11, WEIGHT),
        ],
    ) + moving(swing(hip, 205, 24, 48), lowered)


def jackknife_sit_up(lowered):
    """From lying stretched out, straight arms and straight legs meet above the hips."""
    hip = (243 if lowered else 230, 379)
    lean, turn, reach = (180, 0, 180) if lowered else (130, 57, 22)
    hand = at(at(hip, lean, TORSO), reach, UPPER_ARM + FOREARM - 0.1)
    ways = [
        moving(swing(hip, 196, 160, 138), not lowered),
        moving(swing(hip, 196, 21, 46), not lowered),
    ]
    return draw(pose(hip, lean, hand, limb(hip, turn, turn, 62), elbow=-1, neck=lean - 4)) + [
        shape for way in ways for shape in way
    ]


def dumbbell_side_bend(lowered):
    """From the front: the trunk bends to the side of the dumbbell and comes back
    up; the other hand lies on the hip."""
    x, low = 205, 200
    tilt = -24 if lowered else 0
    waist = (x, low - 18)

    def turned(dx, dy):
        """A point of the upright trunk, measured from the waist."""
        return at(waist, math.degrees(math.atan2(dy, dx)) + tilt, math.hypot(dx, dy))

    top = TORSO - 18
    half = [(13, top + 19), (36, top + 10), (45, top - 8), (31, 22)]
    hips = [(31, low + 8), (16, low + 18)]
    right = [turned(*point) for point in half] + [(x + dx - 0, y) for dx, y in hips]
    left = [turned(-dx, dy) for dx, dy in half] + [(x - dx, y) for dx, y in hips]
    shoulders = [turned(side * SHOULDERS, top) for side in (-1, 1)]
    weight = at(shoulders[1], -86, UPPER_ARM + FOREARM - 0.1)
    rest = (x - 30, low - 4)
    arms = [
        [shoulders[0], fold(shoulders[0], rest, -1), rest],
        [shoulders[1], fold(shoulders[1], weight, 1), weight],
    ]
    head = turned(0, top + NECK)
    return [
        FLOOR,
        *front_limbs(front_legs(x, low, 22), 24),
        curve([*right, *left[::-1]], FIGURE),
        *front_limbs(arms, 20),
        line(shoulders, 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *disc(weight, 22).front,
    ] + moving(swing((x, low), 186, 38, 70), not lowered)


def wheel(hand):
    """A small wheel on the floor, no bigger than a dumbbell seen from its end,
    with a short handle on each side. The near one points out of the picture to
    the viewer; the hand holds it, and it shows on both sides of the fist."""
    middle, end = at(hand, 10.5, 33), at(hand, 190.5, 26)
    handle = line([middle, end], 9, WEIGHT)
    return Load(
        [line([middle, at(middle, 10.5, 31)], 9, WEIGHT), dot(middle, 20, WEIGHT)],
        [line([middle, end], 16, CARD)],
        [handle, dot(hand, 11, FIGURE)],
    )


def ab_roller(lowered):
    """Kneeling: far out with a held back, then the hips pull the wheel back until
    the hands are below the shoulders."""
    knee, high = (136, 386), 390
    hip = at(knee, 40 if lowered else 90, THIGH)
    lean = 4 if lowered else math.degrees(math.asin((hip[1] - high + 121.5) / TORSO))
    shoulder = at(hip, lean, TORSO)
    hand = (shoulder[0] + math.sqrt(121.9**2 - (high - shoulder[1]) ** 2), high)
    body = pose(hip, lean, hand, kneeling(hip, knee), elbow=-1, neck=lean + 6)
    return smaller(draw(body, *wheel(hand)), 0.9) + moving([(320, 230), (386, 230)], lowered)


def side_bridge(_):
    """Held, not moved. From the front, chest to the viewer: the body lies on its
    side in one line, the lower forearm on the floor, the other arm points up."""
    hip, slope = (232, 321), 16.6

    def lying(along, up):
        """A point by its way from the hip to the head, and to the upper side."""
        return at(at(hip, slope, along), slope + 90, up)

    top = TORSO
    half = [(top + 19, 13), (top + 10, 36), (top - 8, 45), (40, 31), (-8, 31), (-18, 16)]
    body = [lying(*point) for point in half] + [lying(x, -up) for x, up in half[::-1]]
    legs = [
        [lying(0, 16 * side), lying(-THIGH, 15 * side), lying(-THIGH - SHIN, 13 * side)]
        for side in (-1, 1)
    ]
    low, high = lying(top, -SHOULDERS), lying(top, SHOULDERS)
    elbow = at(low, -88, UPPER_ARM)
    arms = [
        [low, elbow, (elbow[0] + 46, elbow[1])],  # it also points at the viewer
        [high, at(high, 92, UPPER_ARM), at(high, 91, UPPER_ARM + FOREARM)],
    ]
    head = lying(top + NECK, 0)
    return [
        FLOOR,
        *front_limbs(legs, 24),
        curve(body, FIGURE),
        *front_limbs(arms, 20),
        line([low, high], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *(dot(arm[-1], 11, FIGURE) for arm in arms),
    ] + clock((150, 190))


MOVEMENTS = drawn(
    sit_up,
    tuck_crunch,
    exercise_ball_crunch,
    decline_crunch,
    reverse_crunch,
    flat_bench_leg_pull_in,
    jackknife_sit_up,
    hanging_leg_raise,
    knee_hip_raise_on_parallel_bars,
    cable_crunch,
    ab_crunch_machine,
    dumbbell_side_bend,
    ab_roller,
    side_bridge,
)
