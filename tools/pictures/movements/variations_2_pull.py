# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""More variations for back and biceps."""

import math

from ..parts import (
    CARD,
    FIGURE,
    FOREARM,
    SHIN,
    SUPPORT,
    THIGH,
    TORSO,
    UPPER_ARM,
    WEIGHT,
    Leg,
    at,
    bench,
    beside,
    between,
    cable_tower,
    disc,
    dot,
    draw,
    drawn,
    dumbbell,
    front,
    front_arms,
    leg,
    line,
    low_tower,
    machine,
    moving,
    pivot_of,
    plate_machine,
    pose,
    rope,
    seat,
    swing,
    up_down,
)
from .batch_1 import row
from .batch_3 import wrist_curl
from .variations_pull import preacher_curl
from .variations_push import small_disc

ARM = UPPER_ARM + FOREARM - 0.1


# Rows and pulls


def bent_over_two_dumbbell_row(lowered):
    """Palms to the legs, so the dumbbell is seen from its end."""
    return row(lowered, disc)


def on_slanted_bench(lowered, load, hands):
    """Face down on a slanted bench, the toes on the floor."""
    hip, lean = (188, 252), 42
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -90, ARM) if lowered else hands
    low = at(hip, lean - 90, 33)
    held = load(hand)
    return draw(
        pose(hip, lean, hand, leg(hip, (74, 376), -30), elbow=-1, neck=48),
        [
            line([at(low, lean, 40), (at(low, lean, 40)[0], 398)], 10, SUPPORT),
            line([(166, 399), (at(low, lean, 40)[0] + 30, 399)], 10, SUPPORT),
            line([at(low, lean, -22), at(low, lean, 104)], 20, SUPPORT),
            *held.behind,
        ],
        held.near,
        held.front,
    )


def dumbbell_incline_row(lowered):
    """The chest stays on the bench, so only the arms work."""
    return on_slanted_bench(lowered, dumbbell, (232, 246)) + up_down(390, lowered, 230)


def leverage_iso_row(lowered):
    """Sitting with the chest at a pad: the handles come to the ribs. The arm of
    the machine turns above the head, so the plates behind it go up."""
    hip, lean = (196, 292), 88
    shoulder = at(hip, lean, TORSO)
    far, close = at(shoulder, -14, ARM), (shoulder[0] + 18, shoulder[1] + 58)
    pivot = pivot_of(far, close, -160)
    hand = far if lowered else close
    turn = -math.degrees(math.atan2(hand[1] - pivot[1], hand[0] - pivot[0]))
    held = plate_machine(
        pivot,
        hand,
        at(pivot, turn - 94, 104),
        (420, 398),
        (420, pivot[1]),
        pivot,
        radius=28,
        corner=at(pivot, turn + 40, 96),
    )
    pad = [(shoulder[0] + 36, shoulder[1] + 10), (shoulder[0] + 36, shoulder[1] + 54)]
    return draw(
        pose(hip, lean, hand, leg(hip, (282, 386)), elbow=-1, hollow=False),
        [
            *seat(hip),
            line([between(*pad, 0.5), (336, between(*pad, 0.5)[1]), (336, 398)], 10, SUPPORT),
            line(pad, 20, SUPPORT),
            *held.behind,
        ],
        front=held.front,
    ) + moving([(340, 150), (398, 150)], lowered)


def inverted_row(lowered):
    """Hanging under a fixed bar with the body in one line, heels on the floor.
    The bar ends at the lower chest, the elbows behind the back."""
    ankle, slope = (396, 380), 10.99 if lowered else 29.8
    knee = at(ankle, 180 - slope, SHIN)
    hip = at(knee, 180 - slope, THIGH)
    grip = at(ankle, 180 - 36, 240)
    return draw(
        pose(hip, 180 - slope, grip, Leg(knee, ankle, at(ankle, 74, 30)), elbow=-1),
        [
            line([(grip[0], 150), (grip[0], 398)], 10, SUPPORT),
            line([(grip[0] - 40, 399), (grip[0] + 40, 399)], 10, SUPPORT),
        ],
        front=[dot(grip, 14, CARD), dot(grip, 10, SUPPORT)],
    ) + up_down(400, lowered, 200)


def suspended_row(lowered):
    """Leaning back on two straps, the body in one line; the chest comes to the
    hands."""
    ankle, slope = (286, 384), 48 if lowered else 70
    knee = at(ankle, 180 - slope, SHIN)
    hip = at(knee, 180 - slope, THIGH)
    shoulder = at(hip, 180 - slope, TORSO)
    hand = at(shoulder, 21, ARM) if lowered else (shoulder[0] + 32, shoulder[1] + 38)
    hook = (404, 62)
    return draw(
        pose(hip, 180 - slope, hand, Leg(knee, ankle, at(ankle, 8, 30)), elbow=-1),
        [
            line([(404, 40), (404, 400)], 10, SUPPORT),
            line([hand, hook], 6, SUPPORT),
            dot(hook, 10, SUPPORT),
        ],
        front=[
            line([at(hand, 110, 22), at(hand, -70, 22)], 18, CARD),
            line([at(hand, 110, 22), at(hand, -70, 22)], 9, SUPPORT),
            dot(hand, 11, FIGURE),
        ],
    ) + moving([(330, 250), (376, 204)][::-1], lowered)


def shoulders_up(lowered, load, near=(), hand=(58, 120), feet=22, behind=()):
    x, lift = 200, 0 if lowered else 24
    low = 200
    arms = front_arms(x, low - TORSO - lift, hand)
    held = load(arms)
    return front((x, low), arms, lift, feet, behind=held[0], near=held[1], over=held[2])


def dumbbell_shrug(lowered):
    """Palms to the body, the arms stay straight."""

    def load(arms):
        return [], [], [shape for *_, hand in arms for shape in small_disc(hand).front]

    return shoulders_up(lowered, load) + up_down(400, lowered, 170)


def face_pull(lowered):
    """The rope comes towards the face, the elbows go high and out, so the upper
    arms look short."""
    hip, lean = (146, 203.05), 92
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, 16, ARM) if lowered else (shoulder[0] + 58, shoulder[1] - 32)
    held = rope(cable_tower(hand, 0 if lowered else 60, (330, 48), 400), hand, 196)
    if not lowered:
        held = rope(held, hand, 132)
    body = pose(hip, lean, hand, leg(hip, (150, 386)), elbow=-1, neck=90)
    if not lowered:
        body = body._replace(elbow=(shoulder[0] - 10, shoulder[1] - 6))
    return draw(body, *held) + moving([(240, 180), (306, 180)], lowered)


# Curls


def ez_bar(x, y, half=104, plate=26):
    """From the front: the bend of the bar shows between the hands and beside them."""
    ways = (0, -5), (18, 7), (34, -5), (56, 5), (half, 5), (half + 18, 5)
    points = [(x - dx, y + dy) for dx, dy in ways[::-1]] + [(x + dx, y + dy) for dx, dy in ways[1:]]
    return [
        line(points, 8, WEIGHT),
        *(
            line([(end, y + 5 - plate), (end, y + 5 + plate)], 16, WEIGHT)
            for end in (x - half, x + half)
        ),
    ]


def ez_bar_curl(lowered):
    x, low = 200, 200
    hand = at((45, 61.6), -96 if lowered else 94, FOREARM)
    arms = front_arms(x, low - TORSO, hand, -1)
    return front((x, low), arms, near=ez_bar(x, arms[0][-1][1])) + up_down(400, lowered, 170)


def dumbbell_alternate_bicep_curl(lowered):
    """One arm curls, the other waits below."""
    x, low = 200, 200
    down, up = (at((45, 61.6), turn, FOREARM) for turn in (-88, 70))
    left = front_arms(x, low - TORSO, down, -1)[0]
    right = front_arms(x, low - TORSO, down if lowered else up, -1)[1]
    held = [shape for *_, end in (left, right) for shape in dumbbell(end, size=0.9).near]
    return front((x, low), [left, right], over=held) + up_down(400, lowered, 170)


def concentration_curls(lowered):
    """Sitting and leaning forward, the elbow at the inside of the thigh."""
    hip, lean = (146, 292), 54
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -72, UPPER_ARM)
    hand = at(elbow, -88 if lowered else 52, FOREARM)
    return draw(
        pose(hip, lean, hand, leg(hip, (252, 386)), elbow=-1, neck=62),
        bench((104, 323), (184, 323), 118, 168),
        front=small_disc(hand).front,
    ) + moving(swing(elbow, 104, -40, 18), not lowered)


def machine_preacher_curls(lowered):
    """As the preacher curl, with handles that turn around the elbows."""

    def load(hand, elbow):
        corner = (elbow[0] + 70, elbow[1] + 34)
        held = machine(
            elbow,
            hand,
            (390, 398),
            (390, corner[1]),
            corner,
            elbow,
            stack=390,
            lifted=0 if lowered else 50,
        )
        return held._replace(front=[*beside(elbow, hand, -1), *held.front])

    return preacher_curl(lowered, load)


def cable_preacher_curl(lowered):
    def load(hand, elbow):
        return low_tower(hand, 0 if lowered else 60, (344, 380), 398)

    return preacher_curl(lowered, load)


def one_arm_dumbbell_preacher_curl(lowered):
    return preacher_curl(lowered, lambda hand, elbow: small_disc(hand))


def seated_dumbbell_palms_up_wrist_curl(lowered):
    return wrist_curl(lowered, lambda hand: disc(hand, 20))


MOVEMENTS = drawn(
    bent_over_two_dumbbell_row,
    dumbbell_incline_row,
    leverage_iso_row,
    inverted_row,
    suspended_row,
    dumbbell_shrug,
    face_pull,
    ez_bar_curl,
    dumbbell_alternate_bicep_curl,
    concentration_curls,
    machine_preacher_curls,
    cable_preacher_curl,
    one_arm_dumbbell_preacher_curl,
    seated_dumbbell_palms_up_wrist_curl,
)
