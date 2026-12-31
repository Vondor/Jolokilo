# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fifth round for the belly: turns and bends to the side, most of them seen half
from the front and a little from above."""

import math

from ..extras import ARM, View, ball, bell_at_shoulder, bending, cord, racked_arm, tower_beside
from ..parts import (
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
    at,
    bar,
    curve,
    dot,
    draw,
    drawn,
    fold,
    front_limbs,
    front_wide,
    joint,
    leg,
    line,
    moving,
    pose,
    smaller,
    swing,
)
from ..space import Trunk, add, figure, flat, handle_at, on_floor, pad, post, round_plate, times
from .variations_3_push import bell
from .variations_4_core import on_decline, on_the_side

# On the floor, half from the front

FLAT = (0, 0, 24)


def head_hand(trunk, side):
    """The hand at the back of the head."""
    return trunk(TORSO + NECK - 6, side * 22, 6)


def lying_view():
    return View(222, 352, 32, 24)


def turning_crunch(lowered, feet, trunk, things=(), knees=None, free=None, view=None, order=None):
    """The right hand is at the head, its elbow goes to the knee of the other side."""
    view = view or lying_view()
    body = Trunk(FLAT, 180) if lowered else trunk
    hands = [head_hand(body, -1), free or head_hand(body, 1)]
    _, out, left = body.high
    poles = [
        add(times(left, -1), times(out, 0.5)) if lowered else (1, 0.5, -0.1),
        add(left, times(out, 0.4)),
    ]
    return figure(
        view,
        body,
        hands,
        feet,
        poles,
        knees or ((0.1, -0.2, 1), (0.1, 0.2, 1)),
        things=things,
        order=order,
    )


CRUNCHED = Trunk(FLAT, 156, 50, 0, -56)


def elbow_to_knee(lowered):
    """One ankle lies on the other knee; the elbow of the other side comes to the
    raised knee."""
    foot = (104, -18, 12)
    crossed = (84, 0, 104)
    shapes = turning_crunch(
        lowered, [foot, crossed], CRUNCHED, knees=((0, -0.1, 1), (-0.2, 1, 0.5))
    )
    shapes = on_floor(shapes, lying_view(), (-205, 160), (-66, 78))
    return shapes + moving(swing((176, 330), 168, 150, 112), not lowered)


def oblique_crunches(lowered):
    """The feet lie on a bench, one arm on the floor."""
    view = lying_view()
    bench = [(116, 50, 76), (176, 50, 76), (176, -50, 76), (116, -50, 76)]
    things = [
        ((150, 0, 40), [post(view, foot) for foot in (bench[1], bench[2], bench[3])]),
        ((150, 0, 60), flat(view, bench)),
    ]
    shapes = turning_crunch(
        lowered,
        [(136, -20, 100), (136, 20, 100)],
        CRUNCHED,
        things,
        knees=((-1, -0.1, 1), (-1, 0.1, 1)),
        free=(-30, 112, 10),
        order={"leg-1": 60, "leg1": 50},
    )
    shapes = on_floor(shapes, view, (-205, 190), (-66, 122))
    return shapes + moving(swing((176, 330), 168, 150, 112), not lowered)


def decline_oblique_crunch(lowered):
    """On a sloping bench, one hand on the thigh: from half up the elbow goes to the
    other knee."""
    view = View(206, 300, 32, 20)
    slope, low = 17, -88
    hip = (0, 0, 22)
    body = Trunk(hip, 180 + slope - 38 - 2) if lowered else Trunk(hip, 128, 30, 0, -48)
    base = Trunk(hip, 180 + slope)
    knee = [base(-88, s * 20, 2) for s in (-1, 1)]
    feet = [add(point, (16, 0, -86)) for point in knee]
    pads = [
        line([view(add(feet[0], (-14, -16, 24))), view(add(feet[1], (-14, 16, 24)))], 24, SUPPORT)
    ]
    ends = base(150, 0, -24), base(-70, 0, -24)
    things = [
        ((-200, 0, -90), [line([view(end), view((*end[:2], low))], 10, SUPPORT) for end in ends]),
        ((-200, 0, -80), pad(view, base, 156, -84, 28, 26)),
        (feet[0], pads),
    ]
    shapes = figure(
        view,
        body,
        [head_hand(body, -1), base(-52, 26, 34)],
        feet,
        things=things,
    )
    shapes = on_floor(shapes, view, (-185, 135), (-52, 52), up=low)
    return shapes + moving(swing((190, 280), 206, 122, 94), not lowered)


def alternate_heel_touchers(lowered):
    """Seen from above: the shoulders are a little off the floor and bend to one
    side until the hand is at the heel, then to the other side."""
    view = View(212, 250, 16, 62)
    side = -1 if lowered else 1
    body = Trunk(FLAT, 180, 16, side * 26)
    feet = [(52, s * 34, 12) for s in (-1, 1)]
    far = body.shoulder(-side)
    hands = {side: (40, side * 50, 20), -side: add(far, (112, -side * 34, -10))}
    shapes = figure(
        view,
        body,
        [hands[-1], hands[1]],
        feet,
        ((0, -1, 0), (0, 1, 0)),
        ((0.3, -0.5, 1), (0.3, 0.5, 1)),
    )
    way = swing((206, 250), 166, -30, 30)
    shapes = on_floor(shapes, view, (-178, 120), (-105, 105))
    return shapes + moving(way, not lowered)


def frog_sit_ups(lowered):
    """The soles touch each other and the knees lie outside: only the shoulders come
    up, the arms are crossed on the chest."""
    view = View(214, 340, 40, 34)
    body = Trunk(FLAT, 180, 0 if lowered else 44)
    hands = [body(TORSO - 14, -s * 26, 26) for s in (-1, 1)]
    feet = [(92, s * 8, 14) for s in (-1, 1)]
    shapes = figure(
        view,
        body,
        hands,
        feet,
        [tuple(a - s * 0.4 * b for a, b in zip(body.high[1], body.high[2])) for s in (1, -1)],
        ((0, -1, 0.12), (0, 1, 0.12)),
        ((0.4, 1, 0), (0.4, -1, 0)),
        order={"arm-1": 30, "arm1": 30},
    )
    shapes = on_floor(shapes, view, (-195, 130), (-85, 85))
    return shapes + moving(swing((190, 330), 170, 152, 116), not lowered)


def oblique_crunches_on_the_floor(lowered):
    """Lying on the side with bent knees: the trunk bends up to the side, the upper
    hand is at the head."""
    trunk = 4 if lowered else 28

    def arms(low, high, head):
        hand = (head[0] - 4, head[1] - 22)
        elbow = (low[0] - 4, min(low[1] + 40, 380))
        return [high, fold(high, hand, -1), hand], [low, elbow, (elbow[0] - 52, elbow[1] - 2)]

    return bent_legs(on_the_side(trunk, 0, arms, (232, 359)), (232, 359)) + moving(
        swing((232, 330), 190, 34, 58), not lowered
    )


def bent_legs(shapes, hip):
    """The knees lie in front of the body, so the thighs look short."""
    legs = []
    for side in (1, -1):
        start = (hip[0], hip[1] + side * 14)
        knee = (start[0] - 66, start[1] + 8)
        ankle = (knee[0] - 72, knee[1] - (0 if side > 0 else 2))
        legs.append([start, knee, ankle, at(ankle, 140, 14)])
    lines = [s for one in legs for s in (line(one, 34, CARD), line(one, 24, FIGURE))]
    return [shapes[0], *lines, *shapes[5:]]


def weighted_ball_side_bend(lowered):
    """Lying sideways over a big ball with a plate at the head: the trunk bends up."""
    hip, middle = (212, 268), (246, 340)
    tilt = -20 if lowered else 28

    def lying(along, up):
        return at(at(hip, tilt, along), tilt + 90, up)

    top = TORSO
    half = [(top + 19, 13), (top + 10, 36), (top - 8, 45), (40, 31)]
    body = [
        *(lying(a, u) for a, u in half),
        at(hip, 118, 31),
        at(hip, 208, 18),
        at(hip, 208 + 40, 24),
        at(hip, 300, 30),
        *(lying(a, -u) for a, u in half[::-1]),
    ]
    legs = []
    for side, ankle in ((-1, (72, 376)), (1, (100, 382))):
        start = at(hip, 118 + (0 if side > 0 else 180), 13)
        knee = joint(start, ankle, THIGH, SHIN, 1)
        legs.append([start, knee, ankle, at(ankle, 190, FOOT * 0.6)])
    low, high = lying(top, -SHOULDERS), lying(top, SHOULDERS)
    head = lying(top + NECK, 0)
    plate = lying(top + NECK - 2, 34)
    rest = lying(34, -4)
    ends = [at(plate, tilt + turn, 30) for turn in (0, 180)]
    arms = [[low, fold(low, rest, 1), rest], [high, fold(high, plate, -1), plate]]
    return [
        FLOOR,
        dot(middle, 58, SUPPORT),
        *front_limbs(legs, 24),
        line([*body, body[0]], 10, CARD),
        curve(body, FIGURE),
        line([low, high], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        line(ends, 25, CARD),
        line(ends, 15, WEIGHT),
        *front_limbs(arms, 20),
    ] + moving(swing(hip, 196, -2, 30), not lowered)


# Turning, sitting or standing


def plate_twist(lowered):
    """Sitting, the crossed feet off the floor: the plate touches the floor beside
    the body, first on one side and then on the other."""
    view = View(216, 340, 68, 24)
    side = 1 if lowered else -1
    body = Trunk((0, 0, 24), 118, 14, 0, -side * 44)
    middle = (24, side * 88, 34)
    hands = [add(middle, (s * 8, s * 28, 6)) for s in (-1, 1)]
    feet = [(134, -6, 46), (134, 10, 38)]
    middle = (24, side * 92, 38)
    plate = [
        *round_plate(view, middle, (0.3, 1, 0), (0, 0, 1)),
        dot(view(middle), 6, CARD),
    ]
    shapes = figure(
        view,
        body,
        hands,
        feet,
        ((-0.4, -1, 0.4), (-0.4, 1, 0.4)),
        ((0.2, -0.5, 1), (0.2, 0.5, 1)),
        things=[(add(middle, (0, side * 2, -4)), plate)],
    )
    shapes = on_floor(shapes, view, (-60, 160), (-140, 140))
    return shapes + moving(swing((220, 254), 180, 60, 120), not lowered)


def seated_barbell_twist(lowered):
    """Sitting on a bench, the bar on the shoulders: only the trunk turns."""
    view = View(224, 330, 74, 24)
    side = 1 if lowered else -1
    seat = 78
    body = Trunk((0, 0, seat), 90, 0, 0, side * 32)
    hands = [body(TORSO + 4, s * 82, -16) for s in (-1, 1)]
    ends = [view(body(TORSO + 4, s * 136, -18)) for s in (-1, 1)]
    plates = []
    for s in (-1, 1):
        place = body(TORSO + 4, s * 118, -18)
        plates += round_plate(view, place, body.high[0], body.high[1])
    things = [
        ((-60, 0, 30), [post(view, (-70, 0, 50)), post(view, (20, 0, 50))]),
        ((-50, 0, 40), flat(view, [(-90, 26, 50), (34, 26, 50), (34, -26, 50), (-90, -26, 50)])),
        (body(TORSO, 0, -30), [line(ends, 8, WEIGHT), *plates]),
    ]
    shapes = figure(
        view,
        body,
        hands,
        [(92, -34, 16), (92, 34, 16)],
        [tuple(-a - 0.3 * b for a, b in zip(body.high[0], body.high[1]))] * 2,
        ((0.3, -0.2, 1), (0.3, 0.2, 1)),
        things=things,
    )
    shapes = on_floor(shapes, view, (-120, 140), (-110, 110))
    return shapes + moving(swing((220, 176), 146, 123, 57), not lowered)


def cable_russian_twists(lowered):
    """The shoulders lie on a ball beside the tower, straight arms hold the handle
    above the chest: the trunk turns away from the pulley."""
    view = View(256, 348, 115, 24)
    twist = 0 if lowered else -58
    body = Trunk((0, 0, 92), 180, 0, 0, twist)
    up = body.high[1]
    hand = add(body(TORSO, 0, 0), tuple(115.8 * part for part in up))
    post_x, foot = view((0, -206, 0))
    tower, pulley = tower_beside(post_x, 150, 0 if lowered else 44, -1, 76, foot)
    seen = view(hand)
    things = [((-90, 0, 30), [dot(view((-84, 0, 46)), 46, SUPPORT)])]
    shapes = figure(
        view,
        body,
        [hand, hand],
        [(84, -26, 14), (84, 26, 14)],
        ((0, -1, 0), (0, 1, 0)),
        ((1, -0.1, 0.8), (1, 0.1, 0.8)),
        things=things,
    )
    shapes = [shapes[0], *tower, *shapes[1:], *cord([pulley, seen]), *handle_at(seen)]
    return on_floor(shapes, view, (-90, 110), (-226, 120)) + moving(
        swing((256, 196), 146, 92, 44), not lowered
    )


def kneeling_cable_crunch_with_alternating_oblique_twists(lowered):
    """On the knees below a high pulley, the rope at the head: the back rounds and
    one elbow goes to the knee of the other side."""
    view = View(196, 352, 40, 14)
    body = Trunk((0, 0, 105), 88) if lowered else Trunk((-22, 0, 98), 56, 52, 0, -52)
    hands = [body(TORSO + NECK - 14, s * 24, 20) for s in (-1, 1)]
    pulley = (366, 40)
    tower = [
        line([(404, 40), (404, 400)], 10, SUPPORT),
        line([(404, 40), pulley], 10, SUPPORT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
        *(bar(378, 380 - 17 * i - (0 if lowered else 60), 52, 14, 3, WEIGHT) for i in range(4)),
    ]
    neck = view(body(TORSO + NECK - 6, 0, 34))
    legs = [(-86, s * 18, 14) for s in (-1, 1)]
    front = tuple(map(sum, zip(body.high[1], tuple(-0.8 * part for part in body.high[0]))))
    shapes = figure(
        view,
        body,
        hands,
        legs,
        [front, front],
        ((1, 0, -0.6), (1, 0, -0.6)),
        ((-1, 0, 0), (-1, 0, 0)),
        held=lambda side, hand: [*cord([hand, neck], 6), dot(hand, 11, FIGURE)],
    )
    shapes = [shapes[0], *tower, line([pulley, neck], 5, WEIGHT), *shapes[1:]]
    return on_floor(shapes, view, (-130, 246), (-90, 90)) + moving(
        [(70, 130), (70, 196)], not lowered
    )


def spider_crawl(lowered):
    """In the push-up position: one knee comes out to the side up to the elbow."""
    view = View(222, 330, 24, 32)
    body = Trunk((0, 0, 62), 16)
    hands = [(104, s * 62, 10) for s in (-1, 1)]
    back = (-172, 14, 16)
    near = (-172, -14, 16) if lowered else (-30, -98, 40)
    shapes = figure(
        view,
        body,
        hands,
        [near, back],
        ((-0.6, -1, 0.4), (-0.6, 1, 0.4)),
        ((1, -1, 0.2), (0, 0, -1)),
        ((0, 0, -1) if lowered else (-1, 0, -0.4), (0, 0, -1)),
    )
    shapes = on_floor(shapes, view, (-190, 170), (-98, 90))
    return shapes + moving([(136, 372), (202, 384)], not lowered)


def cable_judo_flip(lowered):
    """Beside a low pulley, the rope over the shoulder. Then, as in a judo throw, one
    turns away from the pulley and bends forward until the trunk is almost level."""
    x, low = 216, 204
    tower, pulley = tower_beside(74, 380, 0 if lowered else 50, -1, 90)
    way = moving(swing((x, low), 190, 58, 24), not lowered)
    if not lowered:
        hip = (178, 216)
        legs = leg(hip, (136, 382)), leg(hip, (224, 386))
        body = pose(hip, -8, (306, 256), *legs, elbow=-1, low=16, neck=-14)
        over = at(body.shoulder, 100, 25)
        return draw(
            body,
            [*tower, line([pulley, over], 5, WEIGHT)],
            front=[*cord([over, body.hand], 7), *handle_at(body.hand)],
        ) + way

    def left(shoulder):
        return at(shoulder, -104, 46), target()

    def right(shoulder):
        return at(shoulder, -76, 46), target()

    def target():
        return (x + 6, low - TORSO + 15)

    over = (x - 34, low - TORSO - 12)
    shapes = bending(
        x,
        low,
        0,
        [left, right],
        feet=52,
        over=[*cord([over, target()], 7), *handle_at(target())],
    )
    return [shapes[0], *tower, line([pulley, over], 5, WEIGHT), *shapes[1:]] + way


# Kettlebells and a ball


def spread(x, low, feet=((150, 380), (290, 380))):
    legs = []
    for side, ankle in zip((-1, 1), feet):
        hip = (x + side * 16, low)
        turn = -math.degrees(math.atan2(ankle[1] - low, ankle[0] - hip[0]))
        knee, far = at(hip, turn, 93), at(hip, turn, 93 + SHIN)
        legs.append([hip, knee, far, (far[0] + side * 12, far[1] + 5)])
    return legs


def windmill(lowered, low_arm, held, tilt=72):
    x, low = 224, 207

    def up(shoulder):
        return at(shoulder, 90, UPPER_ARM), at(shoulder, 90, ARM)

    shapes = bending(
        x,
        low,
        tilt if lowered else 0,
        [low_arm, up],
        legs=spread(x, low),
        over=lambda one, other: [*held(one), *bell(other, x)],
    )
    return smaller(shapes, 0.78) + moving(
        [(2 * x - px, py) for px, py in swing((x, 262), 180, 14, 46)], not lowered
    )


def advanced_kettlebell_windmill(lowered):
    """The windmill with the free arm behind the back."""
    x, low = 224, 207
    tilt = 60 if lowered else 0
    pivot = (x, low - 18)

    def behind(shoulder):
        hand = at(at(pivot, 90 + tilt, 20), tilt, 10)
        return fold(shoulder, hand, -1), hand

    shapes = windmill(lowered, behind, lambda hand: [], tilt)
    # The arm behind the back is painted before the trunk.
    trunk = next(i for i, shape in enumerate(shapes) if shape[0] == "curve")
    return [*shapes[:trunk], *shapes[trunk + 1 : trunk + 3], shapes[trunk], *shapes[trunk + 3 :]]


def hanging_ball(hand):
    x, y = hand[0], hand[1] + 30
    handle = [(x - 12, y - 14), (x - 13, y - 36), (x + 13, y - 36), (x + 12, y - 14)]
    return [
        line(handle, 17, CARD),
        dot((x, y), 28, CARD),
        line(handle, 7, WEIGHT),
        dot((x, y), 23, WEIGHT),
    ]


def double_kettlebell_windmill(lowered):
    """One weight stays above the shoulder, the lower hand lifts a second one from
    the floor."""

    def down(shoulder):
        turn = -100 if lowered else -98
        return at(shoulder, turn, UPPER_ARM), at(shoulder, turn, ARM)

    return windmill(lowered, down, hanging_ball, 62)


def bent_press(lowered):
    """The trunk bends to the side below the weight until the pressing arm is
    straight and the free hand is on the floor."""
    x, low = 240, 212
    tilt = 0 if lowered else 100

    def free(shoulder):
        turn = -98 if lowered else -90
        return at(shoulder, turn, UPPER_ARM), at(shoulder, turn, ARM)

    def press(shoulder):
        if lowered:
            return racked_arm(x, shoulder[1], 1)[1:]
        return at(shoulder, 90, UPPER_ARM), at(shoulder, 90, ARM)

    def held(_, hand):
        return bell_at_shoulder(hand) if lowered else bell(hand, x)

    feet = (x - 86, 383), (x + 86, 383)
    shapes = bending(x, low, tilt, [free, press], legs=spread(x, low, feet), over=held)
    return smaller(shapes, 0.78) + moving(
        [(2 * x - px, py) for px, py in swing((x, 262), 180, 46, 14)], not lowered
    )


def one_arm_medicine_ball_slam(lowered):
    """One foot in front: one arm throws the ball from above the head to the floor."""
    if lowered:
        hip, lean = (190, 214), 92
        shoulder = at(hip, lean, TORSO)
        hand = at(shoulder, 88, ARM)
        middle = (hand[0], hand[1] - 22)
        way = moving([(330, 150), (330, 216)], True)
    else:
        hip, lean = (164, 254), 34
        shoulder = at(hip, lean, TORSO)
        hand = at(shoulder, -66, ARM)
        middle = (hand[0] + 10, 374)
        way = moving([(400, 180), (400, 246)], True)
    free = at(shoulder, 200 if not lowered else -70, UPPER_ARM)
    other = [shoulder, free, at(free, 236 if not lowered else -30, FOREARM)]
    legs = leg(hip, (128, 373), -35), leg(hip, (232, 386))
    shapes = draw(
        pose(hip, lean, hand, *legs, elbow=-1, neck=lean - 6, hollow=True),
        [line(other, 20, FIGURE)],
        front=ball(middle, 22),
    )
    return smaller(shapes, 0.8) + way


def between_the_legs(hand_x, side, both=False):
    """From the front, bent forward with the feet far apart. One hand holds the
    weight; the other one waits at the thigh or comes to it as well."""
    x, low, torso, feet = 230, 262, 74, 96
    y = low - torso
    hand = (x + hand_x, 300)
    arms = []
    for end in (-1, 1):
        shoulder = (x + end * 38, y)
        works = both or end == side
        goal = (hand[0] + (end * 6 if both else 0), hand[1]) if works else (x + end * 78, 262)
        way = math.dist(shoulder, goal)
        elbow = fold(shoulder, goal, -end) if works and way < 100 else fold(shoulder, goal, end)
        arms.append([shoulder, elbow, goal])
    return front_wide((x, low), torso, arms, feet, over=hanging_ball(hand))


def kettlebell_pass_between_the_legs(lowered):
    """From one hand to the other between the legs."""
    side = -1 if lowered else 1
    return between_the_legs(side * 16, side) + moving(
        [(176, 392), (284, 392)][:: 1 if lowered else -1], True
    )


def kettlebell_figure_8(lowered):
    """Bent forward with the feet far apart: one hand brings the weight from the front
    between the legs, the other one reaches round from behind the other leg and takes
    it. Then the same to the other side."""
    x, low, torso = 230, 250, 40
    y = low - torso
    gives = 1 if lowered else -1
    near, far = (x + gives * 38, y), (x - gives * 38, y)
    hand, takes = (x + gives * 12, 316), (x - gives * 13, 316)
    arm = [near, fold(near, hand, gives), hand]
    behind = [far, fold(far, takes, -gives), takes]
    floor, *shapes = front_wide((x, low), torso, [arm], 104, over=hanging_ball((x, 318)))
    way = swing((x - gives * 118, 330), 66, -50, 40)
    if gives == 1:
        way = [(2 * (x - 118) - px, py) for px, py in way]
    return [
        floor,
        *front_limbs([behind], 20),
        *shapes,
        dot(takes, 11, FIGURE),
        *moving(way, True),
    ]


# With bands


def weighted_sit_ups_with_bands(lowered):
    """On a sloping bench, the bands run from its foot to the hands at the collar
    bones."""
    hip, slope = (252, 268), 17
    legs, under, roll = on_decline(hip, slope)
    lean = 180 + slope if lowered else 96
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, lean - 116, 42)
    base = (96, 392)
    return draw(
        pose(hip, lean, hand, legs, elbow=-1, neck=lean - 4),
        [*under, line([base, hand], 6, WEIGHT), bar(78, 386, 36, 14, 4, SUPPORT)],
        front=[*handle_at(hand), roll],
    ) + moving(swing(hip, 190, 160, 122), not lowered)


def bosu_ball_cable_crunch_with_side_bends(lowered):
    """The small of the back on half a ball, both hands hold a cable from behind: the
    trunk curls up, the straight arms point to the knees."""
    hip = (278, 352)
    low, lean = (184, 196) if lowered else (160, 124)
    waist = at(hip, low, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    hand = at(shoulder, 28 if lowered else -2, ARM)
    pulley, post_x = (76, 376), 40
    lifted = 0 if lowered else 44
    tower = [
        line([(post_x, 90), (post_x, 400)], 10, SUPPORT),
        line([(post_x, 376), pulley], 10, SUPPORT),
        line([hand, pulley], 5, WEIGHT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
        *(bar(post_x - 26, 326 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
    ]
    half = [(at((238, 398), turn, 54)) for turn in range(0, 181, 15)]
    return draw(
        pose(hip, lean, hand, leg(hip, (370, 386)), elbow=-1, neck=lean - 8, low=low),
        [("polygon", SUPPORT, half, 0), *tower],
        front=handle_at(hand),
    ) + moving(swing(waist, 150, 140, 104), not lowered)


MOVEMENTS = drawn(
    elbow_to_knee,
    oblique_crunches,
    decline_oblique_crunch,
    alternate_heel_touchers,
    frog_sit_ups,
    oblique_crunches_on_the_floor,
    weighted_ball_side_bend,
    plate_twist,
    seated_barbell_twist,
    cable_russian_twists,
    kneeling_cable_crunch_with_alternating_oblique_twists,
    spider_crawl,
    cable_judo_flip,
    advanced_kettlebell_windmill,
    double_kettlebell_windmill,
    bent_press,
    one_arm_medicine_ball_slam,
    kettlebell_pass_between_the_legs,
    kettlebell_figure_8,
    weighted_sit_ups_with_bands,
    bosu_ball_cable_crunch_with_side_bends,
)
