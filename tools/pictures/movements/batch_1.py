# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Legs, row and overhead press."""

from ..parts import (
    CARD,
    FIGURE,
    FOOT,
    SHIN,
    SUPPORT,
    THIGH,
    TORSO,
    WEIGHT,
    Leg,
    at,
    bar,
    barbell,
    bench,
    dot,
    draw,
    drawn,
    dumbbell,
    hang,
    hips,
    joint,
    leg,
    lever,
    line,
    moving,
    on_back,
    pose,
    smaller,
    swing,
    up_down,
)


def leg_press(lowered):
    """A sled on a slope of 45 degrees; the back stays on the pad."""
    hip = (150, 322)
    ankle = at(hip, 45, 130 if lowered else 176)
    sole = at(ankle, 45, 18)
    rail, pad = at(hip, -90, 78), at(hip, 228, 33)
    plate = at(sole, 45, 42)
    return draw(
        pose(hip, 138, (152, 346), leg(hip, ankle, 135), elbow=-1, neck=125),
        behind=[
            line([rail, at(rail, 45, 330)], 10, SUPPORT),
            *bench(at(pad, 138, 135), at(pad, 138, -14), 80),
            line([sole, plate], 12, WEIGHT),
            line([at(sole, 135, 48), at(sole, -45, 50)], 12, WEIGHT),
            dot(plate, 32, WEIGHT),
            dot(plate, 7, CARD),
        ],
    ) + moving([(330, 340), (375, 295)], not lowered)


def lunge(lowered, load=dumbbell, on_shoulders=False):
    """The feet stay where they are; below, the back knee is just above the floor."""
    hip = (186, 300) if lowered else (178, 238)
    legs = leg(hip, (62, 364), -65), leg(hip, (283, 386))
    hand = on_back(hip, 88) if on_shoulders else hang(hip, 88, -90)
    elbow = 1 if on_shoulders else -1
    return draw(pose(hip, 88, hand, *legs, elbow=elbow), *load(hand)) + up_down(370, lowered)


def deadlift(lowered, load=barbell):
    """The bar starts on the floor, close to the shins, and ends at the thighs.

    A second arrow shows that the hips go back, not only the bar down.
    """
    hip, lean = ((133, 277), 28) if lowered else ((198, 203.05), 88)
    hand = hang(hip, lean, -92 if lowered else -83)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    ways = up_down(350, lowered) + hips(60 if lowered else 98, hip[1], lowered)
    return draw(body, *load(hand)) + ways


def romanian_deadlift(lowered, load=barbell):
    """Almost upright shins and a little bent knees: the hips go far back behind
    the heels, the bar stays close to the legs and ends just below the knees.

    The only arrow is at the hips: one that points down would say "just go down".
    """
    hip, lean = ((132, 226), 15) if lowered else ((198, 203.05), 88)
    hand = hang(hip, lean, -97 if lowered else -83)
    body = pose(
        hip, lean, hand, leg(hip, (200, 386)), elbow=-1, neck=24 if lowered else None, hollow=True
    )
    return draw(body, *load(hand)) + hips(56 if lowered else 98, hip[1], lowered)


def hip_thrust(lowered, load=barbell):
    """The shoulder blades stay on the bench; at the top the shins are upright."""
    shoulder, lean = (128, 288), 136 if lowered else 180
    hip = at(shoulder, lean + 180, TORSO)
    hand = at(hip, lean - 90, 30)
    held = load(hand)
    return draw(
        pose(hip, lean, hand, leg(hip, (318, 386)), elbow=-1),
        [*bench((88, 322), (142, 322), 98, 132), *held.behind],
        held.near,
        held.front,
    ) + up_down(400, lowered)


def leg_curl(lowered):
    """Face down, the knees at the edge of the bench and the pad above the heels."""
    hip, shin = (206, 262), -4 if lowered else 105
    knee = at(hip, -2, THIGH)
    ankle = at(knee, shin, SHIN)
    pad = at(at(knee, shin, 78), shin + 90, 27)
    return draw(
        pose(hip, 178, (92, 345), Leg(knee, ankle, at(ankle, shin - 75, FOOT)), elbow=1, neck=170),
        [
            *bench((92, 294), (282, 294), 130, 262),
            line([(130, 345), (84, 345)], 10, SUPPORT),
        ],
        front=lever(knee, pad),
    ) + moving(swing(knee, 132, 22, 68), not lowered)


def leg_extension(lowered):
    """Upright on the seat, the knees at its edge and the pad on the shins."""
    hip, shin = (178, 276), -100 if lowered else -4
    knee = at(hip, 0, THIGH)
    ankle = at(knee, shin, SHIN)
    pad = at(at(knee, shin, 76), shin + 90, 27)
    return draw(
        pose(hip, 100, (178, 294), Leg(knee, ankle, at(ankle, shin + 85, FOOT)), elbow=-1),
        [
            *bench((150, 307), (250, 307), 170, 232),
            line([(133, 300), (112, 170)], 20, SUPPORT),
        ],
        front=lever(knee, pad),
    ) + moving(swing(knee, 132, -62, -22), not lowered)


def on_toes(lowered):
    """The ball of the foot on a block: heels below it, then high. Gives the hip,
    the leg, and the block with the toes."""
    ball, foot = (218, 354), 24 if lowered else -52
    ankle = at(ball, foot + 180, FOOT)
    hip = at(ankle, 90, SHIN + THIGH - 0.05)
    feet = Leg(joint(hip, ankle, THIGH, SHIN, 1), ankle, ball)
    toes = line([ball, (236, 354)], 22, FIGURE)  # they stay flat
    return hip, feet, [bar(204, 367, 66, 37, 4, SUPPORT), toes]


def heels(lowered):
    return moving([(130, 385), (130, 335)], not lowered)


def calf_raise(lowered):
    """Only the ankles move: the heels sink below the block, then rise high."""
    hip, feet, block = on_toes(lowered)
    shoulder = at(hip, 88, TORSO)
    pad = [at(shoulder, turn, 27) for turn in (145, 35)]
    shapes = draw(
        pose(hip, 88, at(shoulder, 8, 52), feet, elbow=-1),
        [
            line([(330, 60), (330, 400)], 10, SUPPORT),
            *block,
            line([pad[1], (330, 75)], 10, WEIGHT),
        ],
        [],
        [line(pad, 22, CARD), line(pad, 14, WEIGHT)],
    )
    return smaller(shapes, 0.88) + heels(lowered)


def row(lowered, load=barbell, straight=False):
    """The back stays still at a slant, the bar comes to the belly; on a rail it
    can only move `straight` up."""
    hip, lean = (146, 226), 32
    hand = hang(hip, lean, -92) if lowered else (204, 236)
    if straight:
        hand = hang(hip, lean, -99) if lowered else (hang(hip, lean, -99)[0], 238)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    return draw(body, *load(hand)) + up_down(350, lowered)


def overhead_press(lowered, load=barbell):
    """From the front of the shoulders to straight arms over the head."""
    hip = (196, 203.05)
    hand = (238, 106) if lowered else hang(hip, 88, 88)
    body = pose(hip, 88, hand, leg(hip, (194, 386)), elbow=-1, neck=80)
    return smaller(draw(body, *load(hand)), 0.8) + up_down(350, lowered, 200)


MOVEMENTS = drawn(
    leg_press,
    lunge,
    deadlift,
    romanian_deadlift,
    hip_thrust,
    leg_curl,
    leg_extension,
    calf_raise,
    row,
    overhead_press,
)
