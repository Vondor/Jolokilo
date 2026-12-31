# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Lat pulldown, shoulders, the last arm movements and belly."""

import math

from ..parts import (
    CARD,
    FIGURE,
    FOOT,
    FOREARM,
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
    bar,
    barbell,
    barbell_front,
    bench,
    cable_tower,
    clock,
    disc,
    dot,
    draw,
    drawn,
    fold,
    front,
    front_arms,
    leg,
    line,
    moving,
    pose,
    rope,
    smaller,
    swing,
    up_down,
)


def lat_pulldown(lowered):
    """Seen from behind: the bar comes down in front of the body to the chest.

    Step 1 is the weight down, so the arms are up.
    """
    x, low, grip = 180, 281, 92
    top = low - TORSO
    reach = math.sqrt(121.9**2 - (grip - SHOULDERS) ** 2)
    drop = -reach if lowered else 22
    bar_y = top + drop
    handle = (-grip - 14, 8), (-grip, 0), (grip, 0), (grip + 14, 8)
    tower = cable_tower((x, bar_y), 0 if lowered else 22 + reach, (x, 48))
    return front(
        (x, low),
        front_arms(x, top, (grip, drop), -1),
        sitting=True,
        behind=[
            *tower.behind,
            line([(x + dx, bar_y + dy) for dx, dy in handle], 9, WEIGHT),
            line([(x, low + 26), (x, 398)], 10, SUPPORT),
            line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        ],
        near=[line([(x - 30, low + 26), (x + 30, low + 26)], 20, SUPPORT)],
    ) + up_down(310, not lowered, 230)


def sideways(x, y, lowered, start=-68, end=-28):
    """The way of both hands from below out to the sides."""
    right = swing((x + SHOULDERS, y), 122, start, end)
    left = [(2 * x - px, py) for px, py in right]
    return [shape for way in (left, right) for shape in moving(way, not lowered)]


def side_raise(lowered):
    """The arms, slightly bent, rise to the height of the shoulders."""
    hip = (230, 200)
    top = hip[1] - TORSO
    arms = front_arms(hip[0], top, (50, 120) if lowered else (158, 6), -1)
    held = [shape for *_, hand in arms for shape in disc(hand, 20).front]
    return front(hip, arms, over=held) + sideways(hip[0], top, lowered)


def reverse_fly(lowered):
    """The chest on a slanted bench: the arms, slightly bent, open to the sides; the
    palms face each other below."""
    return on_the_chest(lowered, lambda hand: disc(hand, 20).front)


def on_the_chest(lowered, load):
    """From the front, face down on a slanted bench, which hides the trunk."""
    x, low = 230, 202
    y = low - 92
    arms = front_arms(x, y, (44, 121) if lowered else (156, 14), -1)
    held = [shape for *_, hand in arms for shape in load(hand)]
    body = front((x, low), arms, feet=40, over=held)
    pad = [(x - 12, y + 24), (x + 12, y + 24), (x + 12, 322), (x - 12, 322), (x - 12, y + 24)]
    bench_ = [
        line([(x, 330), (x, 398)], 10, SUPPORT),
        line([(x - 34, 399), (x + 34, 399)], 10, SUPPORT),
        line(pad, 38, CARD),
        line(pad, 28, SUPPORT),
    ]
    trunk = next(i for i, shape in enumerate(body) if shape[0] == "curve")
    return [*body[: trunk + 1], *bench_, *body[trunk + 1 :]] + sideways(x, y, lowered)


def upright_row(lowered):
    """The bar rises close to the body to the chest, the elbows lead."""
    hip = (200, 200)
    top = hip[1] - TORSO
    hand = (38, 121.8) if lowered else (34, 40)
    arms = front_arms(hip[0], top, hand, -1 if lowered else 1)
    return front(hip, arms, near=barbell_front(hip[0], top + hand[1])) + up_down(400, lowered, 170)


def overhead_triceps_extension(lowered, roped=False, one=False):
    """With the back to a low pulley: the elbows stay up beside the head. With `one` arm
    the other hand holds the elbow of the working arm."""
    hip = (202, 203.05)
    lean = 86
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, 96, UPPER_ARM)
    hand = at(elbow, 215 if lowered else 92, FOREARM)
    post, pulley = 74, (112, 380)
    lifted = 0 if lowered else 70
    held = Load(
        [
            line([(post, 90), (post, 400)], 10, SUPPORT),
            line([(post, 380), pulley], 10, SUPPORT),
            line([hand, pulley], 5, WEIGHT),
            dot(pulley, 12, SUPPORT),
            dot(pulley, 5, CARD),
            *(bar(post - 26, 330 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
        ],
        [],
        [dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    )
    if roped:
        held = rope(held, hand, 215 if lowered else 92)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, neck=66)
    if one:
        other = [shoulder, fold(shoulder, elbow, -1), elbow]
        shapes = draw(
            body,
            [*held.behind, line(other, 20, FIGURE)],
            front=held.front,
        )
        return smaller(shapes, 0.8) + up_down(350, lowered, 160)
    return smaller(draw(body, *held), 0.8) + up_down(350, lowered, 160)


def standing_low_pulley_one_arm_triceps_extension(lowered):
    return overhead_triceps_extension(lowered, one=True)


def wrist_curl(lowered, load=lambda at: barbell(at, 36)):
    """The forearms lie on the thighs, only the hands move."""
    hip = (140, 296)
    wrist = (255, 272)
    turn = -72 if lowered else 48
    held = at(wrist, turn, 30)
    plate = load(held)
    return draw(
        pose(hip, 56, wrist, leg(hip, (235, 386)), elbow=-1),
        [*bench((104, 327), (184, 327), 124, 164), *plate.behind],
        front=[line([wrist, held], 27, CARD), line([wrist, held], 17, FIGURE), *plate.front],
    ) + moving(swing(wrist, 96, -38, 26), not lowered)


def crunch(lowered):
    """Only the shoulder blades leave the floor, the lower back stays down."""
    hip, lean = (232, 379), 180 if lowered else 146
    waist = at(hip, 180, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    neck = 176 if lowered else 138
    hand = at(at(shoulder, neck, 42), neck - 90, 8)
    return draw(
        pose(hip, lean, hand, leg(hip, (344, 386)), elbow=-1, neck=neck, low=180)
    ) + moving(swing(waist, 150, 164, 132), not lowered)


def leg_raise(lowered):
    """Holding on to a bench: the straight legs rise from level to upright."""
    hip, turn = (206, 286), 0 if lowered else 88
    knee = at(hip, turn, THIGH)
    ankle = at(knee, turn, SHIN)
    return draw(
        pose(hip, 180, (212, 319), Leg(knee, ankle, at(ankle, turn + 75, FOOT)), elbow=-1),
        bench((40, 318), (216, 318), 70, 190),
    ) + moving(swing(hip, 150, 22, 68), not lowered)


def plank(_):
    """Held, not moved: the clock says so, and there is only one step."""
    shoulder = (322, 328)
    slope = 6.5
    hip = at(shoulder, slope + 180, TORSO)
    knee = at(hip, slope + 180, THIGH)
    ankle = at(knee, slope + 180, SHIN)
    hand = (shoulder[0] + FOREARM, shoulder[1] + UPPER_ARM)
    return draw(
        pose(hip, slope, hand, Leg(knee, ankle, at(ankle, -82, FOOT)), elbow=-1)
    ) + clock((230, 190))


MOVEMENTS = drawn(
    lat_pulldown,
    side_raise,
    reverse_fly,
    upright_row,
    overhead_triceps_extension,
    standing_low_pulley_one_arm_triceps_extension,
    wrist_curl,
    crunch,
    leg_raise,
    plank,
)
