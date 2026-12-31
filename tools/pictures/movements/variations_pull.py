# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Variations of row, lat pulldown, pull-up and curl."""

import math

from ..extras import free_arm
from ..parts import (
    CARD,
    FIGURE,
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
    barbell_front,
    bench,
    cable_tower,
    disc,
    dot,
    draw,
    drawn,
    dumbbell,
    fold,
    front,
    front_arms,
    hang,
    leg,
    line,
    low_tower,
    moving,
    pose,
    rope,
    seat,
    smaller,
    smith,
    swing,
    up_down,
)
from .batch_1 import row


def bent_over_two_dumbbell_row_with_palms_in(lowered):
    return row(lowered, dumbbell)


def smith_machine_bent_over_row(lowered):
    """As the row, but the bar can't leave its rail."""
    return row(lowered, smith, straight=True)


def one_arm_dumbbell_row(lowered):
    """Knee and hand of the other side on the bench, the back level and held."""
    hip, lean = (140, 222), 8
    shoulder = at(hip, lean, TORSO)
    prop = (shoulder[0] + 24, 326)
    kneeling = leg(hip, (54, 318), 200, side=1)
    hand = hang(hip, lean, -90) if lowered else (178, 246)
    held = dumbbell(hand)
    other = [shoulder, fold(shoulder, prop, -1), prop]
    return draw(
        pose(hip, lean, hand, kneeling, leg(hip, (150, 386)), elbow=-1, neck=14, hollow=True),
        [
            *bench((72, 341), (300, 341), 92, 280),
            line(other, 20, FIGURE),
        ],
        held.near,
    ) + up_down(370, lowered, 260)


def seated_cable_rows(lowered, one=False):
    """The trunk stays upright, the handle comes to the belly. With `one` arm the other
    hand is at the waist."""
    hip = (140, 312)
    hand = hang(hip, 88, -10) if lowered else (196, 262)
    held = low_tower(hand, 0 if lowered else 60, (352, 246), 412)
    sole = [(338, 290), (322, 366)]
    return draw(
        pose(hip, 88, hand, leg(hip, (314, 332), 76), elbow=-1, hollow=True),
        [*bench((104, 345), (252, 345), 124, 232), *held.behind, line(sole, 10, SUPPORT),
         line([sole[1], (sole[1][0], 398)], 10, SUPPORT)],
        free_arm(at(hip, 88, TORSO), (162, 292), 1) if one else (),
        held.front,
    ) + moving([(230, 180), (292, 180)], lowered)


def seated_one_arm_cable_pulley_rows(lowered):
    return seated_cable_rows(lowered, one=True)


def t_bar_row_with_handle(lowered, one=False, beside=False):
    """One end of the bar stays on the floor behind the feet. With `one` arm the other
    hand lies on the knee; `beside` the bar, the bar passes in front of the legs."""
    hip, lean = (146, 226), 32
    hand = hang(hip, lean, -90) if lowered else (216, 252)
    ground = (54, 392)
    turn = -57.2958 * math.atan2(hand[1] - ground[1], hand[0] - ground[0])
    plate = at(hand, turn, 56)
    discs = [
        line([at(at(hand, turn, along), turn + side, 34) for side in (90, 270)], 14, WEIGHT)
        for along in (56, 74)
    ]
    end = at(plate, turn, 34)
    far = [] if beside else [line([ground, end], 9, WEIGHT)]
    other = free_arm(at(hip, lean, TORSO), (212, 270), 1) if one else []
    rod = [line([ground, end], 19, CARD), line([ground, end], 9, WEIGHT)] if beside else []
    return draw(
        pose(hip, lean, hand, leg(hip, (196, 386)), elbow=-1, hollow=True),
        [*far, *discs],
        [*other, *rod],
    ) + up_down(400, lowered)


def bent_over_one_arm_long_bar_row(lowered):
    return t_bar_row_with_handle(lowered, one=True)


def one_arm_long_bar_row(lowered):
    return t_bar_row_with_handle(lowered, one=True, beside=True)


def close_grip_front_lat_pulldown(lowered):
    """From the side, because close hands hide the arms from behind: leaning back
    a little, to the upper chest, the elbows go down beside the body."""
    hip, lean = (150, 292), 100
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, 62, 121.9) if lowered else (shoulder[0] + 36, shoulder[1] + 8)
    held = cable_tower(hand, 0 if lowered else 80, (206, 48), 372)
    return draw(
        pose(hip, lean, hand, leg(hip, (240, 386)), elbow=-1, neck=88),
        [
            *held.behind,
            *seat(hip),
            line([(286, 398), (286, 268), (232, 268)], 10, SUPPORT),
            line([(286, 398), (372, 398)], 10, SUPPORT),
        ],
        front=[dot((226, 268), 13, SUPPORT), *held.front],
    ) + up_down(320, not lowered, 180)


def chin_up(lowered, v_bar=False):
    """From the side, for the same reason: until the chin is over the bar. The `v_bar`
    hangs over the bar: its two handles are close together and point forward."""
    grip = (232, 6)
    shoulder = (218, 127) if lowered else (204, 28)
    lean = 86
    if v_bar:
        shoulder = (206, 124) if lowered else (186, 30)
        lean = 98
    hip = at(shoulder, lean + 180, TORSO)
    knee = at(hip, 272, THIGH)
    ankle = at(knee, 205, SHIN)
    post = 312
    top = (grip[0], grip[1] - 44) if v_bar else grip
    around = [dot(top, 14, CARD), dot(top, 10, SUPPORT)]
    if v_bar:
        handle = [(grip[0] - 24, grip[1]), (grip[0] + 24, grip[1])]
        stem = [handle[0], top, handle[1], handle[0]]
        around = [
            line(stem, 16, CARD),
            line(stem, 7, WEIGHT),
            *around,
            dot((grip[0] - 9, grip[1]), 11, FIGURE),
            dot((grip[0] + 9, grip[1]), 11, FIGURE),
        ]
    return smaller(
        draw(
            pose(hip, lean, grip, Leg(knee, ankle, at(ankle, 235, FOOT)), elbow=-1, neck=lean - 6),
            [line([(post, top[1]), (post, 398)], 10, SUPPORT), line([top, (post, top[1])], 10, SUPPORT)],
            front=around,
        ),
        0.8 if v_bar else 0.88,
    ) + up_down(390, lowered, 200)


def v_bar_pullup(lowered):
    return chin_up(lowered, v_bar=True)


def straight_arm_pulldown(lowered):
    """The arms stay almost straight: only the shoulders turn."""
    hip, lean = (150, 208), 68
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, 14 if lowered else -84, 120)
    held = cable_tower(hand, 0 if lowered else 60, (352, 48), 414)
    return draw(
        pose(hip, lean, hand, leg(hip, (170, 386)), elbow=-1, hollow=True), *held
    ) + moving(swing(shoulder, 146, -8, -52), lowered is False)


def barbell_curl(lowered):
    hip = (200, 200)
    arms = front_arms(200, 98, at((45, 61.6), -90 if lowered else 88, FOREARM), -1)
    return front(hip, arms, near=barbell_front(200, arms[0][-1][1], plate=26)) + up_down(
        400, lowered, 170
    )


def seated_dumbbell_curl(lowered):
    x, low = hip = (200, 281)
    arms = front_arms(x, low - TORSO, at((52, 60.3), -68 if lowered else 66, FOREARM), -1)
    held = [shape for *_, end in arms for shape in dumbbell(end, size=0.9).near]
    stool = [
        line([(x, low + 26), (x, 398)], 10, SUPPORT),
        line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        line([(x - 30, low + 26), (x + 30, low + 26)], 20, SUPPORT),
    ]
    return front(hip, arms, sitting=True, behind=stool, over=held) + up_down(390, lowered, 200)


def incline_dumbbell_curl(lowered, load=disc):
    """Leaning back, the upper arms hang straight down and stay there."""
    hip, lean = (206, 306), 128
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -90, UPPER_ARM)
    turn = -84 if lowered else 52
    hand = at(elbow, turn, FOREARM)
    held = load(hand) if load is disc else load(hand, turn + 90)
    low = at(hip, lean + 90, 33)
    return draw(
        pose(hip, lean, hand, leg(hip, (306, 386)), elbow=-1),
        [
            *bench(at(low, lean, -4), at(low, lean, 158), 120),
            *bench((186, 338), (236, 338), 214),
        ],
        front=[*held.near, *held.front],
    ) + moving(swing(elbow, 116, 16, 60), not lowered)


def incline_hammer_curls(lowered):
    """As the incline curl, but with the palms facing each other."""
    return incline_dumbbell_curl(lowered, dumbbell)


def preacher_curl(lowered, load=lambda hand, elbow: barbell(hand, 30)):
    """The whole upper arm lies on the slanted pad; the forearm stops before it is
    upright, so the bar stays clear of the face."""
    hip, lean, slope = (128, 292), 74, -48
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, slope, UPPER_ARM)
    hand = at(elbow, slope + 6 if lowered else 66, FOREARM)
    held = load(hand, elbow)
    pad = [at(at(shoulder, slope, along), slope - 90, 24) for along in (22, 104)]
    return draw(
        pose(hip, lean, hand, leg(hip, (172, 386)), elbow=-1),
        [
            *bench((98, 323), (166, 323), 112, 152),
            line([pad[1], (262, 398)], 10, SUPPORT),
            line([(226, 399), (298, 399)], 10, SUPPORT),
            *held.behind,
        ],
        [line(pad, 28, CARD), line(pad, 18, SUPPORT), *held.near],
        held.front,
    ) + moving(swing(elbow, 118, -22, 40), not lowered)


def standing_biceps_cable_curl(lowered, roped=False):
    hip = (150, 203.05)
    elbow = at(at(hip, 88, TORSO), -92, UPPER_ARM)
    turn = -70 if lowered else 50
    hand = at(elbow, turn, FOREARM)
    held = low_tower(hand, 0 if lowered else 60)
    if roped:
        held = rope(held, hand, turn + 90)
    return draw(pose(hip, 88, hand, leg(hip, (148, 386)), elbow=-1), *held) + moving(
        swing(elbow, 118, -20, 30), not lowered
    )


def cable_hammer_curls_rope_attachment(lowered):
    return standing_biceps_cable_curl(lowered, roped=True)


MOVEMENTS = drawn(
    bent_over_two_dumbbell_row_with_palms_in,
    smith_machine_bent_over_row,
    one_arm_dumbbell_row,
    seated_cable_rows,
    seated_one_arm_cable_pulley_rows,
    t_bar_row_with_handle,
    bent_over_one_arm_long_bar_row,
    one_arm_long_bar_row,
    close_grip_front_lat_pulldown,
    chin_up,
    v_bar_pullup,
    straight_arm_pulldown,
    barbell_curl,
    seated_dumbbell_curl,
    incline_dumbbell_curl,
    incline_hammer_curls,
    preacher_curl,
    standing_biceps_cable_curl,
    cable_hammer_curls_rope_attachment,
)
