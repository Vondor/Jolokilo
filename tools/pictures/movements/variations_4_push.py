# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fourth round for chest, shoulders and triceps: bands and chains on the bench
press, turning the upper arm, and throws with a ball."""

import math

from ..extras import (
    ARM,
    STANDING,
    ball,
    before_figure,
    chain,
    cord,
    rack,
    tower_beside,
)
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
    bench,
    dot,
    draw,
    drawn,
    dumbbell,
    fold,
    front,
    front_arms,
    front_lying,
    leg,
    line,
    moving,
    pose,
    seat,
    smaller,
    swing,
    two_towers,
    up_down,
)
from .approved import bench_press
from .batch_3 import plank
from .variations_2_pull import on_slanted_bench
from .variations_2_push import flyes_on_a_bench, push_up, stool
from .variations_3_push import (
    HIGH,
    READY,
    at_the_waist,
    back_to_forehead,
    bell,
    nothing,
    on_the_floor,
    overhead_extension,
    pressing,
)
from .variations_4_legs import from_above
from .variations_push import decline_barbell_bench_press, small_disc

# Chest


def decline_dumbbell_flyes(lowered):
    """Half from the front: the head is the lowest point, pads hold the legs."""
    return flyes_on_a_bench(
        lowered,
        slope=-17,
        middle=(250, 262),
        arms=(((-14, 58, 12), (-16, 116, 22)), ((2, 22, 58), (-4, -18, 106))),
        legs=((0, 16, 0), (88, 28, 27), (112, 30, -60), (138, 36, -54)),
        seated=False,
        ways=(((150, 240), 92, 166, 106), ((236, 214), 100, 16, 70)),
    )


def incline_cable_flye(lowered):
    """The incline flye between two low pulleys: each hand holds a cable."""

    def cables(down, side, hand, seen):
        pulley = seen((-30, side * 150, -72))
        post = (pulley[0], pulley[1] - 150)
        lifted = 0 if down else 36
        return [
            line([post, (pulley[0], min(398, pulley[1] + 14))], 10, SUPPORT),
            *(
                bar(pulley[0] - 20, pulley[1] - 34 - 15 * i - lifted, 40, 12, 3, WEIGHT)
                for i in range(2)
            ),
            line([hand, pulley], 5, WEIGHT),
            dot(pulley, 12, SUPPORT),
            dot(pulley, 5, CARD),
        ]

    return flyes_on_a_bench(lowered, cables=cables)


def suspended_push_up(lowered):
    """The hands in two straps that hang from above."""
    ankle, up = (62, 363), 26
    hand = (62 + 285 * math.cos(math.radians(up)) - 8, 359)
    x, y = hand
    straps = [
        line([(x - 40, 24), (x + 40, 24)], 10, SUPPORT),
        line([(x, 24), (x - 13, y)], 5, SUPPORT),
        line([(x, 24), (x + 13, y)], 5, SUPPORT),
        line([(x - 15, y), (x + 15, y)], 9, SUPPORT),
    ]
    return push_up(lowered, ankle, 8, up, hand, -82, behind=straps) + up_down(434, lowered, 210)


def with_ball(lowered, near, far, hip=STANDING, way=((330, 120), (392, 120))):
    lean = 88
    shoulder = at(hip, lean, TORSO)
    hand = near(shoulder) if lowered else far(shoulder)
    middle = (hand[0] + 20, hand[1] - 2)
    return draw(
        pose(hip, lean, hand, leg(hip, (hip[0] + 2, 386)), elbow=-1),
        front=ball(middle),
    ) + moving(list(way), not lowered)


def medicine_ball_chest_pass(lowered):
    """From the chest straight forward, until the arms are straight and the ball
    flies."""
    return with_ball(
        lowered,
        lambda shoulder: (shoulder[0] + 34, shoulder[1] + 34),
        lambda shoulder: at(shoulder, -4, ARM),
        way=((290, 40), (352, 40)),
    )


def supine_chest_throw(lowered):
    """Lying on the floor: from the chest straight up, the ball leaves the hands."""
    hip = (250, 379)
    shoulder = at(hip, 180, TORSO)
    hand = (shoulder[0] + 26, shoulder[1] - 46) if lowered else at(shoulder, 88, ARM)
    middle = (hand[0], hand[1] - (22 if lowered else 60))
    shapes = draw(
        pose(hip, 180, hand, leg(hip, (348, 386)), elbow=-1, neck=176), front=ball(middle)
    )
    return shapes + up_down(300, lowered, 210)


def overhead_slam(lowered):
    """From far above the head down to the floor in front of the feet."""
    if lowered:
        hip, lean = (196, 203.05), 90
        hand = at(at(hip, lean, TORSO), 82, ARM)
        shapes = draw(
            pose(hip, lean, hand, leg(hip, (198, 386)), elbow=-1, neck=84, hollow=True),
            front=ball((hand[0] + 4, hand[1] - 18)),
        )
        return smaller(shapes, 0.78) + moving([(330, 150), (330, 216)], False)
    hip, lean = (138, 262), 30
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -72, ARM)
    shapes = draw(
        pose(hip, lean, hand, leg(hip, (192, 386)), elbow=-1, hollow=True),
        front=ball((hand[0] + 14, 372)),
    )
    return smaller(shapes, 0.78) + moving([(376, 180), (376, 246)], True)


# On the bench, with bands and chains


def in_chains(hand, floor=398):
    """The chains hang from both ends of the bar."""
    held = barbell(hand)
    return held._replace(front=[*chain(hand, floor), *held.front])


def bench_press_with_chains(lowered):
    return bench_press(lowered, in_chains)


def floor_press_with_chains(lowered):
    return on_the_floor(lowered, in_chains)


def bench_press_with_bands(lowered):
    """A band below the bench instead of a bar: one handle in each hand."""

    def band(hand):
        x, y = hand
        return Load(
            [line([hand, (120, 386)], 6, WEIGHT)],
            [],
            [
                line([(x - 12, y), (x + 12, y)], 18, CARD),
                line([(x - 12, y), (x + 12, y)], 10, WEIGHT),
            ],
        )

    return bench_press(lowered, band)


def reverse_band_bench_press(lowered):
    """The bands hang from the top of the rack, so they carry part of the weight."""
    return from_above(bench_press(lowered), 72, 336)


def chain_press(lowered):
    """A chain hangs from a handle in each hand; below, more of it lies on the
    floor."""
    return bench_press(lowered, handle_and_chain)


def handle_and_chain(hand, _=None):
    x, y = hand
    grips = [
        line([(x - 12, y), (x + 12, y)], width, ink) for width, ink in ((18, CARD), (10, WEIGHT))
    ]
    return Load([], [], [*chain(hand), *grips])


def flat(lowered, low, behind=(), near=(), high=None, plate=48):
    """The press on a flat bench, with things on the chest or behind."""
    hip = (276, 288)
    shoulder = at(hip, 180, TORSO)
    hand = low if lowered else high or (shoulder[0] + 6, shoulder[1] - 121.6)
    held = barbell(hand, plate)
    return draw(
        pose(hip, 180, hand, leg(hip, (364, 386)), elbow=-1),
        [*behind, *held.behind, *bench((108, 320), (296, 320), 140, 280)],
        near=near,
        front=held.front,
    ) + up_down(410, lowered, 190)


def board_press(lowered):
    """Boards on the chest stop the bar before the lowest point."""
    boards = [bar(180, 270 - 15 * (i + 1), 66, 12, 2, SUPPORT) for i in range(2)]
    return flat(lowered, (208, 231), near=boards)


def pin_presses(lowered):
    """In a rack: every press starts from the bar lying still on the pins."""
    pins = [
        *rack(92, 326, 60),
        line([(92, 233), (326, 233)], 10, SUPPORT),
    ]
    return flat(lowered, (206, 221), behind=pins)


# Pullovers and presses


def front_raise_and_pullover(lowered):
    """Straight arms take the bar in a half circle from the thighs until it is
    behind the head."""
    hip = (276, 288)
    shoulder = at(hip, 180, TORSO)
    hand = at(shoulder, 15, 121) if lowered else at(shoulder, 166, 121)
    held = barbell(hand, 34)
    return draw(
        pose(hip, 180, hand, leg(hip, (364, 386)), elbow=-1),
        [*bench((142, 320), (292, 320), 162, 272), *held.behind],
        front=held.front,
    ) + moving(swing(shoulder, 160, 32, 134), not lowered)


def wide_grip_decline_barbell_pullover(lowered):
    """On the sloping bench: straight arms, from behind the head to above the
    chest."""

    def reach(shoulder):
        return at(shoulder, 150 if lowered else 86, 121)

    shapes = decline_barbell_bench_press(lowered, lambda at: barbell(at, 32), reach=reach)
    shoulder = at((246, 266), 197, TORSO)
    return shapes[:-2] + moving(swing(shoulder, 166, 100, 126)[::-1], not lowered)


def one_arm_floor_press(lowered):
    """One hand holds the middle of the bar, which points along the body."""

    def along(hand):
        x, y = hand
        ends = (x - 104, x + 104)
        rod = [(x - 122, y), (x + 122, y)]
        return Load(
            [],
            [],
            [
                line(rod, 16, CARD),
                line(rod, 8, WEIGHT),
                *(
                    line([(end, y - 32), (end, y + 32)], width, ink)
                    for end in ends
                    for width, ink in ((24, CARD), (15, WEIGHT))
                ),
                dot(hand, 10, FIGURE),
            ],
        )

    return on_the_floor(lowered, along)


def alternating_floor_press(lowered):
    """Two kettlebells: one waits with a straight arm, the other one comes down and
    goes up again."""
    hip = (250, 379)
    shoulder = at(hip, 180, TORSO)
    waits = at(shoulder, 76, ARM)
    shapes = on_the_floor(lowered, lambda hand: Load([], [], bell(hand, 999)))
    other = [line([shoulder, fold(shoulder, waits, -1), waits], 20, FIGURE), *bell(waits, 0)]
    return before_figure(shapes, other)


def tate_press(lowered):
    """Seen from the head: the elbows point out; the dumbbells come down to the
    middle of the chest and go up again."""
    x, y = 230, 288
    arms = (
        [
            [(x + side * dx, y + dy) for dx, dy in ((SHOULDERS, 0), (92.26, -30), (42, -62.77))]
            for side in (-1, 1)
        ]
        if lowered
        else front_arms(x, y, (44, -121.7), -1)
    )
    held = [
        shape
        for *_, hand in arms
        for shape in dumbbell(hand, 90 if lowered else 0, 0.8, 11, 13).near
    ]
    return front_lying(x, y, arms, held) + up_down(400, lowered, 200)


def jm_press(lowered):
    """Half press, half triceps extension: the elbows go forward and the bar comes to
    above the throat."""
    hip = (284, 288)
    shoulder = at(hip, 180, TORSO)
    if lowered:
        hand = at(at(shoulder, 44, UPPER_ARM), 158, FOREARM)
    else:
        hand = at(shoulder, 86, ARM)
    held = barbell(hand, 34)
    return draw(
        pose(hip, 180, hand, leg(hip, (372, 386)), elbow=-1),
        [*bench((116, 320), (300, 320), 150, 280), *held.behind],
        front=held.front,
    ) + up_down(404, lowered, 190)


# Triceps


def chain_handle_extension(lowered):
    """The upper arms stay upright; a chain hangs from each handle."""
    shapes, way = back_to_forehead(lowered, handle_and_chain)
    return shapes + way


def band_skull_crusher(lowered):
    """A band from the foot of the bench at the head."""

    def band(hand, _):
        return Load(
            [line([hand, (84, 392)], 6, WEIGHT), bar(66, 386, 36, 14, 4, SUPPORT)],
            [],
            [dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
        )

    shapes, way = back_to_forehead(lowered, band)
    return shapes + way


def lying_close_grip_barbell_triceps_extension_behind_the_head(lowered):
    """The upper arms lean back, so that the bar goes down behind the head."""
    hip = (300, 288)
    shoulder = at(hip, 180, TORSO)
    elbow = at(shoulder, 118, UPPER_ARM)
    hand = at(elbow, 212 if lowered else 112, FOREARM)
    held = barbell(hand, 30)
    return draw(
        pose(hip, 180, hand, leg(hip, (388, 386)), elbow=-1),
        [*bench((136, 320), (316, 320), 166, 296), *held.behind],
        front=held.front,
    ) + moving(swing(elbow, 92, 134, 188)[::-1], not lowered)


def cable_incline_triceps_extension(lowered):
    """On a slanted bench with the back to a high pulley: the elbows stay at the
    sides, only the forearms move."""
    hip, lean = (236, 300), 142
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -26, UPPER_ARM)
    hand = at(elbow, 96 if lowered else -8, FOREARM)
    post, pulley = 76, (112, 74)
    lifted = 0 if lowered else 40
    tower = [
        line([(post, 74), (post, 400)], 10, SUPPORT),
        line([(post, 74), pulley], 10, SUPPORT),
        *(bar(post - 26, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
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
    ) + moving(swing(elbow, 96, 12, 66), lowered)


def speed_band_overhead_triceps(lowered):
    """One stands on the band, which runs up behind the back."""

    def band(hand):
        return Load(
            [line([hand, (162, 396), (206, 398)], 6, WEIGHT)],
            [],
            [dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
        )

    return overhead_extension(lowered, band)


def kettlebell_overhead_triceps_extension(lowered):
    """The bell hangs behind the hands."""
    return overhead_extension(lowered, lambda hand: Load([], [], bell(hand, 999)))


def body_tricep_press(lowered):
    """Leaning on a fixed bar: the elbows bend until the forehead is close to it,
    the body stays one line."""
    ankle, slope = (84, 380), 45 if lowered else 58
    knee = at(ankle, slope, SHIN)
    hip = at(knee, slope, THIGH)
    at(hip, slope, TORSO)
    grip = at(at(ankle, 58, SHIN + THIGH + TORSO), -34, ARM - 0.3)
    post = grip[0] + 44
    return draw(
        pose(hip, slope, grip, Leg(knee, ankle, at(ankle, -20, FOOT)), elbow=-1, neck=slope - 4),
        [
            line([(post, 90), (post, 400)], 10, SUPPORT),
            line([(post - 40, 399), (post + 40, 399)], 10, SUPPORT),
            line([grip, (post, grip[1])], 10, SUPPORT),
        ],
        front=[dot(grip, 14, CARD), dot(grip, 10, SUPPORT)],
    ) + moving(swing(ankle, 334, 66, 78), not lowered)


def body_up(lowered):
    """From the forearms onto the hands: the elbows straighten and lift the straight
    body."""
    if lowered:
        return plank(True)[:-4] + up_down(434, lowered, 210)
    hand, ankle = (382, 388), (62, 363)
    slope = 24
    while math.dist(at(ankle, slope, 283), hand) > ARM:
        slope -= 0.05
    knee = at(ankle, slope, SHIN)
    hip = at(knee, slope, THIGH)
    return draw(
        pose(hip, slope, hand, Leg(knee, ankle, at(ankle, -82, FOOT)), elbow=-1, neck=slope + 6)
    ) + up_down(434, lowered, 210)


def close_grip_push_up_off_of_a_dumbbell(lowered):
    """Both hands on one upright dumbbell."""
    ankle, up = (62, 363), 29
    x = 62 + 285 * math.cos(math.radians(up)) - 2
    stands = dumbbell((x, 367), 90, 1.0, 16, 18).near
    shapes = push_up(lowered, ankle, 11, up, (x, 340), -78, close=True, behind=stands)
    return shapes + up_down(434, lowered, 210)


# Shoulders


def rotation(lowered, outward, side, tower, figure=(230, 200), sitting=False, hold=None):
    """From the front: the upper arm stays at the side, the elbow at a right angle;
    only the forearm turns, `outward` or to the belly. `side` is that of the arm
    that works, `tower` that of the pulley."""
    x, low = figure
    y = low - TORSO
    elbow = (x + side * 48, y + 61.19)
    inside, outside = (
        (elbow[0] - side * 59.79, elbow[1] + 5),
        (elbow[0] + side * 59.79, elbow[1] - 5),
    )
    hand = inside if lowered == outward else outside
    right = [(x + side * SHOULDERS, y), elbow, hand]
    left = at_the_waist(x, y, -side)
    post = x + tower * 172
    if hold == "cable":
        behind, pulley = tower_beside(post, elbow[1], 0 if lowered else 60, tower, 70)
    else:
        pulley = (post, elbow[1])
        behind = [
            line([(post, 72), (post, 400)], 10, SUPPORT),
            line([(post, elbow[1] - 8), (post, elbow[1] + 8)], 20, WEIGHT),
        ]
    cable = cord([pulley, hand], 5 if hold == "cable" else 7)
    shapes = front(
        (x, low),
        [left, right] if side > 0 else [right, left],
        sitting=sitting,
        behind=[*behind, *(stool(x) if sitting else [])],
    )
    arms = [line([elbow, hand], 30, CARD), line(right, 20, FIGURE)]
    way = [(hand_x, elbow[1] + 42) for hand_x in (elbow[0] + side * 2, elbow[0] + side * 66)]
    return [
        *shapes,
        *cable,
        *arms,
        dot(hand, 14, CARD),
        dot(hand, 10, WEIGHT),
    ] + moving(way, lowered != outward)


def external_rotation_with_band(lowered):
    """The band pulls to the belly, the hand goes out."""
    return rotation(lowered, True, -1, 1)


def external_rotation_with_cable(lowered):
    return rotation(lowered, True, -1, 1, hold="cable")


def internal_rotation_with_band(lowered):
    """The band pulls out, the hand goes to the belly."""
    return rotation(lowered, False, -1, -1)


def cable_internal_rotation(lowered):
    """Sitting beside the pulley."""
    return rotation(lowered, False, -1, -1, (230, 281), True, "cable")


def seated_cable_shoulder_press(lowered):
    """Sitting between two low pulleys."""
    hip, held = (230, 281), []

    def behind(hands):
        towers = two_towers(hands, 0 if lowered else 60, high=False)
        held.extend(towers.front)
        return [*towers.behind, *stool(hip[0])]

    return [*pressing(lowered, nothing, hip, None, behind, sitting=True), *held] + up_down(
        430, lowered, 150
    )


def one_bell(lowered, start, hip=(200, 200), **figure):
    x, y = hip[0], hip[1] - TORSO
    right = start if lowered else front_arms(x, y, HIGH, -1)[1]
    return front(hip, [at_the_waist(x, y, -1), right], over=bell(right[-1], x), **figure)


def kettlebell_arnold_press(lowered):
    """The hand starts in front of the shoulder with the palm to the body and turns
    on the way up."""
    x, y = 200, 98
    start = [(x + dx, y + dy) for dx, dy in ((SHOULDERS, 0), (52, 56), (44, 2))]
    return smaller(one_bell(lowered, start), 0.8) + up_down(380, lowered, 180)


def kettlebell_seated_press(lowered):
    """Sitting on the floor with spread legs."""
    x, low = 210, 366
    y = low - TORSO
    legs = [
        [
            (x + side * 16, low),
            (x + side * 78, low + 10),
            (x + side * 140, low + 20),
            (x + side * 150, low + 4),
        ]
        for side in (-1, 1)
    ]
    right = front_arms(x, y, READY, -1)[1]
    return one_bell(lowered, right, (x, low), legs=legs) + up_down(400, lowered, 200)


def kettlebell_seesaw_press(lowered):
    """While one arm goes up, the other one comes down."""
    x, y = 230, 98
    low, high = front_arms(x, y, READY, -1), front_arms(x, y, HIGH, -1)
    arms = [high[0], low[1]] if lowered else [low[0], high[1]]
    over = [shape for arm in arms for shape in bell(arm[-1], x)]
    return (
        smaller(front((x, 200), arms, over=over), 0.8)
        + up_down(400, lowered, 180)
        + up_down(60, not lowered, 180)
    )


def standing_palm_in_one_arm_dumbbell_press(lowered):
    """The palm faces the head, so the dumbbell is seen from its end."""

    def load(hand, _):
        return small_disc(hand).front

    return smaller(pressing(lowered, load, other="waist"), 0.8) + up_down(380, lowered, 180)


def over_the_head(lowered, hip, legs, behind=()):
    """The bar goes in a low arc from the collarbones over the head to the neck."""
    shoulder = at(hip, 90, TORSO)
    hand = (shoulder[0] + 38, shoulder[1] + 2) if lowered else (shoulder[0] - 30, shoulder[1] - 24)
    held = barbell(hand, 44)
    top = (shoulder[0] + 2, shoulder[1] - 34)
    body = pose(hip, 90, hand, legs, elbow=-1 if lowered else 1, neck=90 if lowered else 78)
    if not lowered:  # the upper arm also points at the viewer
        body = body._replace(elbow=(shoulder[0] + 4, shoulder[1] + 34))
    return smaller(draw(body, [*behind, *held.behind], front=held.front), 0.86), top


def standing_bradford_press(lowered):
    hip = (200, 203.05)
    shapes, _ = over_the_head(lowered, hip, leg(hip, (200, 386)))
    return shapes + moving(swing((206, 112), 84, 34, 146), not lowered)


def bradford_rocky_presses(lowered):
    """The same, sitting."""
    hip = (180, 292)
    shapes, _ = over_the_head(lowered, hip, leg(hip, (270, 386)), seat(hip))
    return shapes + moving(swing((189, 188), 84, 34, 146), not lowered)


def straight_raises_on_incline_bench(lowered):
    """Face down on the slanted bench: straight arms go up to the front."""
    shoulder = at((188, 252), 42, TORSO)
    return on_slanted_bench(lowered, lambda at: barbell(at, 32), at(shoulder, 8, ARM)) + moving(
        swing(shoulder, 164, -58, -22), not lowered
    )


def anti_gravity_press(lowered):
    """Face down on the slanted bench: from below the chin straight forward."""
    shoulder = at((188, 252), 42, TORSO)
    hand = (shoulder[0] + 46, shoulder[1] + 24) if lowered else at(shoulder, 2, ARM)
    return on_slanted_bench(False, lambda at: barbell(at, 30), hand) + moving(
        [(322, 262), (386, 262)], not lowered
    )


def landmine_linear_jammer(lowered):
    """One end of the bar turns on the floor in front; from a squat the legs and then
    the arms push the other end up."""
    ground = (428, 390)
    if lowered:
        hip, lean, hand, ankle = (118, 284), 60, (208, 214), (166, 386)
    else:
        hip, lean, ankle = (160, 206), 76, (156, 386)
        hand = at(ground, 119, math.dist((208, 214), ground))
    turn = -math.degrees(math.atan2(hand[1] - ground[1], hand[0] - ground[0]))
    plate = at(ground, turn, math.dist(hand, ground) - 46)
    edge = [at(plate, turn + side, 32) for side in (90, 270)]
    return smaller(
        draw(
            pose(hip, lean, hand, leg(hip, ankle), elbow=-1),
            [
                line([ground, at(hand, turn, 8)], 9, WEIGHT),
                line(edge, 24, CARD),
                line(edge, 15, WEIGHT),
                dot((ground[0], 392), 10, SUPPORT),
            ],
            front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
        ),
        0.9,
    ) + up_down(386, lowered, 130)


def battling_ropes(lowered):
    """One arm goes up while the other one comes down; waves run through the
    ropes."""
    hip, lean = (112, 226), 66
    shoulder = at(hip, lean, TORSO)
    high, low = at(shoulder, 2, ARM - 8), at(shoulder, -52, ARM - 8)
    near, far = (low, high) if lowered else (high, low)

    def waves(hand, swell):
        x, y = hand
        points = []
        for i in range(41):
            share = i / 40
            fall = y + (392 - y) * (1 - (1 - share) ** 1.7)
            wave = swell * 24 * math.sin(share * 9.4) * (1 - share)
            points.append((x + (426 - x) * share, min(394, fall - wave)))
        return line(points, 9, WEIGHT)

    other = [shoulder, fold(shoulder, far, -1), far]
    sign = 1 if lowered else -1
    return draw(
        pose(hip, lean, near, leg(hip, (134, 386)), elbow=-1, hollow=True),
        [waves(far, sign), line(other, 20, FIGURE), dot((426, 392), 11, SUPPORT)],
        front=[waves(near, -sign), dot(near, 14, CARD), dot(near, 10, FIGURE)],
    ) + up_down(330, not lowered, 120)


def car_drivers(lowered):
    """Straight arms hold a plate in front of the chest and turn it like a steering
    wheel."""
    x, y, turn = 200, 98, 48 if lowered else -48
    middle = (x, y + 54)
    hands = [at(middle, side + turn, 48) for side in (180, 0)]
    arms = [
        [
            (x + side * SHOULDERS, y),
            ((x + side * SHOULDERS + hand[0]) / 2 + side * 8, (y + hand[1]) / 2 + 4),
            hand,
        ]
        for side, hand in zip((-1, 1), hands)
    ]
    shapes = front((x, 200), arms)
    first = next(i for i, shape in enumerate(shapes) if shape[0] == "dot")
    plate = [
        dot(middle, 53, CARD),
        dot(middle, 46, WEIGHT),
        dot(middle, 8, CARD),
        line([at(middle, 90 + turn, 24), at(middle, 90 + turn, 36)], 8, CARD),
    ]
    ways = [swing(middle, 96, start, start - 56) for start in (28, 208)]
    return [*shapes[:first], *plate, *shapes[first:]] + [
        shape for way in ways for shape in moving(way, not lowered)
    ]


MOVEMENTS = drawn(
    decline_dumbbell_flyes,
    incline_cable_flye,
    suspended_push_up,
    medicine_ball_chest_pass,
    supine_chest_throw,
    overhead_slam,
    bench_press_with_chains,
    floor_press_with_chains,
    bench_press_with_bands,
    reverse_band_bench_press,
    chain_press,
    board_press,
    pin_presses,
    front_raise_and_pullover,
    wide_grip_decline_barbell_pullover,
    one_arm_floor_press,
    alternating_floor_press,
    tate_press,
    jm_press,
    chain_handle_extension,
    band_skull_crusher,
    lying_close_grip_barbell_triceps_extension_behind_the_head,
    cable_incline_triceps_extension,
    speed_band_overhead_triceps,
    kettlebell_overhead_triceps_extension,
    body_tricep_press,
    body_up,
    close_grip_push_up_off_of_a_dumbbell,
    external_rotation_with_band,
    external_rotation_with_cable,
    internal_rotation_with_band,
    cable_internal_rotation,
    seated_cable_shoulder_press,
    kettlebell_arnold_press,
    kettlebell_seated_press,
    kettlebell_seesaw_press,
    standing_palm_in_one_arm_dumbbell_press,
    standing_bradford_press,
    bradford_rocky_presses,
    straight_raises_on_incline_bench,
    anti_gravity_press,
    landmine_linear_jammer,
    battling_ropes,
    car_drivers,
)
