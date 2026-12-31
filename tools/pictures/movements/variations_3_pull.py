# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Third round for back, biceps and forearms."""

import math

from ..extras import free_arm
from ..parts import (
    CARD,
    FIGURE,
    FOREARM,
    SHIN,
    SHOULDERS,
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
    dot,
    draw,
    drawn,
    dumbbell,
    front,
    front_arms,
    kettlebell,
    kneeling,
    leg,
    line,
    low_bar,
    low_tower,
    moving,
    pivot_of,
    plate_machine,
    pose,
    rope,
    seat,
    smaller,
    swing,
    two_towers,
    up_down,
)
from .batch_1 import row
from .batch_2 import pull_up
from .batch_3 import wrist_curl
from .variations_2_core import limb
from .variations_2_pull import ez_bar, on_slanted_bench, shoulders_up
from .variations_pull import preacher_curl, straight_arm_pulldown
from .variations_push import small_disc

ARM = UPPER_ARM + FOREARM - 0.1


# Rows and pulls


def two_arm_kettlebell_row(lowered):
    return row(lowered, kettlebell)


def one_arm_kettlebell_row(lowered):
    """The other hand lies on the thigh."""

    def load(hand):
        return kettlebell(hand)._replace(near=free_arm(at((146, 226), 32, TORSO), (208, 262), 1))

    return row(lowered, load)


def lying_t_bar_row(lowered):
    """The chest on a slanted pad; the bar turns near the floor behind the feet and
    carries the plates at its other end."""
    pivot = (112, 382)
    start = (260.5, 308.7)
    turn = -math.degrees(math.atan2(start[1] - pivot[1], start[0] - pivot[0]))
    close = at(pivot, turn + 14, math.dist(pivot, start))

    def load(hand):
        turned = turn if lowered else turn + 14
        held = plate_machine(pivot, hand, at(hand, turned, 50), (112, 398), pivot, radius=32)
        return held._replace(front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)])

    return on_slanted_bench(lowered, load, close) + up_down(420, lowered, 190)


def leverage_high_row(lowered):
    """The handles come from above to the upper belly; a pad holds the thighs."""
    hip, lean = (160, 292), 94
    shoulder = at(hip, lean, TORSO)
    far, close = at(shoulder, 44, ARM), (shoulder[0] + 44, shoulder[1] + 30)
    pivot = pivot_of(far, close, 130)
    ends = [
        -math.degrees(math.atan2(end[1] - pivot[1], end[0] - pivot[0])) for end in (far, close)
    ]
    plate = at(pivot, ends[0 if lowered else 1] + 180, 62)
    hand = far if lowered else close
    held = plate_machine(pivot, hand, plate, (pivot[0], 398), pivot, radius=28)
    return draw(
        pose(hip, lean, hand, leg(hip, (250, 386)), elbow=-1, neck=86),
        [
            *held.behind,
            *seat(hip),
            line([(296, 398), (296, 268), (242, 268)], 10, SUPPORT),
        ],
        front=[dot((236, 268), 13, SUPPORT), *held.front],
    ) + moving([(196, 60), (240, 30)][::-1], not lowered)


def low_pulley_row_to_neck(lowered):
    """Sitting upright, a rope comes to the neck; the elbows go high and out, so the
    upper arms look short."""
    hip, lean = (140, 312), 90
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -14, ARM) if lowered else (shoulder[0] + 56, shoulder[1] - 8)
    held = rope(
        low_tower(hand, 0 if lowered else 60, (352, 246), 412), hand, 160 if lowered else 150
    )
    body = pose(hip, lean, hand, leg(hip, (314, 332), 76), elbow=-1)
    if not lowered:
        body = body._replace(elbow=(shoulder[0] - 6, shoulder[1] - 10))
    sole = [(338, 290), (322, 366)]
    return draw(
        body,
        [
            *bench((104, 345), (252, 345), 124, 232),
            *held.behind,
            line(sole, 10, SUPPORT),
            line([sole[1], (sole[1][0], 398)], 10, SUPPORT),
        ],
        front=held.front,
    ) + moving([(236, 150), (298, 150)], lowered)


def inverted_row_with_straps(lowered):
    """As the inverted row, but the hands hold two hanging straps."""
    ankle, slope = (396, 380), 10.99 if lowered else 29.8
    knee = at(ankle, 180 - slope, SHIN)
    hip = at(knee, 180 - slope, THIGH)
    grip = at(ankle, 180 - 36, 240)
    x, y = grip
    handle = [(x - 17, y), (x + 17, y)]
    return draw(
        pose(hip, 180 - slope, grip, Leg(knee, ankle, at(ankle, 74, 30)), elbow=-1),
        [
            line([(330, 80), (330, 398)], 10, SUPPORT),
            line([(290, 399), (370, 399)], 10, SUPPORT),
            line([(x, 80), (330, 80)], 10, SUPPORT),
            line([(x, 80), handle[0]], 5, SUPPORT),
            line([(x, 80), handle[1]], 5, SUPPORT),
        ],
        front=[line(handle, 18, CARD), line(handle, 9, SUPPORT), dot(grip, 10, FIGURE)],
    ) + up_down(420, lowered, 200)


def weighted_pull_ups(lowered):
    """A plate hangs from a belt between the legs."""
    shapes = pull_up(lowered)
    # The hips as `pull_up` draws them.
    drop = math.sqrt(121.9**2 - (78 - SHOULDERS) ** 2) if lowered else 22
    x, y = 205, -36 + drop + TORSO
    plate = [
        line([(x - 30, y - 6), (x, y + 62), (x + 30, y - 6)], 12, CARD),
        line([(x - 30, y - 6), (x, y + 62), (x + 30, y - 6)], 5, WEIGHT),
        line([(x - 30, y - 6), (x + 30, y - 6)], 7, WEIGHT),
        dot((x, y + 76), 39, CARD),
        dot((x, y + 76), 34, WEIGHT),
        dot((x, y + 76), 7, CARD),
    ]
    head = next(i for i, shape in enumerate(shapes) if shape[0] == "dot")
    return [*shapes[:head], *smaller([shapes[0], *plate], 0.76)[1:], *shapes[head:]]


def wide_grip_pulldown_behind_the_neck(lowered):
    """Seen from behind: the bar comes down behind the head."""
    x, low, grip = 185, 281, 94
    top = low - TORSO
    reach = math.sqrt(121.9**2 - (grip - SHOULDERS) ** 2)
    drop = -reach if lowered else 0
    y = top + drop
    tower = cable_tower((x, y), 0 if lowered else reach, (x, 34))
    ends = (-grip - 14, 8), (-grip, 0), (grip, 0), (grip + 14, 8)
    handle = [(x + dx, y + dy) for dx, dy in ends]
    ways = [line(handle, 17, CARD), line(handle, 9, WEIGHT)]
    if not lowered:  # the cable also runs behind the head
        ways = [line([(x, y), (x, 46)], 13, CARD), line([(x, y), (x, 46)], 5, WEIGHT), *ways]
    return front(
        (x, low),
        front_arms(x, top, (grip, drop), -1),
        sitting=True,
        behind=[
            *tower.behind,
            line([(x, low + 26), (x, 398)], 10, SUPPORT),
            line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        ],
        near=[line([(x - 30, low + 26), (x + 30, low + 26)], 20, SUPPORT)],
        over=ways,
    ) + up_down(324, not lowered, 260)


def one_arm_lat_pulldown(lowered):
    """Seen from behind: one hand pulls the handle down beside the shoulder, the
    other one rests on the thigh."""
    x, low = 180, 281
    top = low - TORSO
    right = front_arms(x, top, (66, -118) if lowered else (72, 0), -1)[1]
    left = front_arms(x, top, (54, 92), 1)[0]
    hand = right[-1]
    held = cable_tower(hand, 0 if lowered else 118, (hand[0] if lowered else x + 66, 34), 392)
    return front(
        (x, low),
        [left, right],
        sitting=True,
        behind=[
            *held.behind,
            line([(x, low + 26), (x, 398)], 10, SUPPORT),
            line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        ],
        near=[line([(x - 30, low + 26), (x + 30, low + 26)], 20, SUPPORT)],
        over=held.front,
    ) + up_down(320, not lowered, 200)


def rope_straight_arm_pulldown(lowered):
    """As with the bar; the ends of the rope stick out of the fists."""
    shapes = straight_arm_pulldown(lowered)
    turn = 14 if lowered else -84
    hand = at(at((150, 208), 68, TORSO), turn, 120)
    end = rope(cable_tower(hand, 0), hand, turn - 60 if lowered else turn).front
    return [*shapes[:-4], *end, *shapes[-2:]]


def reverse_hyperextension(lowered):
    """Face down on a high pad, hands on the handles: the hanging legs swing up
    behind until the body is one line, and the plate with them."""
    hip = (212, 196)
    turn = -80 if lowered else -184
    pivot = (206, 244)
    grip = (322, 274)
    legs = limb(hip, turn, turn)
    swung = at(legs.ankle, turn + 90, 22)
    plate = at(pivot, -76 if lowered else -166, 78)
    return draw(
        pose(hip, 0, grip, legs, elbow=-1, neck=8),
        [
            line([(238, 228), (238, 398)], 10, SUPPORT),
            line([(322, 228), (322, 398)], 10, SUPPORT),
            line([(200, 399), (360, 399)], 10, SUPPORT),
            line([(238, 244), pivot], 10, SUPPORT),
            line([(218, 229), (336, 229)], 20, SUPPORT),
            line([pivot, plate, swung], 8, WEIGHT),
            dot(plate, 30, WEIGHT),
            dot(plate, 7, CARD),
            dot(pivot, 11, SUPPORT),
        ],
        front=[
            line([(322, 274), (342, 274)], 10, SUPPORT),
            dot(swung, 16, CARD),
            dot(swung, 12, WEIGHT),
        ],
    ) + moving([at(hip, a, 206) for a in (-112, -124, -136, -148)], not lowered)


# Shrugs


def barbell_shrug_behind_the_back(lowered):
    """The bar hangs behind the body."""

    def load(arms):
        return barbell_front(200, arms[0][-1][1]), [], []

    return shoulders_up(lowered, load) + up_down(400, lowered, 170)


def cable_shrugs(lowered):
    def load(arms):
        return low_bar(200, arms[0][-1][1], 0 if lowered else 40)

    return shoulders_up(lowered, load, hand=(38, 121.8), feet=34) + up_down(330, lowered, 170)


# Curls


def curl(lowered, out, load=barbell_front):
    """From the front; `out` is by how much the forearms point outwards."""
    x, low = 200, 200
    hand = at((45, 61.6), out - 90 if lowered else 88 - out, FOREARM)
    arms = front_arms(x, low - TORSO, hand, 1 if out < -10 else -1)
    return front((x, low), arms, near=load(x, arms[0][-1][1], plate=26)) + up_down(
        400, lowered, 170
    )


def close_grip_ez_bar_curl(lowered):
    return curl(lowered, -24, ez_bar)


def close_grip_standing_barbell_curl(lowered):
    return curl(lowered, -24)


def wide_grip_standing_barbell_curl(lowered):
    return curl(lowered, 28)


def drag_curl(lowered):
    """The bar stays close to the body, so the elbows go back."""
    hip = (190, 203.05)
    shoulder = at(hip, 88, TORSO)
    hand = at(shoulder, -76, ARM) if lowered else (shoulder[0] + 34, shoulder[1] + 46)
    held = barbell(hand, 34)
    return draw(pose(hip, 88, hand, leg(hip, (188, 386)), elbow=-1), *held) + up_down(
        330, lowered, 180
    )


def spider_curl(lowered):
    """The chest on a slanted pad, the upper arms hang straight down."""
    hip, lean = (188, 252), 42
    elbow = at(at(hip, lean, TORSO), -90, UPPER_ARM)
    hand = at(elbow, -86 if lowered else 36, FOREARM)
    shapes = on_slanted_bench(False, lambda at: barbell(at, 30), hand)
    return shapes + moving(swing(elbow, 112, -48, 8), not lowered)


def preacher_hammer_dumbbell_curl(lowered):
    """Thumbs up on the slanted pad."""

    def load(hand, elbow):
        turn = math.degrees(math.atan2(elbow[1] - hand[1], hand[0] - elbow[0]))
        held = dumbbell(hand, turn + 90)
        return held._replace(near=[], front=held.near)

    return preacher_curl(lowered, load)


def reverse_barbell_preacher_curls(lowered):
    return preacher_curl(lowered)


def cross_body_hammer_curl(lowered):
    """One dumbbell goes across the chest to the other shoulder, one waits."""
    x, low = 200, 200
    down, up = at((45, 61.6), -88, FOREARM), at((45, 61.6), 136, FOREARM)
    left = front_arms(x, low - TORSO, down, -1)[0]
    right = front_arms(x, low - TORSO, down if lowered else up, -1 if lowered else 1)[1]
    over = [
        *small_disc(left[-1]).front,
        *(small_disc(right[-1]).front if lowered else dumbbell(right[-1], 46, 0.9).near),
    ]
    return front((x, low), [left, right], over=over) + up_down(400, lowered, 170)


def high_cable_curls(lowered):
    """Between two high pulleys: the upper arms stay level, the hands come beside
    the head."""
    x, low = 230, 200
    y = low - TORSO
    elbow = (61.8, 4)
    hand = (elbow[0] + 59.699, -2) if lowered else at(elbow, 100, FOREARM)
    arms = [
        [(x + side * (SHOULDERS + dx), y + dy) for dx, dy in ((0, 0), elbow, hand)]
        for side in (-1, 1)
    ]
    held = two_towers([end for *_, end in arms], 0 if lowered else 50, apart=188)
    ways = [moving([(x + side * 142, 168), (x + side * 84, 168)], not lowered) for side in (-1, 1)]
    shapes = front((x, low), arms, behind=held.behind, over=held.front)
    return smaller([*shapes, *(shape for way in ways for shape in way)], 0.86)


# Forearms


def over_a_bench(lowered, load):
    """Kneeling at the side of a bench: the forearms lie on it, only the hands
    move."""
    hip = (106, 302)
    shoulder = at(hip, 28, TORSO)
    elbow = (shoulder[0] + 46.6, shoulder[1] + 40.9)
    wrist = (elbow[0] + 60, elbow[1])
    turn = -62 if lowered else 46
    held = at(wrist, turn, 30)
    plate = load(held)
    y = elbow[1] + 21
    body = pose(hip, 28, wrist, kneeling(hip), elbow=1, neck=40)._replace(elbow=elbow)
    return draw(
        body,
        [
            line([(262, y), (262, 398)], 10, SUPPORT),
            line([(236, 399), (288, 399)], 10, SUPPORT),
            *plate.behind,
            line([(224, y), (296, y)], 20, SUPPORT),
        ],
        front=[line([wrist, held], 27, CARD), line([wrist, held], 17, FIGURE), *plate.front],
    ) + moving(swing(wrist, 96, -34, 26), not lowered)


def palms_up_barbell_wrist_curl_over_a_bench(lowered):
    return over_a_bench(lowered, lambda at: barbell(at, 34))


def palms_up_dumbbell_wrist_curl_over_a_bench(lowered):
    return over_a_bench(lowered, small_disc)


def cable_wrist_curl(lowered):
    """Sitting in front of a low pulley."""
    return wrist_curl(lowered, lambda hand: low_tower(hand, 0 if lowered else 30, (360, 380), 408))


MOVEMENTS = drawn(
    two_arm_kettlebell_row,
    one_arm_kettlebell_row,
    lying_t_bar_row,
    leverage_high_row,
    low_pulley_row_to_neck,
    inverted_row_with_straps,
    weighted_pull_ups,
    wide_grip_pulldown_behind_the_neck,
    one_arm_lat_pulldown,
    rope_straight_arm_pulldown,
    reverse_hyperextension,
    barbell_shrug_behind_the_back,
    cable_shrugs,
    close_grip_ez_bar_curl,
    close_grip_standing_barbell_curl,
    wide_grip_standing_barbell_curl,
    drag_curl,
    spider_curl,
    preacher_hammer_dumbbell_curl,
    reverse_barbell_preacher_curls,
    cross_body_hammer_curl,
    high_cable_curls,
    palms_up_barbell_wrist_curl_over_a_bench,
    palms_up_dumbbell_wrist_curl_over_a_bench,
    cable_wrist_curl,
)
