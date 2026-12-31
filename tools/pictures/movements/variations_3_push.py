# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Third round for chest, shoulders and triceps."""

import math

from ..extras import bare_bar, bell_at_shoulder, bending, free_arm, racked_arm
from ..parts import (
    BENT_TORSO,
    CARD,
    FIGURE,
    FLOOR,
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
    curve,
    disc,
    dot,
    draw,
    drawn,
    dumbbell,
    fold,
    front,
    front_arms,
    front_bent,
    front_limbs,
    front_lying,
    hang,
    leg,
    line,
    low_tower,
    moving,
    pivot_of,
    plate_machine,
    pose,
    rope,
    seat,
    sitting_legs,
    smaller,
    swing,
    two_towers,
    up_down,
)
from .approved import bench_press
from .batch_2 import across_a_bench, triceps_pushdown
from .batch_3 import sideways
from .variations_2_push import push_up, stool
from .variations_push import decline_barbell_bench_press, one_above, rail_beyond, small_disc

ARM = UPPER_ARM + FOREARM - 0.1
STANDING = (180, 203.05)


# Presses lying down


def smith_machine_close_grip_bench_press(lowered):
    return bench_press(lowered, rail_beyond, close=True, rail=True)


def neck_press(lowered):
    """The bar comes down to just above the neck, not to the chest."""
    return bench_press(lowered, neck=True)


def one_arm_dumbbell_bench_press(lowered):
    """The free hand lies on the belly."""
    shapes = bench_press(lowered, disc)
    free = [(218, 246), (272, 246)]
    return [*shapes[:-6], line(free, 28, CARD), line(free, 18, FIGURE), *shapes[-6:]]


def bench_press_powerlifting(lowered):
    """With a high arch: only the upper back and the hips touch the bench, the feet
    stand far back."""
    shoulder = (170, 270)
    hand = (214, 204) if lowered else (182, 149)
    arm = [shoulder, fold(shoulder, hand, -1), hand]
    body = [
        (140, 262), (172, 242), (216, 226), (262, 240), (302, 262), (318, 281),
        (302, 297), (272, 284), (226, 266), (186, 284), (152, 297), (137, 281),
    ]
    held = bare_bar(hand)
    legs = [(302, 279), (382, 268), (344, 384), (368, 390)]
    return [
        FLOOR,
        *bench((82, 308), (308, 308), 120, 290),
        *held.behind,
        dot((98, 273), 24, FIGURE),
        curve(body, FIGURE),
        line(legs[:3], 34, CARD),
        line(legs, 24, FIGURE),
        line(arm, 30, CARD),
        line(arm, 20, FIGURE),
        *held.front,
    ] + up_down(410, lowered, 180)


def on_the_floor(lowered, load, reach=4):
    """The upper arms come down until they lie on the floor, the forearms stay
    upright."""
    hip = (250, 379)
    shoulder = at(hip, 180, TORSO)
    if lowered:
        elbow = at(shoulder, -4, UPPER_ARM)
        hand = at(elbow, 90, FOREARM)
    else:
        hand = (shoulder[0] + reach, shoulder[1] - math.sqrt(ARM**2 - reach**2))
    held = load(hand)
    return draw(
        pose(hip, 180, hand, leg(hip, (348, 386)), elbow=-1, neck=176), *held
    ) + up_down(410, lowered, 230)


def floor_press(lowered):
    return on_the_floor(lowered, barbell)


def dumbbell_floor_press(lowered):
    return on_the_floor(lowered, dumbbell)


def one_arm_kettlebell_floor_press(lowered):
    """The ball rests on the back of the forearm."""
    return on_the_floor(lowered, lambda hand: Load([], [], bell(hand, 0)))


def close_grip_dumbbell_press(lowered):
    """One upright dumbbell in both hands."""

    def hand(shoulder):
        return (shoulder[0] + 34, shoulder[1] - 72) if lowered else at(shoulder, 84, ARM)

    return across_a_bench(
        lowered, hand, lambda at: one_above(at).near, up_down(410, lowered, 190)
    )


def bent_arm_dumbbell_pullover(lowered):
    """The elbows stay bent; the dumbbell goes from above the chest behind the head."""

    def hand(shoulder):
        return at(at(shoulder, 146, UPPER_ARM), 196, FOREARM) if lowered else at(shoulder, 88, 108)

    def held(hand):
        return dumbbell((hand[0], hand[1] + 26), 90, 1.8).near

    return across_a_bench(
        lowered, hand, held, moving(swing((184, 262), 164, 108, 142)[::-1], not lowered)
    )


def bent_arm_barbell_pullover(lowered):
    """Lying along the bench, the bar goes behind the head with bent elbows."""
    hip = (290, 288)
    shoulder = at(hip, 180, TORSO)
    hand = at(at(shoulder, 140, UPPER_ARM), 200, FOREARM) if lowered else at(shoulder, 84, 108)
    held = barbell(hand, 32)
    return draw(
        pose(hip, 180, hand, leg(hip, (378, 386)), elbow=-1),
        [*bench((156, 320), (306, 320), 176, 286), *held.behind],
        front=held.front,
    ) + moving(swing(shoulder, 156, 112, 146)[::-1], not lowered)


def leverage_decline_chest_press(lowered):
    """Sitting: from the lower chest forward and down; the plates go up."""
    hip, lean = (166, 292), 100
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -128, UPPER_ARM)
    low, high = at(elbow, -12, FOREARM), at(shoulder, -34, ARM)
    hand = low if lowered else high
    pivot = pivot_of(low, high, 150)
    turn = -math.degrees(math.atan2(hand[1] - pivot[1], hand[0] - pivot[0]))
    held = plate_machine(
        pivot, hand, at(pivot, turn + 44, 100), (84, 398), (84, pivot[1]), pivot
    )
    return draw(
        pose(hip, lean, hand, leg(hip, (256, 386)), elbow=-1, neck=92),
        [*held.behind, *seat(hip, lean)],
        held.near,
        held.front,
    ) + moving([(350, 214), (404, 250)], not lowered)


# Cables for the chest


def cable_chest_press(lowered):
    """Sitting with the back at a pad and to the pulley."""
    hip, lean = (196, 292), 94
    shoulder = at(hip, lean, TORSO)
    hand = at(at(shoulder, -138, UPPER_ARM), 2, FOREARM) if lowered else at(shoulder, -8, ARM)
    post, pulley = 66, (92, shoulder[1] + 34)
    lifted = 0 if lowered else 60
    held = [
        line([(post, 100), (post, 400)], 10, SUPPORT),
        line([(post, pulley[1]), pulley], 10, SUPPORT),
        *(bar(post - 26, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
        *seat(hip, lean),
        line([hand, pulley], 5, WEIGHT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
    ]
    return draw(
        pose(hip, lean, hand, leg(hip, (286, 386)), elbow=-1),
        held,
        front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    ) + moving([(350, 230), (410, 230)], not lowered)


WIDE = 188  # so that a hand at the side doesn't reach the post


def low_cable_crossover(lowered):
    """From low pulleys the almost straight arms come up and together in front of
    the chest, where they point at the viewer."""
    x, low = 230, 200
    y = low - TORSO
    arms = (
        front_arms(x, y, (92, 108), -1)
        if lowered
        else [
            [(x + side * dx, y + dy) for dx, dy in ((SHOULDERS, 0), (42, 36), (13, 22))]
            for side in (-1, 1)
        ]
    )
    held = two_towers([hand for *_, hand in arms], 0 if lowered else 60, high=False)
    ways = [
        moving([(x + side * 122, 146), (x + side * 78, 88)], not lowered) for side in (-1, 1)
    ]
    return front((x, low), arms, behind=held.behind, over=held.front) + [
        shape for way in ways for shape in way
    ]


def cable_iron_cross(lowered):
    """From arms level at the sides straight down to the hips."""
    x, low = 230, 200
    y = low - TORSO
    arms = front_arms(x, y, (159, 10) if lowered else (54, 120), -1)
    held = two_towers([hand for *_, hand in arms], 0 if lowered else 60, apart=WIDE)
    shapes = front((x, low), arms, behind=held.behind, over=held.front)
    return smaller([*shapes, *sideways(x, y, not lowered, -62, -28)], 0.86)


def single_arm_cable_crossover(lowered):
    """One hand waits in the middle, the other arm goes out and comes back."""
    x, low = 230, 200
    y = low - TORSO
    middle = front_arms(x, y, (22, 112), 1)
    arms = [middle[0], front_arms(x, y, (150, 30), -1)[1]] if lowered else middle
    hands = [hand for *_, hand in arms]
    waits, moves = (
        two_towers(hands, lifted, apart=WIDE) for lifted in (60, 0 if lowered else 60)
    )
    half = len(waits.behind) // 2
    way = sideways(x, y, not lowered, -62, -30)[2:]
    shapes = front(
        (x, low), arms, behind=[*waits.behind[:half], *moves.behind[half:]], over=waits.front
    )
    return smaller([*shapes, *way], 0.86)


def flat_bench_cable_flyes(lowered):
    """The fly between two low pulleys."""
    x, y = 230, 270
    arms = front_arms(x, y, (150, -6) if lowered else (24, -118), -1)
    held = two_towers([hand for *_, hand in arms], 0 if lowered else 60, high=False, apart=203)
    shapes = front_lying(x, y, arms, held.front)
    ways = [
        moving(
            [(x + side * (px - x), py) for px, py in swing((x + SHOULDERS, y), 144, 34, 66)],
            not lowered,
        )
        for side in (-1, 1)
    ]
    return [shapes[0], *held.behind, *shapes[1:]] + [shape for way in ways for shape in way]


def one_arm_flat_bench_dumbbell_flye(lowered):
    """One arm opens and closes, the other hand holds the bench."""
    x, y = 230, 288
    shoulder = (x - SHOULDERS, y)
    elbow = at(shoulder, 217, UPPER_ARM)
    rest = [shoulder, elbow, at(elbow, 2, FOREARM)]
    moves = front_arms(x, y, (154, -8) if lowered else (26, -118), -1)[1]
    return front_lying(x, y, [rest, moves], disc(moves[-1]).front) + moving(
        swing((x + SHOULDERS, y), 158, 28, 62), not lowered
    )


# Push-ups and dips


def incline_push_up_close_grip(lowered):
    """Hands together on a bench: the elbows stay at the body."""
    return push_up(
        lowered,
        (62, 363),
        19.5,
        38.3,
        (314, 305),
        -62,
        close=True,
        behind=bench((304, 328), (412, 328), 322, 396),
    ) + up_down(430, lowered, 180)


def single_arm_push_up(lowered):
    """The free hand lies on the back."""
    ankle, up = (62, 363), 20
    hand = (62 + 285 * math.cos(math.radians(up)) - 2, 387)
    shapes = push_up(lowered, ankle, 3, up, hand, -82, close=True)
    slope = 3 if lowered else up
    hip = at(ankle, slope, SHIN + THIGH)
    free = [
        at(at(hip, slope, along), slope + 90, out) for along, out in ((94, 14), (48, 42), (14, 20))
    ]
    return [*shapes, line(free, 28, CARD), line(free, 18, FIGURE)] + up_down(434, lowered, 210)


def push_ups_with_feet_on_an_exercise_ball(lowered):
    return push_up(
        lowered,
        (84, 288),
        -14.2,
        4,
        (347, 386),
        -82,
        behind=[dot((88, 354), 49, SUPPORT)],
        back=44,
    ) + up_down(420, lowered, 160)


def handstand_push_ups(lowered):
    """Upside down, straight, with the heels at a wall: the head comes close to the
    floor beside the hands, the forearms stay upright."""
    hand, wall = (190, 390), 284
    shoulder = (hand[0] + 54, 318) if lowered else (hand[0] + 8, 268.4)
    length = TORSO + THIGH + SHIN - 0.1
    heel = wall - 22
    up = math.degrees(math.acos((heel - shoulder[0]) / length))
    hip, ankle = at(shoulder, up, TORSO), at(shoulder, up, length)
    shapes = draw(
        pose(hip, up + 180, hand, leg(hip, ankle, 112, -1), elbow=-1, neck=-78),
        [line([(wall, -60), (wall, 398)], 12, SUPPORT)],
    )
    return smaller(shapes, 0.8) + up_down(380, lowered, 200)


def ring_dips(lowered):
    """The dip between two hanging rings."""
    hand, lean = (206, 214), 70 if lowered else 80
    shoulder = (hand[0] + 40, hand[1] - 58) if lowered else at(hand, 90, 121.9)
    hip = at(shoulder, lean + 180, TORSO)
    knee = at(hip, -84, THIGH)
    ankle = at(knee, 194, SHIN)
    ring = [at((206, 192), 30 * i, 24) for i in range(13)]
    return draw(
        pose(hip, lean, hand, Leg(knee, ankle, at(ankle, 230, FOOT)), elbow=-1),
        [line([(206, 9), (206, 168)], 8, SUPPORT)],
        front=[line(ring, 14, CARD), line(ring, 8, SUPPORT)],
    ) + up_down(400, lowered, 190)


def weighted_bench_dip(lowered):
    """Hands on one bench, heels on another one, a plate on the thighs."""
    hand = (150, 290)
    shoulder = (178, 232) if lowered else (158, 168.5)
    hip = at(shoulder, 272, TORSO)
    ankle = (336, 296)
    legs = leg(hip, ankle, 80)
    turn = -math.degrees(math.atan2(legs.knee[1] - hip[1], legs.knee[0] - hip[0]))
    lap = at(at(hip, turn, 54), turn + 90, 24)
    plate = [at(lap, turn, along) for along in (-30, 30)]
    return draw(
        pose(hip, 92, hand, legs, elbow=-1),
        [
            *bench((60, 312), (146, 312), 78, 128),
            *bench((318, 320), (420, 320), 336, 402),
        ],
        front=[line(plate, 26, CARD), line(plate, 17, WEIGHT)],
    ) + up_down(270, lowered, 150)


def svend_press(lowered):
    """Plates pressed between the palms, from the chest straight forward."""
    hip = STANDING
    shoulder = at(hip, 88, TORSO)
    hand = (shoulder[0] + 46, shoulder[1] + 26) if lowered else at(shoulder, -6, 120)
    plate = [dot(hand, 35, CARD), dot(hand, 30, WEIGHT)]
    return draw(pose(hip, 88, hand, leg(hip, (178, 386)), elbow=-1), plate) + moving(
        [(280, 200), (346, 200)], not lowered
    )


# Presses over the head


def standing_barbell_press_behind_neck(lowered):
    """From the front, where one sees that the elbows are below the bar and the bar
    runs behind the head."""
    x, low, grip = 200, 200, 94
    reach = math.sqrt(ARM**2 - (grip - SHOULDERS) ** 2)
    hand = (grip, -40 if lowered else -reach)
    y = low - TORSO
    held = barbell_front(x, y + hand[1])
    shapes = front((x, low), front_arms(x, y, hand, -1), behind=held)
    return smaller(shapes, 0.8) + up_down(400, lowered, 180)


def push_press(lowered):
    """The knees give way a little, then the legs help to push the bar up."""
    hip = (176, 226) if lowered else (196, 203.05)
    shoulder = at(hip, 88, TORSO)
    hand = (shoulder[0] + 38, shoulder[1] + 4) if lowered else hang(hip, 88, 88)
    body = pose(hip, 88, hand, leg(hip, (194, 386)), elbow=-1, neck=80)
    return smaller(draw(body, *barbell(hand)), 0.8) + up_down(350, lowered, 200)


def at_the_waist(x, y, side):
    """An arm whose hand lies on the hip."""
    return front_arms(x, y, (44, 84), 1)[(side + 1) // 2]


READY, HIGH = (84, -36), (34, -121.8)


def one_arm(x, y, side, load, ready):
    """The arm of one side with its weight, at the shoulder or above it. A kettlebell
    waits in the crook of the arm, with the elbow at the ribs."""
    if ready and load is bell:
        arm = racked_arm(x, y, side)
        return arm, bell_at_shoulder(arm[-1], side)
    arm = front_arms(x, y, READY if ready else HIGH, -1)[(side + 1) // 2]
    return arm, load(arm[-1], x)


def pressing(lowered, load, hip=(200, 200), other=None, behind=lambda hands: (), **figure):
    """From the front: the right arm presses. The left one does the same, waits at
    the shoulder ("ready") or lies on the hip ("waist")."""
    x, y = hip[0], hip[1] - TORSO
    left, in_left = one_arm(x, y, -1, load, lowered or other == "ready")
    right, in_right = one_arm(x, y, 1, load, lowered)
    if other == "waist":
        left, in_left = at_the_waist(x, y, -1), []
    over = [*in_left, *in_right]
    return front(
        hip, [left, right], behind=behind([left[-1], right[-1]]), over=over, **figure
    )


def whole(hand, _):
    return dumbbell(hand).near


def bell(hand, x):
    """A kettlebell from the front: the ball rests at the outside of the forearm."""
    side = 1 if hand[0] > x else -1
    ball = (hand[0] + side * 27, hand[1] + 14)
    handle = [
        (hand[0] + side * 12, hand[1] - 9),
        (hand[0] - side * 5, hand[1] - 9),
        (hand[0] - side * 5, hand[1] + 7),
        (hand[0] + side * 12, hand[1] + 16),
    ]
    return [
        dot(ball, 26, CARD),
        line(handle, 14, CARD),
        dot(ball, 21, WEIGHT),
        line(handle, 7, WEIGHT),
    ]


def standing_alternating_dumbbell_press(lowered):
    """One arm presses, the other one waits at the shoulder."""
    return smaller(pressing(lowered, whole, other="ready"), 0.8) + up_down(380, lowered, 180)


def dumbbell_one_arm_shoulder_press(lowered):
    return smaller(pressing(lowered, whole, other="waist"), 0.8) + up_down(380, lowered, 180)


def see_saw_press_alternating_side_press(lowered):
    """While one arm goes up, the other one comes down; the trunk bends away from the
    arm that presses."""
    x, up = 230, -1 if lowered else 1

    def arm(side):
        if side == up:
            return lambda shoulder: (at(shoulder, 90, UPPER_ARM), at(shoulder, 90, UPPER_ARM + FOREARM))

        def waiting(shoulder):
            hand = (shoulder[0] + side * 44, shoulder[1] - 30)
            return fold(shoulder, hand, -side), hand

        return waiting

    def held(*hands):
        return [shape for hand in hands for shape in dumbbell(hand).near]

    shapes = bending(x, 200, up * 26, [arm(-1), arm(1)], over=held)
    return (
        smaller(shapes, 0.8)
        + up_down(390, lowered, 180)
        + up_down(70, not lowered, 180)
    )


def two_arm_kettlebell_military_press(lowered):
    return smaller(pressing(lowered, bell), 0.8) + up_down(380, lowered, 180)


def alternating_kettlebell_press(lowered):
    return smaller(pressing(lowered, bell, other="ready"), 0.8) + up_down(380, lowered, 180)


def one_arm_kettlebell_military_press_to_the_side(lowered):
    """The body leans a little away from the weight, the eyes follow it."""
    if lowered:
        shapes = pressing(lowered, bell, other="waist")
    else:
        shapes = bending(
            200,
            200,
            12,
            [
                lambda shoulder: (at(shoulder, -132, UPPER_ARM), at(at(shoulder, -132, UPPER_ARM), -44, FOREARM)),
                lambda shoulder: (at(shoulder, 80, UPPER_ARM), at(shoulder, 80, UPPER_ARM + FOREARM)),
            ],
            over=lambda _, hand: bell(hand, 200),
        )
    return smaller(shapes, 0.8) + up_down(380, lowered, 180)


def one_arm_kettlebell_para_press(lowered):
    """Upright, and the elbow starts out at the side instead of at the ribs."""
    shapes = pressing(lowered, lambda hand, x: bell(hand, x), other="waist")
    return smaller(shapes, 0.8) + up_down(380, lowered, 180)


def nothing(hand, x):
    return []


def from_below(lowered, other=None, **figure):
    """Between two low pulleys; the cables run beside the body."""
    down, up = 0, 60
    held = []

    def behind(hands):
        left, right = (
            two_towers(hands, down if lowered or waits else up, high=False)
            for waits in (other == "ready", False)
        )
        held.extend(left.front)
        half = len(left.behind) // 2
        return [*left.behind[:half], *right.behind[half:]]

    shapes = pressing(lowered, nothing, (230, 200), other, behind, **figure)
    return [*shapes, *held]


def cable_shoulder_press(lowered):
    return smaller(from_below(lowered), 0.8) + up_down(424, lowered, 180)


def alternating_cable_shoulder_press(lowered):
    return smaller(from_below(lowered, "ready"), 0.8) + up_down(424, lowered, 180)


# Raises


def raising(lowered, load, high=3, hip=STANDING):
    """The straight arms go from the thighs to the front."""
    lean, shoulder = 88, at(hip, 88, TORSO)
    turn = -80 if lowered else high
    hand = at(shoulder, turn, 121.4)
    held = load(hand, turn)
    return draw(
        pose(hip, lean, hand, leg(hip, (hip[0] - 2, 386)), elbow=-1),
        *held,
    ), shoulder


def front_plate_raise(lowered):
    """Hands at both sides of the plate, which is seen from its edge."""

    def load(hand, _):
        rim = (hand[0] + (15 if lowered else 0), hand[1])
        edge = [at(rim, side - (0 if lowered else 14), 38) for side in (90, 270)]
        return [], [line(edge, 24, CARD), line(edge, 15, WEIGHT)], []

    shapes, shoulder = raising(lowered, load)
    return shapes + moving(swing(shoulder, 166, -56, -18), not lowered)


def single_dumbbell_raise(lowered):
    """Both hands hold one end of the dumbbell, which points away from them."""

    def load(hand, turn):
        return [], dumbbell(at(hand, turn, 24), turn, 1.3).near, []

    shapes, shoulder = raising(lowered, load, 8)
    return shapes + moving(swing(shoulder, 172, -52, -16), not lowered)


def front_cable_raise(lowered):
    """With the back to a low pulley, one arm goes up to the front."""

    def load(hand, _):
        pulley, post, lifted = (100, 380), 62, 0 if lowered else 60
        return (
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

    shapes, shoulder = raising(lowered, load)
    return shapes + moving(swing(shoulder, 152, -58, -14), not lowered)


def to_over_the_head(lowered, load):
    shapes, shoulder = raising(lowered, load, 88, (190, 203.05))
    shapes = [*shapes, *moving(swing(shoulder, 160, -48, 44), not lowered)]
    return smaller(shapes, 0.8)


def standing_dumbbell_straight_arm_front_delt_raise_above_head(lowered):
    """The straight arms go in a half circle from the thighs to over the head."""
    return to_over_the_head(lowered, lambda hand, _: small_disc(hand))


def standing_front_barbell_raise_over_head(lowered):
    return to_over_the_head(lowered, lambda hand, _: barbell(hand, 36))


def front_incline_dumbbell_raise(lowered):
    """Leaning back on a bench, straight arms from the thighs up to the front."""
    hip, lean = (206, 306), 130
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -14 if lowered else 48, 121.4)
    low = at(hip, lean + 90, 33)
    return draw(
        pose(hip, lean, hand, leg(hip, (306, 386)), elbow=-1),
        [
            *bench(at(low, lean, -4), at(low, lean, 158), 120),
            *bench((186, 338), (236, 338), 214),
        ],
        front=small_disc(hand).front,
    ) + moving(swing(shoulder, 158, 0, 38), not lowered)


def one_arm_side_laterals(lowered):
    """The other hand holds on to something steady."""
    x, low, post = 220, 200, 76
    y = low - TORSO
    left = front_arms(x, y, (110, 60), -1)[0]
    right = front_arms(x, y, (50, 120) if lowered else (158, 6), -1)[1]
    hold = [
        line([(post, 100), (post, 398)], 10, SUPPORT),
        line([(post - 28, 399), (post + 28, 399)], 10, SUPPORT),
        line([left[-1], (post, left[-1][1])], 8, SUPPORT),
    ]
    return front(
        (x, low), [left, right], behind=hold, over=small_disc(right[-1]).front
    ) + moving(swing((x + SHOULDERS, y), 122, -68, -28), not lowered)


def seated_bent_over_rear_delt_raise(lowered):
    """Sitting at the end of a bench and leaning forward."""
    x, low = 230, 281
    y = low - BENT_TORSO
    arms = front_arms(x, y, (62, 118) if lowered else (156, 14), -1)
    shapes = front_bent((x, low), arms, [s for *_, hand in arms for s in small_disc(hand).front])
    return [
        shapes[0],
        *stool(x),
        *front_limbs(sitting_legs(x, low), 24),
        *shapes[5:],
    ] + sideways(x, y, lowered, -56, -24)


def face_down(lowered, arms, held):
    """Seen from the head, lying face down on a bench that is high enough for the
    arms to hang."""
    x, y = 230, 232
    shapes = front_lying(x, y, arms, held)
    return [shapes[0], *shapes[5:]]


def lying_rear_delt_raise(lowered):
    arms = front_arms(230, 232, (60, 119) if lowered else (156, 10), -1)
    held = [shape for *_, hand in arms for shape in small_disc(hand).front]
    return face_down(lowered, arms, held) + sideways(230, 232, lowered, -52, -22)


def lying_one_arm_lateral_raise(lowered):
    """The free hand holds the leg of the bench."""
    right = front_arms(230, 232, (60, 119) if lowered else (156, 10), -1)[1]
    left = front_arms(230, 232, (22, 98), 1)[0]
    return face_down(lowered, [left, right], small_disc(right[-1]).front) + sideways(
        230, 232, lowered, -52, -22
    )[2:]


def cable_rear_delt_fly(lowered):
    """Between two high pulleys: each hand holds the cable of the other side."""
    x, low = 230, 200
    y = low - TORSO
    arms = (
        [
            [(x + side * dx, y + dy) for dx, dy in ((SHOULDERS, 0), (26, 26), (-20, 8))]
            for side in (-1, 1)
        ]
        if lowered
        else front_arms(x, y, (157, 14), -1)
    )
    held = two_towers([hand for *_, hand in arms[::-1]], 0 if lowered else 60, apart=WIDE)
    ways = [
        moving([(x + side * 84, 190), (x + side * 146, 190)], not lowered) for side in (-1, 1)
    ]
    cables = [held.behind[2], held.behind[2 + len(held.behind) // 2]]
    rest = [shape for shape in held.behind if shape not in cables]
    over = held.front
    if lowered:  # the cables end in front of the body
        over = [*cables, *over]
    else:
        rest += cables
    shapes = front((x, low), arms, behind=rest, over=over)
    return smaller([*shapes, *(shape for way in ways for shape in way)], 0.86)


def bent_over_low_pulley_side_lateral(lowered):
    """Bent forward beside a low pulley; the cable runs below the chest, the other
    hand is on the knee."""
    hip = x, low = 220, 200
    y = low - BENT_TORSO
    left = front_arms(x, y, (-6, 112) if lowered else (156, 14), 1 if lowered else -1)[0]
    right = front_arms(x, y, (44, 112), -1)[1]
    held = low_tower(left[-1], 0 if lowered else 60, (330, 380), 380)
    cable = held.behind[2]
    tower = [shape for shape in held.behind if shape is not cable]
    shapes = front_bent(hip, [left, right], held.front)
    return [shapes[0], *tower, *shapes[1:5], cable, *shapes[5:]] + moving(
        [(2 * x - px, py) for px, py in swing((x + SHOULDERS, y), 122, -62, -28)], not lowered
    )


def dumbbell_one_arm_upright_row(lowered):
    """One dumbbell rises close to the body, the elbow leads."""
    x, low = 200, 200
    y = low - TORSO
    right = front_arms(x, y, (30, 121) if lowered else (26, 42), -1 if lowered else 1)[1]
    return front(
        (x, low), [at_the_waist(x, y, -1), right], over=dumbbell(right[-1], size=0.95).near
    ) + up_down(400, lowered, 170)


# Bands


def bands(x, hands, feet=22):
    """One stands on the band and holds both ends."""
    lines = [[(x + side * feet, 392), hand] for side, hand in zip((-1, 1), hands)]
    grips = [
        line([(x - 13, y), (x + 13, y)], width, ink)
        for x, y in hands
        for width, ink in ((18, CARD), (10, WEIGHT))
    ]
    return [
        *(line(points, width, ink) for points in lines for width, ink in ((13, CARD), (5, WEIGHT))),
        *grips,
    ]


def with_band(arms, x=200, low=200):
    return front((x, low), arms, near=bands(x, [hand for *_, hand in arms]))


def lateral_raise_with_bands(lowered):
    x, y = 230, 98
    arms = front_arms(x, y, (56, 119) if lowered else (158, 6), -1)
    return with_band(arms, x) + sideways(x, y, lowered)


def upright_row_with_bands(lowered):
    arms = front_arms(200, 98, (38, 121) if lowered else (36, 42), -1 if lowered else 1)
    return with_band(arms) + up_down(400, lowered, 170)


def shoulder_press_with_bands(lowered):
    arms = front_arms(200, 98, READY if lowered else HIGH, -1)
    return smaller(with_band(arms), 0.8) + up_down(380, lowered, 180)


def band_pull_apart(lowered):
    """The band is held in front of the chest and pulled out to the sides."""
    x, y = 230, 98
    close = (SHOULDERS, 0), (46, 20), (40, 14)  # the arms point at the viewer
    arms = (
        [[(x + side * dx, y + dy) for dx, dy in close] for side in (-1, 1)]
        if lowered
        else front_arms(x, y, (159, 10), -1)
    )
    (*_, left), (*_, right) = arms
    band = [line([left, right], width, ink) for width, ink in ((14, CARD), (7, WEIGHT))]
    band += [dot(hand, 11, FIGURE) for hand in (left, right)]
    ways = [
        moving([(x + side * 80, 180), (x + side * 142, 180)], not lowered) for side in (-1, 1)
    ]
    return front((x, 200), arms, over=band) + [shape for way in ways for shape in way]


# Triceps


def back_to_forehead(lowered, load):
    """Lying on a flat bench, the upper arms stay upright."""
    hip = (284, 288)
    elbow = at(at(hip, 180, TORSO), 93, UPPER_ARM)
    turn = 188 if lowered else 91
    hand = at(elbow, turn, FOREARM)
    held = load(hand, turn)
    return draw(
        pose(hip, 180, hand, leg(hip, (372, 386)), elbow=-1),
        [*bench((116, 320), (300, 320), 150, 280), *held.behind],
        held.near,
        held.front,
    ), moving(swing(elbow, 96, 112, 166)[::-1], not lowered)


def dumbbell_tricep_extension_pronated_grip(lowered):
    """Palms to the feet, so the dumbbell is seen from its end."""
    shapes, way = back_to_forehead(lowered, lambda hand, _: small_disc(hand))
    return shapes + way


def one_arm_pronated_dumbbell_triceps_extension(lowered):
    """The free hand holds the upper arm that works."""
    shapes, way = back_to_forehead(lowered, lambda hand, _: small_disc(hand))
    shoulder, hand = (182, 288), (182, 246)
    free = [shoulder, fold(shoulder, hand, -1), hand]
    return [*shapes, line(free, 26, CARD), line(free, 16, FIGURE)] + way


def cable_behind(hand, lifted, roped, turn):
    """From a low pulley behind the head."""
    post, pulley = 40, (76, 366)
    held = Load(
        [
            line([(post, 150), (post, 400)], 10, SUPPORT),
            line([(post, pulley[1]), pulley], 10, SUPPORT),
            line([hand, pulley], 5, WEIGHT),
            dot(pulley, 12, SUPPORT),
            dot(pulley, 5, CARD),
            *(bar(post - 26, 330 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
        ],
        [],
        [dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    )
    return rope(held, hand, turn) if roped else held


def cable_lying_triceps_extension(lowered, roped=False):
    shapes, way = back_to_forehead(
        lowered, lambda hand, turn: cable_behind(hand, 0 if lowered else 60, roped, turn)
    )
    return shapes + way


def low_cable_triceps_extension(lowered):
    """The same with a rope."""
    return cable_lying_triceps_extension(lowered, roped=True)


def on_slope(lowered, load):
    def reach(shoulder):
        return at(at(shoulder, 96, UPPER_ARM), 192 if lowered else 92, FOREARM)

    shapes = decline_barbell_bench_press(lowered, load, reach=reach)[:-2]
    elbow = at((246 - 97.5, 236.2), 96, UPPER_ARM)
    return shapes + moving(swing(elbow, 96, 108, 160)[::-1], not lowered)


def decline_ez_bar_triceps_extension(lowered):
    """Head low: the upper arms stay, the bar comes behind the forehead."""
    return on_slope(lowered, lambda at: barbell(at, 30))


def decline_dumbbell_triceps_extension(lowered):
    turn = 192 if lowered else 92
    return on_slope(lowered, lambda at: dumbbell(at, turn + 90, 0.95))


def incline_barbell_triceps_extension(lowered):
    """Leaning back, the elbows stay up beside the head."""
    hip, lean = (216, 306), 125
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, 100, UPPER_ARM)
    hand = at(elbow, 206 if lowered else 98, FOREARM)
    held = barbell(hand, 30)
    low = at(hip, lean + 90, 33)
    return draw(
        pose(hip, lean, hand, leg(hip, (316, 386)), elbow=-1, neck=116),
        [
            *bench(at(low, lean, -4), at(low, lean, 116), 142),
            *bench((196, 338), (246, 338), 224),
            *held.behind,
        ],
        front=held.front,
    ) + up_down(360, lowered, 190)


def akimbo(shoulder):
    """The far hand on the hip: only its elbow shows behind the body."""
    elbow = at(shoulder, -128, 56)
    return line([shoulder, elbow, (shoulder[0] - 4, shoulder[1] + 92)], 18, FIGURE)


def overhead_extension(lowered, load, free=False):
    hip = (202, 203.05)
    shoulder = at(hip, 88, TORSO)
    elbow = at(shoulder, 88, UPPER_ARM)
    hand = at(elbow, 210 if lowered else 90, FOREARM)
    held = load(hand)
    body = pose(hip, 88, hand, leg(hip, (200, 386)), elbow=-1, neck=70)
    behind = [akimbo(shoulder)] if free else []
    return smaller(draw(body, [*behind, *held.behind], held.near, held.front), 0.8) + up_down(
        350, lowered, 160
    )


def standing_overhead_barbell_triceps_extension(lowered):
    """The bar goes behind the head, the elbows stay up."""
    return overhead_extension(lowered, lambda at: barbell(at, 34))


def standing_one_arm_dumbbell_triceps_extension(lowered):
    """One arm works, the other hand is on the hip."""
    return overhead_extension(lowered, small_disc, free=True)


def cable_one_arm_tricep_extension(lowered):
    shapes = triceps_pushdown(lowered)
    return [shapes[0], akimbo(at((180, 203.05), 84, TORSO)), *shapes[1:]]


def seated_bent_over_two_arm_dumbbell_triceps_extension(lowered, one=False):
    """The kickback, sitting at the end of a bench. With `one` arm the other hand lies on
    the knee."""
    hip, lean = (150, 292), 24
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, 184, UPPER_ARM)
    turn = 274 if lowered else 188
    hand = at(elbow, turn, FOREARM)
    body = pose(hip, lean, hand, leg(hip, (246, 386)), elbow=-1, neck=32, hollow=True)
    held = dumbbell(hand, turn + 90, 0.9).near
    other = free_arm(shoulder, (244, 296), -1) if one else []
    return draw(body, bench((88, 323), (186, 323), 104, 170), other, held) + moving(
        swing(elbow, 96, 214, 172), not lowered
    )


def seated_bent_over_one_arm_dumbbell_triceps_extension(lowered):
    return seated_bent_over_two_arm_dumbbell_triceps_extension(lowered, one=True)


MOVEMENTS = drawn(
    smith_machine_close_grip_bench_press,
    neck_press,
    one_arm_dumbbell_bench_press,
    bench_press_powerlifting,
    floor_press,
    dumbbell_floor_press,
    one_arm_kettlebell_floor_press,
    close_grip_dumbbell_press,
    bent_arm_dumbbell_pullover,
    bent_arm_barbell_pullover,
    leverage_decline_chest_press,
    cable_chest_press,
    low_cable_crossover,
    cable_iron_cross,
    single_arm_cable_crossover,
    flat_bench_cable_flyes,
    one_arm_flat_bench_dumbbell_flye,
    incline_push_up_close_grip,
    single_arm_push_up,
    push_ups_with_feet_on_an_exercise_ball,
    handstand_push_ups,
    ring_dips,
    weighted_bench_dip,
    svend_press,
    standing_barbell_press_behind_neck,
    push_press,
    standing_alternating_dumbbell_press,
    dumbbell_one_arm_shoulder_press,
    see_saw_press_alternating_side_press,
    two_arm_kettlebell_military_press,
    alternating_kettlebell_press,
    one_arm_kettlebell_military_press_to_the_side,
    one_arm_kettlebell_para_press,
    cable_shoulder_press,
    alternating_cable_shoulder_press,
    front_plate_raise,
    single_dumbbell_raise,
    front_cable_raise,
    standing_dumbbell_straight_arm_front_delt_raise_above_head,
    standing_front_barbell_raise_over_head,
    front_incline_dumbbell_raise,
    one_arm_side_laterals,
    seated_bent_over_rear_delt_raise,
    lying_rear_delt_raise,
    lying_one_arm_lateral_raise,
    cable_rear_delt_fly,
    bent_over_low_pulley_side_lateral,
    dumbbell_one_arm_upright_row,
    lateral_raise_with_bands,
    upright_row_with_bands,
    shoulder_press_with_bands,
    band_pull_apart,
    dumbbell_tricep_extension_pronated_grip,
    one_arm_pronated_dumbbell_triceps_extension,
    cable_lying_triceps_extension,
    low_cable_triceps_extension,
    decline_ez_bar_triceps_extension,
    decline_dumbbell_triceps_extension,
    incline_barbell_triceps_extension,
    standing_overhead_barbell_triceps_extension,
    standing_one_arm_dumbbell_triceps_extension,
    cable_one_arm_tricep_extension,
    seated_bent_over_two_arm_dumbbell_triceps_extension,
    seated_bent_over_one_arm_dumbbell_triceps_extension,
)
