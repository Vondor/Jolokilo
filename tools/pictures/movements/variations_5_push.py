# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fifth round for chest, shoulders and triceps."""

import math

from ..extras import ARM, View
from ..parts import (
    BENT_TORSO,
    CARD,
    FIGURE,
    FLOOR,
    FOOT,
    FOREARM,
    NECK,
    SHIN,
    SHOULDERS,
    SUPPORT,
    THIGH,
    TORSO,
    UPPER_ARM,
    WEIGHT,
    Leg,
    at,
    bar,
    barbell,
    bench,
    between,
    clock,
    curve,
    dot,
    draw,
    drawn,
    dumbbell,
    front,
    front_arms,
    front_bent,
    front_legs,
    front_limbs,
    joint,
    kneeling,
    leg,
    line,
    moving,
    pose,
    sitting_legs,
    smaller,
    swing,
    two_towers,
    up_down,
)
from ..space import (
    Trunk,
    add,
    disc_at,
    figure,
    flat,
    handle_at,
    on_floor,
    straight,
    straight_leg,
    times,
    unit,
)
from .batch_3 import sideways
from .variations_2_push import stool
from .variations_3_push import bell
from .variations_5_legs import grey
from .variations_5_pull import shoulder_blades
from .variations_push import decline_barbell_bench_press, rail_beyond, small_disc

# Chest


def incline_cable_chest_press(lowered):
    """Sitting on a slanted seat with the back to two low pulleys: from the chest
    straight forward."""
    hip, lean = (202, 292), 114
    shoulder = at(hip, lean, TORSO)
    if lowered:
        elbow = at(shoulder, -128, UPPER_ARM)
        hand = at(elbow, 24, FOREARM)
    else:
        hand = at(shoulder, 14, ARM)
    post_, pulley = 60, (92, 262)
    lifted = 0 if lowered else 60
    tower = [
        line([(post_, 110), (post_, 400)], 10, SUPPORT),
        line([(post_, pulley[1]), pulley], 10, SUPPORT),
        line([hand, pulley], 5, WEIGHT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
        *(bar(post_ - 26, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
    ]
    low = at(hip, lean + 90, 33)
    return draw(
        pose(hip, lean, hand, leg(hip, (296, 386)), elbow=-1),
        [
            *tower,
            *bench(at(low, lean, -4), at(low, lean, 116), 128),
            *bench((184, 324), (254, 324), 226),
        ],
        front=handle_at(hand),
    ) + moving(
        [at((at(shoulder, 14, 40)[0], shoulder[1] - 70), 14, along) for along in (60, 124)],
        not lowered,
    )


def floor_press_with(lowered, legs, reach=0):
    hip = (250, 379)
    shoulder = at(hip, 180, TORSO)
    if lowered:
        hand = at(at(shoulder, -4, UPPER_ARM), 90, FOREARM)
    else:
        hand = (shoulder[0] + 4, shoulder[1] - math.sqrt(ARM**2 - 16))
    return draw(
        pose(hip, 180, hand, *legs(hip), elbow=-1, neck=176), front=bell(hand, reach)
    ) + up_down(410, lowered, 230)


def flat_leg(hip, lift=0):
    knee = at(hip, lift, THIGH)
    ankle = at(knee, -lift * 0.2, SHIN)
    return Leg(knee, ankle, at(ankle, 74, FOOT))


def leg_over_floor_press(lowered):
    """The straight leg of the working side lies across the other one."""
    return floor_press_with(lowered, lambda hip: (flat_leg(hip), flat_leg(hip, 13)))


def extended_range_one_arm_kettlebell_floor_press(lowered):
    """One leg is straight, the bent one of the working side crosses over it."""
    return floor_press_with(lowered, lambda hip: (flat_leg(hip), leg(hip, (352, 366), 0)))


def push_up_to_side_plank(lowered):
    """From the push-up the body turns to the side until one arm points up."""
    view = View(236, 330, 12, 16)
    slope = 18
    hip = (0, 0, 88)
    if lowered:
        body = Trunk(hip, slope)
        hands = [(96, s * 46, 10) for s in (-1, 1)]
        feet = [add(hip, (-174, s * 14, -56)) for s in (-1, 1)]
        toes = ((0, 0, -1), (0, 0, -1))
    else:
        body = Trunk(hip, slope, roll=90)
        high = max((-1, 1), key=lambda s: body.shoulder(s)[2])
        low = body.shoulder(-high)
        hands = [None, None]
        hands[(high + 1) // 2] = straight(0, 0, 1)
        hands[(1 - high) // 2] = (low[0] + 4, low[1], 10)
        feet = [add(hip, (-174, 0, -56 + (10 if s == high else -14))) for s in (-1, 1)]
        toes = ((0, -1, 0), (0, -1, 0))
    shapes = figure(
        view,
        body,
        hands,
        feet,
        ((-1, -0.4, 0.4), (-1, 0.4, 0.4)),
        ((0, 0, -1), (0, 0, -1)),
        toes,
    )
    shapes = on_floor(smaller(shapes, 0.92), view, (-215, 165), (-95, 95), 0.92)
    return shapes + moving(swing((250, 250), 150, 20, 60), not lowered)


def around_the_worlds(lowered):
    """Seen from above, lying on a bench: straight arms go level in a wide half circle
    from the thighs to above the head."""
    view = View(214, 214, 4, 70)
    body = Trunk((40, 0, 0), 180)
    angle = 16 if lowered else 156
    hands = [
        straight(math.cos(math.radians(angle)), s * math.sin(math.radians(angle)), 0)
        for s in (-1, 1)
    ]
    top = [(60, 30, -26), (60, -30, -26), (-122, -30, -26), (-122, 30, -26)]
    things = [((0, 0, -300), flat(view, top))]
    shapes = figure(
        view,
        body,
        hands,
        [(140, s * 48, -80) for s in (-1, 1)],
        knees=((1, 0, 0.6), (1, 0, 0.6)),
        held=lambda side, hand: disc_at(hand, 18),
        things=things,
    )
    shoulders = [view(body.shoulder(s)) for s in (-1, 1)]
    ways = [
        swing(shoulders[0], 134, -60, -122),
        swing(shoulders[1], 134, 60, 122),
    ]
    shapes = on_floor(shapes, view, (-190, 215), (-150, 150), up=-94)
    return shapes + [s for way in ways for s in moving(way, not lowered)]


def isometric_chest_squeezes(_):
    """Held: the palms press against each other in front of the chest."""
    x, y = 214, 98
    arms = [
        [(x + side * SHOULDERS, y), (x + side * 66, y + 40), (x + side * 9, y + 36)]
        for side in (-1, 1)
    ]
    shapes = front((x, 200), arms)
    ways = [moving([(x + side * 142, 134), (x + side * 90, 134)], True) for side in (-1, 1)]
    return shapes + [shape for way in ways for shape in way] + clock((372, 270))


# Standing, half from the front


OUTWARD = (-1, -1, -0.2), (-1, 1, -0.2)


def standing(view, hands, held, things=()):
    """Straight legs, the feet a little apart."""
    body = Trunk((0, 0, 201), 90)
    return figure(
        view,
        body,
        hands,
        [straight_leg(0, s * 0.06, -1) for s in (-1, 1)],
        OUTWARD,
        held=held,
        things=things,
    )


HALF_FRONT = View(204, 380, 50, 12)


def post_at(view, place):
    """A post with a hook for the bands."""
    x, y = view(place)
    low = view((*place[:2], 0))[1]
    return [
        line([(x, 58), (x, low)], 10, SUPPORT),
        line([(x - 24, low), (x + 24, low)], 10, SUPPORT),
        dot((x, y), 9, WEIGHT),
    ]


def with_bands(lowered, open_first, post_place):
    """Straight arms at shoulder height, from the sides to the front or back."""
    view = HALF_FRONT
    body = Trunk((0, 0, 201), 90)
    wide = lowered == open_first
    points = []
    hands = []
    for s in (-1, 1):
        way = (0.12, s, -0.02) if wide else (1, -s * 0.16, -0.04)
        hands.append(straight(*way))
        points.append(add(body.shoulder(s), times(unit(way), ARM)))
    pulled = view(post_place)
    bands = [line([pulled, view(point)], 6, WEIGHT) for point in points]
    things = [
        ((-900, 0, 0), post_at(view, post_place)),
        *(((-400, 0, 0) if post_place[0] < 0 else (900, 0, 0), [band]) for band in bands),
    ]
    shapes = standing(view, hands, lambda s, hand: handle_at(hand), things=things)
    ahead = (-210, 90) if post_place[0] < 0 else (-70, 230)
    return on_floor(shapes, view, ahead, (-50, 80))


def cross_over_with_bands(lowered):
    """With the back to a post: the straight arms come from the sides to the front."""
    return with_bands(lowered, True, (-190, 0, 262)) + moving(
        [(330, 60), (390, 84)], lowered
    )


def back_flyes_with_bands(lowered):
    """Facing the post: the straight arms go from the front out to the sides."""
    return with_bands(lowered, False, (200, 0, 262)) + moving(
        [(120, 330), (66, 300)], not lowered
    )


def sled_reverse_flye(lowered):
    """Facing a loaded sled, a rope to each hand: the straight arms go from the waist
    up and out to the sides."""
    view = View(150, 366, 34, 14)
    body = Trunk((0, 0, 196), 84)
    hands = []
    points = []
    for s in (-1, 1):
        way = (0.75, -s * 0.12, -0.72) if lowered else (0.18, s, 0.06)
        hands.append(straight(*way))
        points.append(add(body.shoulder(s), times(unit(way), ARM)))
    near = 0 if lowered else -26
    front_ = 210 + near
    corners = [(front_ + a, side, 14) for a, side in ((0, 26), (84, 26), (84, -26), (0, -26))]
    hook = view((front_, 0, 16))
    x, y = view((front_ + 45, 0, 14))
    things = [
        ((-900, 0, 0), [
            *flat(view, corners, WEIGHT, 8),
            line([(x, y), (x, y - 60)], 8, WEIGHT),
            *(bar(x - 30, y - 20 - 17 * i, 60, 14, 3, WEIGHT) for i in range(3)),
        ]),
        *(((900, 0, 0), [line([hook, view(point)], 5, WEIGHT)]) for point in points),
    ]
    shapes = figure(
        view,
        body,
        hands,
        [(6, s * 26, 16) for s in (-1, 1)],
        ((-1, -1, -0.2), (-1, 1, -0.2)),
        held=lambda s, hand: handle_at(hand),
        things=things,
    )
    shapes = on_floor(shapes, view, (-70, 314), (-70, 70))
    return shapes + moving([(330, 200), (330, 140)], not lowered)


def raised(way_right, way_left, upright=False):
    view = View(212, 386, 26 if upright else 54, 12)

    def held(side, hand):
        return dumbbell(hand, 90, 0.8).near if upright else disc_at(hand, 19)

    shapes = standing(view, [straight(*way_right), straight(*way_left)], held)
    return on_floor(shapes, view, (-70, 90), (-90, 90))


FORWARD = [(1, s * 0.04, -0.02) for s in (-1, 1)]
SIDEWAYS = [(0.1, s, -0.04) for s in (-1, 1)]
SCAPTION = [(0.86, s * 0.5, -0.02) for s in (-1, 1)]


def alternating_deltoid_raise(lowered):
    """From the thighs one time straight to the front, the next time to the sides."""
    shapes = raised(*(FORWARD if lowered else SIDEWAYS))
    if lowered:
        return shapes + moving([(352, 330), (352, 264)], True)
    return shapes + moving([(352, 330), (352, 264)], True) + moving([(84, 330), (84, 264)], True)


def side_laterals_to_front_raise(lowered):
    """The weights stay at shoulder height: from the front out to the sides, or back
    to the front."""
    shapes = raised(*(FORWARD if lowered else SIDEWAYS))
    return shapes + moving([(296, 262), (356, 226)], not lowered) + moving(
        [(140, 290), (80, 262)], not lowered
    )


def dumbbell_scaption(lowered):
    """The thumbs point up; the straight arms rise half to the front and half to the
    side."""
    hanging = [(0.16, s * 0.16, -1) for s in (-1, 1)]
    shapes = raised(*(hanging if lowered else SCAPTION), upright=True)
    return shapes + moving([(390, 270), (390, 204)], not lowered)


# Shoulders


def dumbbell_raise(lowered):
    """The elbows lead: they end higher than the hands, beside the body."""
    x, y = 220, 98
    if lowered:
        arms = front_arms(x, y, (54, 120), -1)
    else:
        way = (SHOULDERS, 0), (SHOULDERS + 60, -14), (SHOULDERS + 48, 44.5)
        arms = [[(x + side * dx, y + dy) for dx, dy in way] for side in (-1, 1)]
    held = [shape for *_, hand in arms for shape in dumbbell(hand, 0, 0.86).near]
    return front((x, 200), arms, over=held) + up_down(410, lowered, 200)


def cuban_press(lowered):
    """The upper arms are level and the forearms hang; they turn up, and then the
    arms push the weights over the head."""
    x, y = 220, 98
    if lowered:
        way = (SHOULDERS, 0), (SHOULDERS + 62, 0), (SHOULDERS + 62, 60)
        arms = [[(x + side * dx, y + dy) for dx, dy in way] for side in (-1, 1)]
    else:
        arms = front_arms(x, y, (52, -120), -1)
    held = [shape for *_, hand in arms for shape in dumbbell(hand, 0, 0.86).near]
    shapes = smaller(front((x, 200), arms, over=held), 0.8)
    ways = [
        [(2 * 222 - px, py) if s < 0 else (px, py) for px, py in swing((298, 166), 74, -50, 40)]
        for s in (-1, 1)
    ]
    if lowered:
        return shapes + [shape for way in ways for shape in moving(way, True)]
    return shapes + up_down(380, False, 160)


def kettlebell_halo(lowered):
    """The weight stands upside down in the hands: from the chest it goes around the
    head, close to it."""
    hip = (204, 203.05)
    head = at(at(hip, 88, TORSO), 88, NECK)
    shoulder = at(hip, 88, TORSO)
    if lowered:
        hand = (shoulder[0] + 46, shoulder[1] + 16)
        body = pose(hip, 88, hand, leg(hip, (206, 386)), elbow=-1)
        ball = (hand[0] + 2, hand[1] - 36)
    else:
        hand = (head[0] - 40, head[1] + 26)
        body = pose(hip, 88, hand, leg(hip, (206, 386)), elbow=-1)
        body = body._replace(elbow=(shoulder[0] + 20, shoulder[1] - 52))
        ball = (hand[0] - 8, hand[1] + 34)
    shapes = smaller(draw(body, front=upside(hand, ball)), 0.84)
    return shapes + round_the_head(head, lowered)


def upside(hand, ball):
    turn = -math.degrees(math.atan2(ball[1] - hand[1], ball[0] - hand[0]))
    handle = [
        at(at(hand, turn, along), turn + 90, out)
        for along, out in ((20, -12), (0, -13), (0, 13), (20, 12))
    ]
    return [
        line(handle, 17, CARD),
        dot(ball, 28, CARD),
        line(handle, 7, WEIGHT),
        dot(ball, 23, WEIGHT),
    ]


def round_the_head(head, forward):
    """A flat ring around the head, seen a little from above."""
    x, y = 230 + (head[0] - 230) * 0.84, 404 + (head[1] - 404) * 0.84
    ring = [
        (x + 84 * math.cos(math.radians(a)), y - 34 - 22 * math.sin(math.radians(a)))
        for a in range(-20, 201, 20)
    ]
    return moving(ring, forward)


def kettlebell_halo_with_overhead_extension(lowered):
    """Around the head until the weight is behind it, then the elbows push it straight
    up."""
    hip = (204, 203.05)
    shoulder = at(hip, 88, TORSO)
    head = at(shoulder, 88, NECK)
    elbow = at(shoulder, 84, UPPER_ARM)
    hand = at(elbow, 212 if lowered else 90, FOREARM)
    ball = at(hand, 240 if lowered else 90, 34)
    body = pose(hip, 88, hand, leg(hip, (206, 386)), elbow=-1)._replace(elbow=elbow)
    shapes = smaller(draw(body, front=upside(hand, ball)), 0.8)
    if lowered:
        x, y = 230 + (head[0] - 230) * 0.8, 404 + (head[1] - 404) * 0.8
        ring = [
            (x + 80 * math.cos(math.radians(a)), y + 74 + 18 * math.sin(math.radians(a)))
            for a in range(20, 161, 20)
        ]
        return shapes + moving(ring, True)
    return shapes + up_down(330, False, 130)


def kettlebell_pirate_ships(lowered):
    """A wide stance: straight arms swing the weight from the height of the head on one
    side through below to the other side."""
    x, low = 230, 204
    side = 1 if lowered else -1
    y = low - TORSO
    hand = (x + side * 128, y - 42)
    arms = []
    for end in (-1, 1):
        shoulder = (x + end * 30 + side * 8, y)
        goal = hand
        if math.dist(shoulder, goal) > ARM:
            goal = hand if end == side else hand
        elbow = between(shoulder, goal, 0.51)
        arms.append([shoulder, elbow, goal])
    turn = -math.degrees(math.atan2(hand[1] - y, hand[0] - x))
    ball = at(hand, turn, 34)
    shapes = front((x, low), arms, feet=60, over=[*upside(hand, ball), dot(hand, 11, FIGURE)])
    way = [at((230, 210), turn, 150) for turn in range(-15, -166, -10)]
    return smaller(shapes, 0.88) + moving(way, not lowered)


def front_on_a_bench(lowered, chest):
    """Bent forward, seen from the front: the forehead or the chest rests on the end
    of a raised bench."""
    hip = x, low = 230, 200
    y = low - BENT_TORSO
    arms = front_arms(x, y, (44, 121) if lowered else (156, 14), -1)
    held = [shape for *_, hand in arms for shape in small_disc(hand).front]
    shapes = front_bent(hip, arms, held)
    top = y + (14 if chest else 32)
    pad_ = [
        line([(x, top + 40), (x, 398)], 10, SUPPORT),
        line([(x - 34, 399), (x + 34, 399)], 10, SUPPORT),
        line([(x - 14, top + 10), (x + 14, top + 10), (x + 14, 330), (x - 14, 330),
              (x - 14, top + 10)], 34, CARD),
        ("polygon", SUPPORT, [(x - 14, top + 10), (x + 14, top + 10), (x + 14, 330),
                              (x - 14, 330)], 0),
        line([(x - 14, top + 10), (x + 14, top + 10), (x + 14, 330), (x - 14, 330),
              (x - 14, top + 10)], 24, SUPPORT),
    ]
    count = 1 + len(front_limbs(front_legs(x, low, 30), 24)) + 1
    if chest:
        shapes = [*shapes[:count], *pad_, *shapes[count:]]
    else:
        head = next(i for i, shape in enumerate(shapes) if shape[0] == "dot")
        shapes = [*shapes[:head], *pad_, *shapes[head:]]
    return shapes + sideways(x, y, lowered)


def bent_over_dumbbell_rear_delt_raise_with_head_on_bench(lowered):
    return front_on_a_bench(lowered, False)


def reverse_flyes_with_external_rotation(lowered):
    """The chest on a slanted bench: the arms open to the sides, the palms turn to the
    front on the way."""
    x, low = 230, 202
    y = low - 92
    arms = front_arms(x, y, (44, 121) if lowered else (156, 14), -1)
    held = [
        shape
        for *_, hand in arms
        for shape in dumbbell(hand, 0 if lowered else 90, 0.86).near
    ]
    body = front((x, low), arms, feet=40, over=held)
    pad_ = [
        line([(x, 330), (x, 398)], 10, SUPPORT),
        line([(x - 34, 399), (x + 34, 399)], 10, SUPPORT),
        line([(x - 12, y + 24), (x + 12, y + 24), (x + 12, 322), (x - 12, 322), (x - 12, y + 24)],
             38, CARD),
        line([(x - 12, y + 24), (x + 12, y + 24), (x + 12, 322), (x - 12, 322), (x - 12, y + 24)],
             28, SUPPORT),
    ]
    trunk = next(i for i, shape in enumerate(body) if shape[0] == "curve")
    return [*body[: trunk + 1], *pad_, *body[trunk + 1 :]] + sideways(x, y, lowered)


def cable_seated_lateral_raise(lowered):
    """Sitting and leaning forward between two low pulleys: each hand holds the cable
    of the other side, which runs below the knees."""
    x, low = 230, 281
    y = low - BENT_TORSO
    arms = front_arms(x, y, (52, 119) if lowered else (156, 14), -1)
    hands = [arm[-1] for arm in arms]
    held = two_towers(hands[::-1], 0 if lowered else 60, high=False, apart=196)
    cables = [shape for shape in held.behind if shape[0] == "line" and shape[3] == 5]
    towers = [shape for shape in held.behind if shape not in cables]
    shapes = front_bent((x, low), arms, held.front)
    return smaller(
        [
            shapes[0],
            *towers,
            *stool(x),
            *cables,
            *front_limbs(sitting_legs(x, low), 24),
            *shapes[5:],
        ],
        0.9,
    ) + sideways(230, 404 + (y - 404) * 0.9, lowered, -56, -24)


def one_arm_incline_lateral_raise(lowered):
    """Lying on the side on a slanted bench, chest to the viewer: the straight upper arm
    goes from across the body straight up."""
    hip, slope = (196, 286), 38

    def lying(along, up):
        return at(at(hip, slope, along), slope + 90, up)

    top = TORSO
    half = [(top + 19, 13), (top + 10, 36), (top - 8, 45), (40, 31), (-8, 31), (-18, 16)]
    body = [lying(*point) for point in half] + [lying(a, -u) for a, u in half[::-1]]
    legs = []
    for side, ankle in ((1, (62, 372)), (-1, (96, 372))):
        start = lying(0, side * 14)
        legs.append([start, joint(start, ankle, THIGH, SHIN, 1), ankle, at(ankle, 188, 18)])
    low, high = lying(top, -SHOULDERS), lying(top, SHOULDERS)
    if lowered:  # across the body and to the viewer
        hand = lying(20, 6)
        elbow = between(high, hand, 0.51)
    else:
        hand, elbow = at(high, 90, ARM), at(high, 90, UPPER_ARM)
    under = [low, at(low, -62, UPPER_ARM), at(at(low, -62, UPPER_ARM), 40, FOREARM)]
    head = lying(top + NECK, 0)
    pad_ = [at(at(hip, slope - 90, 48), slope, along) for along in (-26, 150)]
    return [
        FLOOR,
        *bench(*pad_, 280),
        *bench((150, 350), (222, 350), 178),
        *front_limbs(legs, 24),
        *front_limbs([under], 20),
        line([*body, body[0]], 10, CARD),
        curve(body, FIGURE),
        line([low, high], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *front_limbs([[high, elbow, hand]], 20),
        *small_disc(hand).front,
    ] + moving(swing(high, 134, 176, 116), not lowered)


def incline_shoulder_raise(lowered, load):
    """Leaning back with straight arms: only the shoulders come off the bench."""
    return shoulder_blades(lowered, 24, 90, load, False) + up_down(330, lowered, 180)


def barbell_incline_shoulder_raise(lowered):
    return incline_shoulder_raise(lowered, lambda at: barbell(at, 44))


def dumbbell_incline_shoulder_raise(lowered):
    return incline_shoulder_raise(lowered, dumbbell)


def smith_incline_shoulder_raise(lowered):
    """The bar runs on its rail."""
    return incline_shoulder_raise(lowered, lambda at: rail_beyond(at, 44))


def sled(x, hand):
    return [
        line([(x, 386), (x + 84, 386)], 14, SUPPORT),
        line([(x + 44, 386), (x + 44, 326)], 8, SUPPORT),
        *(bar(x + 14, 362 - 17 * i, 60, 14, 3, WEIGHT) for i in range(3)),
        line([hand, (x + (0 if hand[0] < x else 84), 384)], 5, WEIGHT),
    ]


def sled_overhead_backward_walk(lowered):
    """Facing the sled, straight arms over the head: step by step backwards."""
    hip = (176, 206)
    hand = at(at(hip, 92, TORSO), 80, ARM - 1)
    legs = (
        (leg(hip, (118, 378), -20), leg(hip, (206, 384), 0))
        if lowered
        else (leg(hip, (160, 386)), leg(hip, (222, 378), 14))
    )
    return smaller(
        draw(
            pose(hip, 92, hand, *legs, elbow=-1, neck=90),
            sled(346, hand),
            front=handle_at(hand),
        ),
        0.8,
    ) + moving([(150, 200), (84, 200)], True)


def sled_overhead_triceps_extension(lowered):
    """With the back to the sled: the elbows stay up, the forearms go from behind the
    head up and forward."""
    hip, lean = (290, 212), 82
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, 84, UPPER_ARM)
    hand = at(elbow, 206 if lowered else 78, FOREARM)
    legs = leg(hip, (238, 373), -35), leg(hip, (330, 386))
    body = pose(hip, lean, hand, *legs, elbow=-1, neck=64)._replace(elbow=elbow)
    x = 34 if lowered else 60
    return smaller(draw(body, sled(x, hand), front=handle_at(hand)), 0.8) + moving(
        swing((284, 108), 92, 170, 110), not lowered
    )


# Triceps


def kneeling_cable_triceps_extension(lowered):
    """On the knees with the back to a high pulley, head and upper arms on a bench: the
    forearms push the bar forward until the arms are level."""
    hip = (178, 296)
    knee = (188, 386)
    lean = 4
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -4, UPPER_ARM)
    hand = at(elbow, 122 if lowered else -2, FOREARM)
    post_, pulley = 44, (80, 86)
    lifted = 0 if lowered else 50
    tower = [
        line([(post_, 86), (post_, 400)], 10, SUPPORT),
        line([(post_, 86), pulley], 10, SUPPORT),
        *(bar(post_ - 26, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
        line([hand, pulley], 5, WEIGHT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
    ]
    body = pose(hip, lean, hand, kneeling(hip, knee), elbow=-1, neck=6)._replace(elbow=elbow)
    head = body.head
    y = head[1] + 38
    return draw(
        body,
        [*tower, *bench((296, y), (358, y), 308, 346)],
        front=handle_at(hand),
    ) + moving(swing(elbow, 92, 104, 22), not lowered)


def standing_towel_triceps_extension(lowered):
    """The upper arms stay up: a partner behind holds the other end of the towel, the
    forearms pull it up."""
    hip = (270, 203.05)
    shoulder = at(hip, 88, TORSO)
    elbow = at(shoulder, 88, UPPER_ARM)
    hand = at(elbow, 214 if lowered else 90, FOREARM)
    partner_hip = (120, 203.05)
    grip = (196, 160) if lowered else (188, 78)
    partner = grey(
        draw(pose(partner_hip, 86, grip, leg(partner_hip, (122, 386)), elbow=-1, neck=80))[1:]
    )
    return smaller(
        draw(
            pose(hip, 88, hand, leg(hip, (268, 386)), elbow=-1, neck=72)._replace(elbow=elbow),
            [*partner, line([grip, hand], 11, WEIGHT)],
            front=handle_at(hand),
        ),
        0.8,
    ) + up_down(390, lowered, 160)


def decline_close_grip_bench_to_skull_crusher(lowered):
    """Two movements in turn: first the bar comes to the lower chest and is pressed up;
    then only the forearms bend and the bar comes to the forehead."""

    def reach(shoulder):
        if lowered:
            return (shoulder[0] + 48, shoulder[1] - 32)
        return at(at(shoulder, 96, UPPER_ARM), 196, FOREARM)

    shapes = decline_barbell_bench_press(lowered, lambda at: barbell(at, 30), reach=reach)[:-2]
    shoulder = at((246, 266), 197, TORSO)
    if lowered:
        return shapes + up_down(286, False, 130)
    return shapes + moving(swing(at(shoulder, 96, UPPER_ARM), 88, 176, 106), True)


MOVEMENTS = drawn(
    isometric_chest_squeezes,
    incline_cable_chest_press,
    leg_over_floor_press,
    extended_range_one_arm_kettlebell_floor_press,
    push_up_to_side_plank,
    around_the_worlds,
    cross_over_with_bands,
    back_flyes_with_bands,
    sled_reverse_flye,
    alternating_deltoid_raise,
    side_laterals_to_front_raise,
    dumbbell_scaption,
    dumbbell_raise,
    cuban_press,
    kettlebell_halo,
    kettlebell_halo_with_overhead_extension,
    kettlebell_pirate_ships,
    bent_over_dumbbell_rear_delt_raise_with_head_on_bench,
    reverse_flyes_with_external_rotation,
    cable_seated_lateral_raise,
    one_arm_incline_lateral_raise,
    barbell_incline_shoulder_raise,
    dumbbell_incline_shoulder_raise,
    smith_incline_shoulder_raise,
    sled_overhead_backward_walk,
    sled_overhead_triceps_extension,
    kneeling_cable_triceps_extension,
    standing_towel_triceps_extension,
    decline_close_grip_bench_to_skull_crusher,
)
