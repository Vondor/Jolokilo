# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fourth round for back, neck, biceps and forearms."""

import math

from ..extras import ARM, STANDING, behind_all, cord, limb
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
    between,
    cable_tower,
    clock,
    dot,
    draw,
    drawn,
    fold,
    front,
    front_arms,
    front_bent,
    hang,
    kettlebell,
    kneeling,
    leg,
    line,
    low_tower,
    moving,
    pose,
    rope,
    smaller,
    swing,
    two_towers,
    up_down,
)
from .variations_2_pull import ez_bar, on_slanted_bench, shoulders_up
from .variations_3_pull import curl
from .variations_pull import chin_up
from .variations_push import small_disc

# Pull-ups


def hanging(drop, grip, x=205, lean=0, lift=0, post=136, bar_y=-36, bar_behind=False):
    """Under a wide bar, seen from the front; `lean` moves the body to one hand. The bar
    is in front of the body or `bar_behind` the neck."""
    arms = []
    for side in (-1, 1):
        shoulder = (x + lean + side * SHOULDERS, bar_y + drop)
        hand = (x + side * grip, bar_y)
        arms.append([shoulder, fold(shoulder, hand, -side), hand])
    frame = [(x - post, 392), (x - post, bar_y), (x + post, bar_y), (x + post, 392)]
    shapes = front(
        (x + lean, bar_y + drop + TORSO + lift),
        arms,
        lift=lift,
        feet=14,
        behind=[line(frame, 10, SUPPORT)] if bar_behind else [],
        near=[] if bar_behind else [line(frame, 20, CARD), line(frame, 10, SUPPORT)],
    )
    return smaller(shapes, 0.76)


def reach_down(grip):
    return math.sqrt(ARM**2 - (grip - SHOULDERS) ** 2)


def wide_grip_rear_pull_up(lowered):
    """Seen from behind: the hands far apart, up until the bar is at the neck."""
    drop = reach_down(104) if lowered else 14
    return hanging(drop, 104) + up_down(400, lowered, 200)


def scapular_pull_up(lowered):
    """The arms stay straight: only the shoulders go down, away from the ears, and
    lift the body a little."""
    return hanging(reach_down(90), 90, lift=24 if lowered else 0) + up_down(400, lowered, 200)


def side_to_side_chins(lowered):
    """Up to one hand, down and then up to the other one."""
    if lowered:
        shapes = hanging(reach_down(100), 100, post=168)
    else:
        shapes = hanging(30, 100, lean=-36, post=168)
    return shapes + moving([(420, 250), (374, 190)], not lowered)


def band_assisted_pull_up(lowered):
    """A band from the bar holds one bent knee and helps on the way up."""
    shapes = chin_up(lowered)
    legs = [points for kind, ink, points, size in shapes if kind == "line" and ink == FIGURE]
    knee = legs[0][1]
    top = next(place for kind, ink, place, _ in shapes if kind == "dot" and ink == SUPPORT)
    x, y = knee
    band = cord([(top[0] - 6, top[1]), (x - 13, y + 13), (x + 14, y + 8), (top[0] + 6, top[1])], 6)
    first = next(i for i, shape in enumerate(shapes) if shape[1] == "arrow")
    return [*shapes[: first - 4], *band, *shapes[first - 4 :]]


def gironda_sternum_chins(lowered):
    """Leaning far back all the way, until the bar touches the lower chest."""
    grip, post = (232, 6), 348
    lean = 114 if lowered else 140
    shoulder = at(grip, 258, ARM) if lowered else (186, 6)
    hip = at(shoulder, lean + 180, TORSO)
    legs = limb(hip, lean + 170, lean + 104)
    return smaller(
        draw(
            pose(hip, lean, grip, legs, elbow=-1, neck=lean + (4 if lowered else 22)),
            [line([(post, 6), (post, 398)], 10, SUPPORT), line([grip, (post, 6)], 10, SUPPORT)],
            front=[dot(grip, 14, CARD), dot(grip, 10, SUPPORT)],
        ),
        0.86,
    ) + up_down(400, lowered, 200)


def muscle_up(lowered, kip=False):
    """From hanging on the rings until straight arms carry the body above them. With a
    `kip`, the legs swing forward and up first."""
    ring, hook = (226, 27), -166
    shoulder = at(ring, 262, ARM) if lowered else at(ring, 92, ARM)
    hip, lean, legs = at(shoulder, 270, TORSO), 90, limb(at(shoulder, 270, TORSO), 308, 182, 24)
    if kip:
        legs = limb(hip, 270, 264, 40)
    if kip and lowered:
        shoulder, lean = at(ring, 240, ARM), 128
        hip = at(shoulder, lean + 180, TORSO)
        legs = limb(hip, 8, 4, 60)
    x, y = ring
    straps = [
        line([(x, hook), (x, y - 14)], 6, SUPPORT),
        line([(x - 40, hook), (x + 40, hook)], 10, SUPPORT),
    ]
    around = [
        dot(ring, 21, CARD),
        dot(ring, 17, SUPPORT),
        dot(ring, 9, CARD),
        dot(ring, 10, FIGURE),
    ]
    return smaller(
        draw(pose(hip, lean, ring, legs, elbow=-1, neck=lean - 6), straps, front=around), 0.69
    ) + (moving(swing((214, 142), 204, -58, -10), True) if kip and lowered else up_down(390, lowered, 200))


def kipping_muscle_up(lowered):
    """The swing of the straight body helps on the way up."""
    return muscle_up(lowered, kip=True)


# With a cable


def pull_kneeling(lowered, handle):
    hip = (150, 302)
    lean = 84 if lowered else 90
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, 30, ARM) if lowered else (shoulder[0] + 40, shoulder[1] + 8)
    held = cable_tower(hand, 0 if lowered else 70, (344, 60), 404)
    if handle is rope:
        held = rope(held, hand, 210 if lowered else 190)
    return draw(pose(hip, lean, hand, kneeling(hip), elbow=-1, neck=lean - 4), *held) + moving(
        [(240, 128), (292, 98)], lowered
    )


def kneeling_high_pulley_row(lowered):
    """On the knees, the rope comes from above to the upper chest."""
    return pull_kneeling(lowered, rope)


def kneeling_single_arm_high_pulley_row(lowered):
    return pull_kneeling(lowered, None)


def elevated_cable_rows(lowered):
    """Sitting higher than the feet on a box, so that the back can lean further
    forward before each pull."""
    hip, lean = (140, 276), 56 if lowered else 92
    hand = hang(hip, lean, -30) if lowered else (194, 226)
    held = low_tower(hand, 0 if lowered else 70, (358, 270), 412)
    sole = [(330, 306), (314, 382)]
    return draw(
        pose(hip, lean, hand, leg(hip, (306, 348), 76), elbow=-1, hollow=True),
        [
            bar(104, 299, 88, 30, 4, SUPPORT),
            *bench((92, 345), (252, 345), 116, 232),
            *held.behind,
            line(sole, 10, SUPPORT),
        ],
        front=held.front,
    ) + moving([(270, 110), (332, 110)], lowered)


def full_range_of_motion_lat_pulldown(lowered):
    """Between two high pulleys each hand holds the cable of the other side: from
    crossed arms above the head in a wide arc down beside the shoulders."""
    x, low = 230, 281
    top = low - TORSO
    arms = []
    for side in (-1, 1):
        shoulder = (x + side * SHOULDERS, top)
        hand = (x - side * 20, top - 105) if lowered else (x + side * 74, top - 14)
        arms.append([shoulder, fold(shoulder, hand, -side), hand])
    hands = [end for *_, end in arms]
    held = two_towers(hands[::-1], 0 if lowered else 60, apart=158)
    stool = [
        line([(x, low + 26), (x, 398)], 10, SUPPORT),
        line([(x - 30, low + 26), (x + 30, low + 26)], 20, SUPPORT),
    ]
    ways = [moving([(x + side * 116, 116), (x + side * 122, 178)], not lowered) for side in (-1, 1)]
    shapes = front((x, low), arms, sitting=True, behind=[*held.behind, *stool], over=held.front)
    return [*shapes, *(shape for way in ways for shape in way)]


def cable_incline_pushdown(lowered):
    """On a slanted bench with the back to a high pulley: straight arms bring the
    bar from above the head down to the thighs."""
    hip, lean = (236, 300), 142
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, 96 if lowered else 0, ARM)
    post, pulley = 76, (112, 74)
    tower = [
        line([(post, 74), (post, 400)], 10, SUPPORT),
        line([(post, 74), pulley], 10, SUPPORT),
        *(
            bar(post - 26, 380 - 17 * i - (0 if lowered else 60), 52, 14, 3, WEIGHT)
            for i in range(4)
        ),
        line([hand, pulley], 5, WEIGHT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
    ]
    low = at(hip, lean + 90, 33)
    return draw(
        pose(hip, lean, hand, leg(hip, (336, 386)), elbow=-1),
        [
            *tower,
            *bench(at(low, lean, -4), at(low, lean, 150), 150),
            *bench((214, 333), (270, 333), 244),
        ],
        front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    ) + moving(swing(shoulder, 150, 24, 62), lowered)


def shotgun_row(lowered):
    """A wide step, one hand pulls a low cable to the hip; the other hand is on the
    front thigh."""
    hip, lean = (136, 238), 62
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -26, ARM) if lowered else (150, 226)
    held = low_tower(hand, 0 if lowered else 70, (352, 300), 408)
    front_leg = leg(hip, (226, 386))
    rest = at(front_leg.knee, 128, 40)
    other = [shoulder, fold(shoulder, rest, -1), rest]
    return draw(
        pose(hip, lean, hand, leg(hip, (62, 372), -42), front_leg, elbow=-1, hollow=True),
        [*held.behind, line(other, 20, FIGURE)],
        front=held.front,
    ) + moving([(264, 140), (322, 140)], lowered)


# Rows


def incline_bench_pull(lowered):
    """The chest stays on the slanted bench, the bar comes up to it."""
    return on_slanted_bench(lowered, lambda at: barbell(at, 38), (236, 270)) + up_down(
        390, lowered, 230
    )


def face_down_flat(hand, held, neck=6, elbow=-1):
    """Face down on a high flat bench whose end is below the chest."""
    hip = (226, 236)
    return draw(
        pose(hip, 0, hand, limb(hip, 180, 180, 90), elbow=elbow, neck=neck),
        [*held.behind, *bench((96, 269), (306, 269), 126, 276)],
        held.near,
        held.front,
    )


def lying_cambered_barbell_row(lowered):
    """The bar comes from the floor up to the bench."""
    hand = (326, 236 + ARM) if lowered else (302, 296)
    return face_down_flat(hand, barbell(hand, 38)) + up_down(400, lowered, 300)


def lying_high_bench_barbell_curl(lowered):
    """The upper arms hang straight down in front of the bench, only the forearms
    move."""
    elbow = (326, 236 + UPPER_ARM)
    hand = at(elbow, -88 if lowered else 2, FOREARM)
    return face_down_flat(hand, barbell(hand, 27)) + moving(
        swing(elbow, 104, -58, -20), not lowered
    )


def barbell_rear_delt_row(lowered):
    """Seen from the front, bent forward: a wide grip, the elbows go out and up."""
    x, low = 230, 201
    y = low - 72
    hand = (98, 105) if lowered else (99.87, 56)
    arms = front_arms(x, y, hand, -1)
    if not lowered:
        for side, arm in zip((-1, 1), arms):
            arm[1] = (x + side * 99.87, y - 4)
    shapes = front_bent((x, low), arms)
    held = barbell_front(x, y + hand[1], half=134, plate=40)
    head = next(i for i, shape in enumerate(shapes) if shape[0] == "dot")
    hands = [dot(arm[-1], 11, FIGURE) for arm in arms]
    return [*shapes[: head - 1], *held, *hands, *shapes[head - 1 :]] + up_down(424, lowered, 200)


def alternating_kettlebell_row(lowered):
    """Two kettlebells: one comes up while the other one hangs, in turn."""
    hip, lean = (146, 226), 32
    waits = hang(hip, lean, -76)
    hand = hang(hip, lean, -100) if lowered else (196, 240)
    shoulder = at(hip, lean, TORSO)
    other = kettlebell(waits).front
    held = kettlebell(hand)
    return draw(
        pose(hip, lean, hand, leg(hip, (196, 386)), elbow=-1, hollow=True),
        [line([shoulder, fold(shoulder, waits, -1), waits], 20, FIGURE), *other],
        front=held.front,
    ) + up_down(370, lowered)


def alternating_renegade_row(lowered):
    """In the push-up position on two kettlebells: one comes to the ribs."""
    ankle, slope = (70, 364), 28.7
    knee = at(ankle, slope, SHIN)
    hip = at(knee, slope, THIGH)
    shoulder = at(hip, slope, TORSO)
    stays = at(shoulder, -90, ARM)
    ribs = at(at(shoulder, slope + 180, 50), slope - 90, 8)
    hand = (stays[0] - 8, stays[1] - 1) if lowered else ribs
    legs = Leg(knee, ankle, at(ankle, -72, FOOT))
    return draw(
        pose(hip, slope, hand, legs, elbow=-1, neck=slope + 6),
        [line([shoulder, fold(shoulder, stays, -1), stays], 20, FIGURE), *kettlebell(stays).front],
        front=kettlebell(hand).front,
    ) + up_down(420, lowered, 220)


def weighted_ball_hyperextension(lowered):
    """The belly on a big ball, a plate at the upper chest: the back comes up until the
    body is one line."""
    ankle, slope = (66, 378), 24
    knee = at(ankle, slope, SHIN)
    hip = at(knee, slope, THIGH)
    lean = -22 if lowered else slope
    shoulder = at(hip, lean, TORSO)
    chest = at(at(shoulder, lean, 2), lean - 90, 39)
    hand = at(chest, lean, -20)
    plate = [at(chest, lean, along) for along in (-34, 34)]
    middle, radius = (250, 350), 48
    return draw(
        pose(hip, lean, hand, Leg(knee, ankle, at(ankle, -28, FOOT)), elbow=-1, neck=lean),
        [dot(middle, radius, SUPPORT)],
        near=[line(plate, 26, CARD), line(plate, 17, WEIGHT)],
    ) + moving(swing(hip, 184, -16, 24), not lowered)


def sled_row(lowered):
    """Facing a loaded sled, two handles on ropes: the elbows go back and the sled
    comes nearer."""
    hip, lean = (112, 214), 72
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -34, ARM) if lowered else (150, 182)
    x = 330 if lowered else 292
    sled = [
        line([(x, 386), (x + 84, 386)], 14, SUPPORT),
        line([(x + 44, 386), (x + 44, 326)], 8, SUPPORT),
        *(bar(x + 14, 362 - 17 * i, 60, 14, 3, WEIGHT) for i in range(3)),
        line([hand, (x, 384)], 5, WEIGHT),
    ]
    return draw(
        pose(hip, lean, hand, leg(hip, (128, 386)), elbow=-1, hollow=True),
        sled,
        front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    ) + moving([(290, 280), (352, 280)], lowered)


# Shrugs


def snatch_shrug(lowered):
    """With the hands far apart, as for the snatch."""

    def load(arms):
        return [], barbell_front(200, arms[0][-1][1], half=140), []

    return shoulders_up(lowered, load, hand=(108, 99.6)) + up_down(404, lowered, 120)


def calf_machine_shoulder_shrug(lowered):
    """Under the shoulder pads of the calf machine: only the shoulders go up."""

    def load(arms):
        y = arms[0][0][1] - 24
        posts = [line([(x, 40), (x, 400)], 10, SUPPORT) for x in (92, 308)]
        pads = [
            shape
            for side in (-1, 1)
            for shape in (
                line([(200 + side * 34, y), (200 + side * 56, y)], 28, CARD),
                line([(200 + side * 34, y), (200 + side * 56, y)], 18, WEIGHT),
            )
        ]
        arm = [line([(200 + side * 56, y), (200 + side * 108, y)], 8, WEIGHT) for side in (-1, 1)]
        return [*posts, *arm], pads, []

    return shoulders_up(lowered, load, hand=(50, 121)) + up_down(400, lowered, 170)


# Curls


def dumbbell_prone_incline_curl(lowered):
    """Face down on the slanted bench, the upper arms hang straight down."""
    elbow = at(at((188, 252), 42, TORSO), -90, UPPER_ARM)
    hand = at(elbow, -86 if lowered else 36, FOREARM)
    return on_slanted_bench(False, small_disc, hand) + moving(
        swing(elbow, 112, -48, 8), not lowered
    )


def lying_cable_curl(lowered):
    """On the back on the floor, the feet at the tower: only the forearms move."""
    hip = (214, 379)
    shoulder = at(hip, 180, TORSO)
    elbow = at(shoulder, 12, UPPER_ARM)
    hand = at(elbow, 14 if lowered else 112, FOREARM)
    held = low_tower(hand, 0 if lowered else 60, (392, 340), 418)
    return draw(
        pose(hip, 180, hand, limb(hip, 6, -6, 86), elbow=-1, neck=176),
        held.behind,
        front=held.front,
    ) + moving(swing(elbow, 96, 30, 92), not lowered)


def lying_close_grip_bar_curl_on_high_pulley(lowered):
    """On a bench below a high pulley, the upper arms point straight up: the bar
    comes down to the forehead."""
    hip = (272, 288)
    shoulder = at(hip, 180, TORSO)
    elbow = at(shoulder, 90, UPPER_ARM)
    hand = at(elbow, 100 if lowered else 208, FOREARM)
    post, pulley = 54, (118, 74)
    tower = [
        line([(post, 74), (post, 400)], 10, SUPPORT),
        line([(post, 74), pulley], 10, SUPPORT),
        *(
            bar(post - 26, 380 - 17 * i - (0 if lowered else 50), 52, 14, 3, WEIGHT)
            for i in range(4)
        ),
        line([hand, pulley], 5, WEIGHT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
    ]
    return draw(
        pose(hip, 180, hand, leg(hip, (362, 386)), elbow=-1),
        [*tower, *bench((150, 320), (296, 320), 170, 280)],
        front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    ) + up_down(262, not lowered, 180)


def lying_supine_dumbbell_curl(lowered):
    """On the back on a bench, the arms hang down at its sides."""
    hip = (262, 268)
    shoulder = at(hip, 180, TORSO)
    elbow = at(shoulder, -50, UPPER_ARM)
    hand = at(elbow, -44 if lowered else 84, FOREARM)
    return draw(
        pose(hip, 180, hand, leg(hip, (352, 386)), elbow=-1),
        bench((132, 300), (286, 300), 150, 266),
        front=small_disc(hand).front,
    ) + up_down(84, lowered, 350)


def standing_curl(lowered, load, low=-68, high=48):
    hip = (180, 203.05)
    shoulder = at(hip, 88, TORSO)
    elbow = at(shoulder, -94, UPPER_ARM)
    turn = low if lowered else high
    hand = at(elbow, turn, FOREARM)
    return draw(pose(hip, 88, hand, leg(hip, (178, 386)), elbow=-1), *load(hand, turn)) + moving(
        swing(elbow, 146, -48, 12), not lowered
    )


def reverse_plate_curls(lowered):
    """Both hands hold a plate at its rim, seen from the edge."""

    def plate(hand, turn):
        ends = [at(hand, turn, along) for along in (6, 74)]
        return Load([line(ends, 15, WEIGHT)], [], [])

    return standing_curl(lowered, plate)


def seated_close_grip_concentration_barbell_curl(lowered):
    """Sitting, the upper arms at the insides of the thighs."""
    hip, lean = (146, 292), 54
    elbow = at(at(hip, lean, TORSO), -72, UPPER_ARM)
    hand = at(elbow, -60 if lowered else 34, FOREARM)
    held = barbell(hand, 30)
    return draw(
        pose(hip, lean, hand, leg(hip, (252, 386)), elbow=-1, neck=62),
        [*bench((104, 323), (184, 323), 118, 168), *held.behind],
        front=held.front,
    ) + moving(swing(elbow, 116, -34, 28), not lowered)


def standing_concentration_curl(lowered):
    """Bent forward, one upper arm hangs straight down; the other hand is on the
    thigh."""
    hip, lean = (150, 224), 34
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -90, UPPER_ARM)
    hand = at(elbow, -88 if lowered else 34, FOREARM)
    legs = leg(hip, (196, 386))
    rest = at(legs.knee, 104, 16)
    other = [shoulder, fold(shoulder, rest, -1), rest]
    return draw(
        pose(hip, lean, hand, legs, elbow=-1, hollow=True),
        [line(other, 20, FIGURE)],
        front=small_disc(hand).front,
    ) + moving(swing(elbow, 112, -44, 10), not lowered)


def standing_one_arm_dumbbell_curl_over_incline_bench(lowered):
    """Standing behind the raised back of a bench, the whole upper arm lies on it."""
    hip, lean, slope = (124, 203.05), 76, -52
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, slope, UPPER_ARM)
    hand = at(elbow, slope + 4 if lowered else 62, FOREARM)
    top, foot = (at(at(shoulder, slope, along), slope - 90, 24) for along in (18, 216))
    middle = between(top, foot, 0.5)
    return draw(
        pose(hip, lean, hand, leg(hip, (122, 386)), elbow=-1),
        [
            *bench((foot[0] - 4, 326), (foot[0] + 76, 326), foot[0] + 4, foot[0] + 62),
            line([middle, (middle[0], 400)], 10, SUPPORT),
        ],
        [line([top, foot], 28, CARD), line([top, foot], 18, SUPPORT)],
        small_disc(hand).front,
    ) + moving(swing(elbow, 112, -20, 38), not lowered)


def close_grip_ez_bar_curl_with_band(lowered):
    """The feet stand on a band whose ends are on the bar."""
    shapes = curl(lowered, -24, ez_bar)
    y = next(points for kind, ink, points, _ in shapes if kind == "line" and ink == WEIGHT)[0][1]
    band = cord([(94, y), (180, 397), (220, 397), (306, y)], 6)
    return behind_all(shapes, band)


# Forearms


def standing_palms_up_barbell_behind_the_back_wrist_curl(lowered):
    """The bar hangs behind the body: only the hands curl it up."""
    hip = STANDING
    wrist = (hip[0] - 44, hip[1] + 8)
    turn = 262 if lowered else 156
    held = at(wrist, turn, 28)
    plate = barbell(held, 34)
    return draw(
        pose(hip, 88, wrist, leg(hip, (200, 386)), elbow=1),
        plate.behind,
        front=[line([wrist, held], 27, CARD), line([wrist, held], 17, FIGURE), *plate.front],
    ) + moving(swing(wrist, 84, 236, 176), not lowered)


def wrist_roller(lowered):
    """Straight arms hold a short bar in front; turning it with the hands winds up
    the cord with the plate."""
    hip = (150, 203.05)
    shoulder = at(hip, 88, TORSO)
    hand = at(shoulder, -2, ARM)
    x, y = hand
    low = 340 if lowered else 190
    return draw(
        pose(hip, 88, hand, leg(hip, (152, 386)), elbow=-1),
        [line([hand, (x, low)], 5, WEIGHT), line([(x, low), (x, low + 52)], 26, WEIGHT)],
        front=[dot(hand, 17, CARD), dot(hand, 13, SUPPORT), dot(hand, 5, CARD)],
    ) + up_down(350, lowered, 270)


def plate_pinch(_):
    """Held: two plates pressed together by the fingers of one hand."""
    x, low = 200, 200
    left, right = front_arms(x, low - TORSO, (62, 119.5), 1)
    hx, hy = right[-1]
    plates = [
        shape
        for side in (-1, 1)
        for shape in (
            line([(hx + side * 9, hy + 6), (hx + side * 9, hy + 92)], 21, CARD),
            line([(hx + side * 9, hy + 6), (hx + side * 9, hy + 92)], 14, WEIGHT),
        )
    ]
    return front((x, low), [left, right], near=plates) + clock((372, 100))


MOVEMENTS = drawn(
    band_assisted_pull_up,
    wide_grip_rear_pull_up,
    scapular_pull_up,
    side_to_side_chins,
    gironda_sternum_chins,
    muscle_up,
    kipping_muscle_up,
    kneeling_high_pulley_row,
    kneeling_single_arm_high_pulley_row,
    elevated_cable_rows,
    full_range_of_motion_lat_pulldown,
    cable_incline_pushdown,
    shotgun_row,
    incline_bench_pull,
    lying_cambered_barbell_row,
    barbell_rear_delt_row,
    alternating_kettlebell_row,
    alternating_renegade_row,
    weighted_ball_hyperextension,
    sled_row,
    snatch_shrug,
    calf_machine_shoulder_shrug,
    dumbbell_prone_incline_curl,
    lying_high_bench_barbell_curl,
    lying_cable_curl,
    lying_close_grip_bar_curl_on_high_pulley,
    lying_supine_dumbbell_curl,
    reverse_plate_curls,
    seated_close_grip_concentration_barbell_curl,
    standing_concentration_curl,
    standing_one_arm_dumbbell_curl_over_incline_bench,
    close_grip_ez_bar_curl_with_band,
    standing_palms_up_barbell_behind_the_back_wrist_curl,
    wrist_roller,
    plate_pinch,
)
