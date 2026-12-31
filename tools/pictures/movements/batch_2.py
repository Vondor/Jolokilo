# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Chest, back and arms."""

import math

from ..parts import (
    CARD,
    FOOT,
    FOREARM,
    SHIN,
    SHOULDERS,
    SUPPORT,
    THIGH,
    TORSO,
    UPPER_ARM,
    Leg,
    at,
    barbell,
    barbell_front,
    bench,
    between,
    cable_tower,
    disc,
    dot,
    draw,
    drawn,
    dumbbell,
    front,
    front_arms,
    front_lying,
    leg,
    line,
    moving,
    pose,
    rope,
    smaller,
    swing,
    up_down,
)


def incline_press(lowered, load=barbell):
    """From the upper chest, elbows under the wrists, to straight arms."""
    hip, lean = (206, 306), 135
    shoulder = at(hip, lean, TORSO)
    hand = (shoulder[0] + 42, shoulder[1] - 14) if lowered else at(shoulder, 86, 121.9)
    held = load(hand)
    return draw(
        pose(hip, lean, hand, leg(hip, (306, 386)), elbow=-1),
        [
            *bench(at(at(hip, 225, 33), 135, -4), at(at(hip, 225, 33), 135, 158), 120),
            *bench((186, 338), (236, 338), 214),
            *held.behind,
        ],
        held.near,
        held.front,
    ) + up_down(350, lowered, 190)


def dips(lowered, upright=False):
    """Between two bars: down until the elbows are bent at a right angle."""
    hand, lean = (206, 214), 64 if lowered else 76
    shoulder = (hand[0] + 44, hand[1] - 55) if lowered else at(hand, 90, 121.9)
    if upright:
        lean, shoulder = 88, (hand[0] + 30, hand[1] - 66) if lowered else shoulder
    hip = at(shoulder, lean + 180, TORSO)
    knee = at(hip, -84, THIGH)
    ankle = at(knee, 194, SHIN)
    rail = [(154, 214), (350, 214)]
    return draw(
        pose(hip, lean, hand, Leg(knee, ankle, at(ankle, 230, FOOT)), elbow=-1),
        [line([(350, 130), (350, 400)], 10, SUPPORT), line([(290, 399), (390, 399)], 10, SUPPORT)],
        [line(rail, 20, CARD), line(rail, 10, SUPPORT)],
    ) + up_down(400, lowered, 190)


def fly(lowered):
    """Seen from the head: the arms, slightly bent, open to the sides."""
    x, y = 230, 288
    arms = front_arms(x, y, (154, -8) if lowered else (26, -118), -1)
    discs = [shape for *_, hand in arms for shape in disc(hand).front]
    ways = [
        [(2 * x - px, py) for px, py in way] if mirrored else way
        for way in [swing((x + SHOULDERS, y), 158, 28, 62)]
        for mirrored in (False, True)
    ]
    return front_lying(x, y, arms, discs) + [
        shape for way in ways for shape in moving(way, not lowered)
    ]


def pull_up(lowered):
    """Seen from the front: from straight arms until the chin is above the bar."""
    x, bar_y, grip = 205, -36, 78
    drop = math.sqrt(121.9**2 - (grip - SHOULDERS) ** 2) if lowered else 22
    hip = (x, bar_y + drop + TORSO)
    frame = [(x - 130, 392), (x - 130, bar_y), (x + 130, bar_y), (x + 130, 392)]
    shapes = front(
        hip,
        front_arms(x, bar_y + drop, (grip, -drop), -1),
        feet=14,
        near=[line(frame, 20, CARD), line(frame, 10, SUPPORT)],
    )
    return smaller(shapes, 0.76) + up_down(400, lowered, 200)


def back_extension(lowered):
    """The legs stay on the slope; the back turns only at the hips, until the body is one line."""
    ankle, slope = (112, 346), 43
    hip = at(ankle, slope, SHIN + THIGH - 0.05)
    lean = -48 if lowered else slope
    shoulder = at(hip, lean, TORSO)
    hand = at(at(shoulder, lean + 180, 4), lean - 90, 37)  # in front of the chest
    rest = [at(at(hip, slope + 180, share), slope - 90, 27) for share in (22, 72)]
    foot = at(ankle, slope - 90, FOOT)
    plate = [at(at(ankle, slope + 180, 18), slope - 90, share) for share in (-14, 40)]
    beam = between(*rest, 0.5)
    return draw(
        pose(
            hip, lean, hand, Leg(at(ankle, slope, SHIN), ankle, foot), elbow=-1, hollow=True
        ),
        [
            line([plate[1], beam], 10, SUPPORT),
            line([beam, (beam[0] + 16, 400)], 10, SUPPORT),
            line([(plate[1][0] - 22, 399), (beam[0] + 50, 399)], 10, SUPPORT),
            line(plate, 10, SUPPORT),
            line(rest, 20, SUPPORT),
        ],
        front=[dot(at(at(ankle, slope, 16), slope + 90, 24), 12, SUPPORT)],
    ) + moving(swing(hip, 172, -26, 18), not lowered)


def shrug(lowered):
    """Seen from the front: only the shoulders move, up towards the ears."""
    x, lift = 200, 0 if lowered else 24
    hip = (x, 200)
    arms = front_arms(x, hip[1] - TORSO - lift, (58, 120))
    bar_y = arms[0][-1][1]
    held = barbell_front(x, bar_y)
    return front(hip, arms, lift, near=held) + up_down(400, lowered, 170)


def across_a_bench(lowered, hand, load, ways):
    """Only the shoulders lie on the bench, which is seen from its end; the hips
    are lower."""
    shoulder = (184, 262)
    hip = at(shoulder, -20, TORSO)
    return draw(
        pose(hip, 160, hand(shoulder), leg(hip, (372, 386)), elbow=-1, neck=170),
        [
            line([(180, 300), (180, 398)], 10, SUPPORT),
            line([(152, 399), (208, 399)], 10, SUPPORT),
            line([(160, 300), (200, 300)], 24, SUPPORT),
        ],
        load(hand(shoulder)),
    ) + ways


def pullover(lowered):
    """Across a flat bench: the almost straight arms bring the weight over the head."""

    def hand(shoulder):
        return at(shoulder, 158, 121) if lowered else at(shoulder, 90, 121.9)

    def held(hand):
        # Held by its upper end, so the arms are in front of it.
        return dumbbell((hand[0], hand[1] + 26), 90, 1.8).near

    return across_a_bench(
        lowered, hand, held, moving(swing((184, 262), 164, 108, 142)[::-1], not lowered)
    )


def biceps_curl(lowered):
    """Seen from the front, palms forward: the upper arms stay at the sides."""
    hip = (200, 200)
    elbow = (45, 61.6)
    hand = at(elbow, -88 if lowered else 70, FOREARM)
    arms = front_arms(hip[0], hip[1] - TORSO, hand, -1)
    held = [shape for *_, end in arms for shape in dumbbell(end, size=0.9).near]
    return front(hip, arms, over=held) + up_down(400, lowered, 170)


def hammer_curl(lowered):
    """Seen from the side, thumbs up: only the elbow bends."""
    hip = (180, 203.05)
    shoulder = at(hip, 88, TORSO)
    elbow = at(shoulder, -94, UPPER_ARM)
    turn = -80 if lowered else 42
    hand = at(elbow, turn, FOREARM)
    body = pose(hip, 88, hand, leg(hip, (178, 386)), elbow=-1)
    held = dumbbell(hand, turn + 90).near
    return draw(body, front=held) + moving(swing(elbow, 118, -48, 12), not lowered)


def triceps_pushdown(lowered, roped=False):
    """At a high pulley: from level forearms down, the elbows stay at the sides."""
    hip = (180, 203.05)
    shoulder = at(hip, 84, TORSO)
    elbow = at(shoulder, -98, UPPER_ARM)
    hand = at(elbow, 8 if lowered else -72, FOREARM)
    held = cable_tower(hand, 0 if lowered else 60)
    if roped:
        held = rope(held, hand, -80)
    body = pose(hip, 84, hand, leg(hip, (178, 386)), elbow=-1)
    return draw(body, *held) + up_down(310, not lowered, 230)


MOVEMENTS = drawn(
    incline_press,
    dips,
    fly,
    pull_up,
    back_extension,
    shrug,
    pullover,
    biceps_curl,
    hammer_curl,
    triceps_pushdown,
)
