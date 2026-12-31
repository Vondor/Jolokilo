# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sixth round, the exercises that were left out before, seen from another side; small
movements of the hand get a second, larger picture of the hand in a ring."""

import math

from ..extras import ARM, STANDING, View
from ..parts import (
    CARD,
    FIGURE,
    FOREARM,
    SUPPORT,
    TORSO,
    UPPER_ARM,
    WEIGHT,
    at,
    barbell,
    dot,
    draw,
    drawn,
    hang,
    leg,
    line,
    moving,
    pose,
    smaller,
    swing,
    up_down,
)
from ..space import Trunk, add, disc_at, figure, hull, on_floor, pad, post, times
from .variations_6_strongman import beams


def iron_cross(lowered):
    """Standing with the arms out to the sides; into the squat the straight arms come
    together in front."""
    view = View(230, 381, 35, 14)
    feet = [(0, s * 40, 14) for s in (-1, 1)]
    if lowered:
        body = Trunk((-56, 0, 104), 66)
        hands = [add(body.shoulder(s), (ARM * 0.99, -s * 26, 0)) for s in (-1, 1)]
    else:
        body = Trunk((0, 0, 194), 90)
        hands = [add(body.shoulder(s), (0, s * ARM, 0)) for s in (-1, 1)]

    def held(_, hand):
        x, y = hand
        return [
            *(line([(x - 13, y + dy), (x + 13, y + dy)], 24, CARD) for dy in (-24, 24)),
            line([(x, y - 24), (x, y + 24)], 9, WEIGHT),
            *(line([(x - 13, y + dy), (x + 13, y + dy)], 14, WEIGHT) for dy in (-24, 24)),
            dot(hand, 11, FIGURE),
        ]

    shapes = figure(view, body, hands, feet, held=held)
    shapes = on_floor(smaller(shapes, 0.86), view, (-90, 110), (-95, 95), 0.86)
    return shapes + up_down(420, lowered, 270)


# Push-ups half from the front


def push_up_in_space(
    view, chest, hands, aside=0, feet=14, things=(), poles=None, heading=0, base=(-250, 0)
):
    """The body is one line from the toes to the shoulders, `chest` high; `aside` is how
    far the shoulders have gone to one side."""
    length = 182.9 + TORSO
    rise = math.degrees(math.asin((chest - feet) / length))
    turn = heading + math.degrees(math.asin(aside / length))
    toes = (*base, feet)
    level = math.cos(math.radians(rise))
    ahead = (
        level * math.cos(math.radians(turn)),
        level * math.sin(math.radians(turn)),
        math.sin(math.radians(rise)),
    )
    hip = add(toes, times(ahead, 182.9))
    body = Trunk(hip, rise, heading=turn)
    left = body.low[2]
    return figure(
        view,
        body,
        hands,
        [add(toes, times(left, s * 16)) for s in (-1, 1)],
        poles or ((-0.5, -1, 0.3), (-0.5, 1, 0.3)),
        ((0, 0, -1), (0, 0, -1)),
        ((0.2, 0, -1), (0.2, 0, -1)),
        things=things,
    )


def bodyweight_flyes(lowered):
    """Each hand holds the middle of a bar that can roll: the bars roll apart and back
    together."""
    view = View(262, 296, 40, 38)
    apart = 112 if lowered else 34
    chest = 66 if lowered else 148
    things = []
    for s in (-1, 1):
        shapes = beams(view, [(-84, s * apart, 26), (138, s * apart, 26)], width=8)
        for ahead in (-62, 116):
            rim = plate_front(view, (ahead, s * apart, 26))
            shapes = [*rim, *shapes] if ahead < 0 else [*shapes, *rim]
        things.append(((20, s * apart, 0), shapes))
    hands = [(27, s * apart, 34) for s in (-1, 1)]
    shapes = push_up_in_space(view, chest, hands, things=things)
    x, y = 262, 116
    way = [shape for s in (-1, 1) for shape in moving([(x + s * 26, y), (x + s * 74, y)], lowered)]
    shapes = on_floor(smaller(shapes, 0.9), view, (-262, 150), (-126, 142), 0.9)
    return shapes + way


def plate_front(view, middle, radius=24):
    """A small plate that looks forward."""
    ahead, aside, up = middle
    rim = hull(
        [
            view((ahead, aside + radius * math.cos(turn), up + radius * math.sin(turn)))
            for turn in (math.tau * i / 14 for i in range(14))
        ]
    )
    return [
        line([*rim, rim[0]], 16, CARD),
        line([*rim, rim[0]], 8, WEIGHT),
        ("polygon", WEIGHT, rim, 0),
    ]


def isometric_wipers(lowered):
    """The hands stay wide apart: the body goes over to one bent arm, then up and over to
    the other one."""
    view = View(230, 350, 76, 24)
    side = -1 if lowered else 1
    hands = [(24, s * 96, 10) for s in (-1, 1)]
    shapes = push_up_in_space(view, 62, hands, side * 56, base=(-255, 0))
    way = moving([(180, 150), (280, 150)], not lowered)
    return on_floor(shapes, view, (-290, 70), (-150, 150)) + way


def standing_ball(view, place):
    """A kettlebell on the floor."""
    x, y = view(place)
    y -= 22
    handle = [(x - 12, y - 14), (x - 13, y - 36), (x + 13, y - 36), (x + 12, y - 14)]
    return [
        line(handle, 17, CARD),
        dot((x, y), 28, CARD),
        line(handle, 7, WEIGHT),
        dot((x, y), 23, WEIGHT),
    ]


def plyo_kettlebell_pushups(lowered):
    """One hand on the weight, the other on the floor: with a fast push over to its
    other side, where the hands have changed."""
    view = View(230, 350, 76, 24)
    side = -1 if lowered else 1
    free = (24, side * 118, 10)
    top = (24, side * 4, 58)
    hands = [free, top] if side < 0 else [top, free]
    things = [((40, 0, 20), standing_ball(view, (24, 0, 0)))]
    shapes = push_up_in_space(view, 128, hands, side * 60, base=(-250, 0), things=things)
    way = swing((230, 230), 130, 112, 68)
    return on_floor(shapes, view, (-290, 80), (-160, 160)) + moving(way, not lowered)


def clock_push_up(lowered):
    """From low on the floor a fast push; the hands land a little to one side. With each
    one the body turns on around the feet like the hand of a clock."""
    view = View(200, 340, 72, 26)
    if lowered:
        hands = [(24, s * 62, 10) for s in (-1, 1)]
        shapes = push_up_in_space(view, 58, hands)
    else:
        hands = [(-10 - s * 24, 122 + s * 56, 10) for s in (-1, 1)]
        shapes = push_up_in_space(view, 128, hands, heading=26)
    way = [(214, 392), (262, 390), (310, 380), (352, 362)]
    return on_floor(shapes, view, (-290, 90), (-108, 215)) + moving(way, True)


# A sloping bench and a bar in a corner


def decline_dumbbell_flyes(lowered):
    """On the sloping bench with the head low: the almost straight arms open to the
    sides and close again above the chest."""
    view = View(250, 334, -42, 26)
    slope = 200
    hip = (-10, 0, 132)
    body = Trunk(hip, slope)
    up = body.high[1]
    hands = []
    for s in (-1, 1):
        way = add(
            times(body.high[2], s * (1 if lowered else 0.12)), times(up, 0.12 if lowered else 1)
        )
        hands.append(add(body.shoulder(s), times(way, ARM * 0.94)))
    knees = [body(-90, s * 20, 6) for s in (-1, 1)]
    feet = [add(knee, (30, 0, -78)) for knee in knees]
    under = pad(view, body, 158, -88, 28, 26)
    things = [
        ((400, 0, -400), [post(view, body(130, 0, -30)), post(view, body(-60, 0, -30))]),
        ((390, 0, -390), under),
    ]
    shapes = figure(
        view,
        body,
        hands,
        feet,
        [up, up],
        ((0.4, -0.2, 1), (0.4, 0.2, 1)),
        held=lambda _, hand: disc_at(hand),
        things=things,
    )
    shapes = on_floor(shapes, view, (-210, 150), (-90, 90))
    return shapes + up_down(420, lowered, 130)


def single_arm_linear_jammer(lowered):
    """One end of the bar turns on the floor in front: one arm and the legs push the
    other end up until the arm is straight."""
    ground, long = (430, 390), 270
    if lowered:
        hip, lean, ankle = (128, 270), 72, (166, 386)
        shoulder = at(hip, lean, TORSO)
        hand = at(ground, 141, long)
    else:
        hip, lean, ankle = (150, 208), 66, (146, 386)
        shoulder = at(hip, lean, TORSO)
        turn = next(
            t / 20
            for t in range(1800, 3600)
            if math.dist(at(ground, t / 20, long), shoulder) <= ARM - 0.1
        )
        hand = at(ground, turn, long)
    turn = -math.degrees(math.atan2(hand[1] - ground[1], hand[0] - ground[0]))
    plate = at(ground, turn, long - 46)
    edge = [at(plate, turn + side, 32) for side in (90, 270)]
    elbow = at(shoulder, -118, UPPER_ARM)
    free = [line([shoulder, elbow, at(elbow, -60, FOREARM)], 20, FIGURE)]
    shapes = draw(
        pose(
            hip,
            lean,
            hand,
            leg(hip, (ankle[0] - 44, 380), -24),
            leg(hip, (ankle[0] + 30, 386)),
            elbow=-1,
        ),
        [
            *free,
            line([ground, at(hand, turn, 8)], 9, WEIGHT),
            line(edge, 24, CARD),
            line(edge, 15, WEIGHT),
            dot((ground[0], 392), 10, SUPPORT),
        ],
        front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    )
    return smaller(shapes, 0.9) + up_down(390, lowered, 110)


# The hand, larger


RING = (322, 190)


def with_ring(shapes, hand, inside):
    """The whole figure small on the left, and what its hand does large in a ring."""
    small = smaller(shapes, 0.72)
    small = [small[0]] + [
        (
            kind,
            ink,
            (place[0] - 112, *place[1:])
            if kind in ("dot", "bar")
            else [(x - 112, y) for x, y in place],
            size,
        )
        for kind, ink, place, size in small[1:]
    ]
    x, y = 230 + (hand[0] - 230) * 0.72 - 112, 404 + (hand[1] - 404) * 0.72
    edge = at(RING, 180, 118)
    return [
        *small,
        line([(x + 16, y), edge], 4, SUPPORT),
        dot(RING, 120, SUPPORT),
        dot(RING, 115, CARD),
        *inside,
    ]


def hanging_hand(closed):
    """Forearm, palm and fingers from the side of the thumb; the fingers are open or
    closed. Returns the shapes and the place in the bend of the fingers."""
    x, y = RING
    wrist = (x - 34, y - 34)
    knuckles = at(wrist, -84, 48)
    first, last = (-4, 96) if closed else (-52, -6)
    middle = at(knuckles, first, 34)
    tip = at(middle, last, 32)
    inside = at(knuckles, 44, 22) if closed else at(at(middle, last, 18), last + 90, 21)
    thumb_root = at(wrist, -60, 20)
    thumb = at(thumb_root, 6 if closed else -20, 40)
    return [
        line([at(wrist, 94, 70), wrist], 38, FIGURE),
        line([wrist, knuckles], 34, FIGURE),
        line([thumb_root, thumb], 13, FIGURE),
        line([knuckles, middle, tip], 18, FIGURE),
    ], inside


def finger_curls(lowered):
    """Only the fingers move: the bar rolls down to the last joint of the open fingers,
    then the hand closes again."""
    hand = hang(STANDING, 88, -84)
    shapes = draw(pose(STANDING, 88, hand, leg(STANDING, (200, 386)), elbow=-1), *barbell(hand))
    fingers, inside = hanging_hand(not lowered)
    held = [dot(inside, 15, CARD), dot(inside, 11, WEIGHT)]
    return with_ring(shapes, hand, [*held, *fingers, *held]) + up_down(408, lowered, 204)


def standing_olympic_plate_hand_squeeze(lowered):
    """A plate hangs by its rim from the fingers: they open almost, then the hand closes
    and pulls it up."""
    hand = hang(STANDING, 88, -78)
    plate = (hand[0] + 2, hand[1] + 50)
    shapes = draw(
        pose(STANDING, 88, hand, leg(STANDING, (200, 386)), elbow=-1),
        [dot(plate, 44, WEIGHT), dot(plate, 7, CARD)],
    )
    fingers, inside = hanging_hand(not lowered)
    x, y = inside
    rim = [
        line([(x, y), (x + 26, y)], 15, WEIGHT),
        line([(x + 28, y - 6), (x + 28, 262)], 17, WEIGHT),
    ]
    return with_ring(shapes, hand, [*rim, *fingers]) + up_down(408, lowered, 204)


def wrist_rotations_with_straight_bar(lowered):
    """As if one rolled up a newspaper: each hand in turn goes down and up in the wrist.
    The ring shows one of them."""
    hand = at(at(STANDING, 88, TORSO), -84, UPPER_ARM)
    hand = at(hand, 0, FOREARM)
    shapes = draw(pose(STANDING, 88, hand, leg(STANDING, (200, 386)), elbow=-1), *barbell(hand, 34))
    middle = (RING[0] + 34, RING[1])
    wrist = at(middle, 180 + (-44 if lowered else 44), 56)
    arm = [at(wrist, 180, 56), wrist, middle]
    arms = [line(arm, 38, FIGURE)]
    held = [
        dot(middle, 32, CARD),
        dot(middle, 27, FIGURE),
        dot(middle, 16, CARD),
        dot(middle, 12, WEIGHT),
    ]
    way = moving(swing(middle, 50, -50, 50), not lowered)
    return with_ring(shapes, hand, [*arms, *held]) + way


MOVEMENTS = drawn(
    iron_cross,
    bodyweight_flyes,
    isometric_wipers,
    plyo_kettlebell_pushups,
    clock_push_up,
    decline_dumbbell_flyes,
    single_arm_linear_jammer,
    finger_curls,
    standing_olympic_plate_hand_squeeze,
    wrist_rotations_with_straight_bar,
)
