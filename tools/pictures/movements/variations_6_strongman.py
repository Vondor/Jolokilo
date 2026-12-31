# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sixth round, the lifts and carries of strongman training. The things are drawn in
their real size beside the figure (its 370 units stand for about 1.75 m): a stone of
45 cm, a tyre of 1.3 m, a log and a keg of 30 to 40 cm."""

import math

from ..extras import ARM, View, mirrored
from ..parts import (
    CARD,
    FIGURE,
    SUPPORT,
    TORSO,
    WEIGHT,
    at,
    bar,
    clock,
    curve,
    dot,
    draw,
    drawn,
    fold,
    front,
    front_arms,
    hang,
    leg,
    line,
    moving,
    pose,
    smaller,
    swing,
    up_down,
)
from ..space import Trunk, add, figure, hull, on_floor
from .variations_4_legs import walking

# Lifting from the floor to a high place


def platform(lowered):
    """The way to it is not shown: it is farther away at first."""
    return [bar(356 if lowered else 292, 210, 116, 194, 4, SUPPORT)]


def lifted(lowered, thing, low, high, low_hand, high_hand, stand=platform, way=None):
    """From the floor in front of the body: the arms go around the thing, then the hips
    push it up to the platform. `thing` draws it around a point."""
    if lowered:
        hip, lean = (142, 276), 0
        legs = leg(hip, (178, 386))
        middle, hand = low, low_hand
    else:
        hip, lean = (196, 206), 98
        legs = leg(hip, (190, 386))
        middle, hand = high, high_hand
    behind = [*stand(lowered), *thing(middle, lowered)]
    shapes = draw(pose(hip, lean, hand, legs, elbow=-1, neck=lean + 4, hollow=True), behind)
    return smaller(shapes, 0.86) + (way or up_down(60, lowered, 230))


def stone(middle, _):
    return [dot(middle, 48, WEIGHT)]


def atlas_stones(lowered):
    """From between the feet over the thighs up onto the platform."""
    return lifted(lowered, stone, (226, 354), (248, 152), (232, 388), (256, 197))


def sack(middle, lowered):
    """A bag that sags on the floor and hangs over the arms."""
    x, y = middle
    if lowered:
        outline = [
            (-62, 14),
            (-54, -14),
            (-18, -24),
            (20, -22),
            (56, -12),
            (64, 14),
            (50, 27),
            (0, 28),
            (-50, 27),
        ]
    else:
        outline = [
            (-34, -52),
            (0, -62),
            (32, -52),
            (40, 0),
            (44, 42),
            (20, 58),
            (-18, 56),
            (-36, 36),
            (-38, -6),
        ]
    points = [(x + dx, y + dy) for dx, dy in outline]
    knot = [(x + 62, y - 6), (x + 82, y - 16)] if lowered else [(x + 2, y - 56), (x + 8, y - 78)]
    return [line(knot, 14, WEIGHT), curve(points, WEIGHT)]


def sandbag_load(lowered):
    """A heavy bag from the floor up onto the platform."""
    return lifted(lowered, sack, (222, 374), (250, 146), (236, 387), (258, 192))


def keg(middle, turn):
    """A steel barrel with its two rims."""
    ribs = [
        [at(at(middle, turn, along), turn + side, 40) for side in (90, 270)] for along in (-24, 24)
    ]
    rims = [
        [at(at(middle, turn, along), turn + side, 36) for side in (90, 270)] for along in (-56, 56)
    ]
    body = [
        at(at(middle, turn, along), turn + side, 32)
        for along, side in ((-46, 90), (46, 90), (46, 270), (-46, 270))
    ]
    return [
        line([*body, body[0]], 16, WEIGHT),
        ("polygon", WEIGHT, body, 0),
        *(line(rim, 8, WEIGHT) for rim in rims),
        *(line(rib, 4, CARD) for rib in ribs),
    ]


def keg_load(lowered):
    """A keg from the floor up onto the platform."""
    return lifted(
        lowered,
        lambda middle, down: keg(middle, 0 if down else 74),
        (238, 362),
        (250, 144),
        (226, 388),
        (256, 196),
    )


def atlas_stone_trainer(lowered):
    """Plates on a short bar, held around their edge like a stone; no platform: as high
    as possible at the chest."""

    def plates(middle, down):
        turn = 12 if down else 24
        shapes = [line([at(middle, turn, -34), at(middle, turn, 74)], 9, WEIGHT)]
        for along in (-22, 0, 22):
            ends = [at(at(middle, turn, along), turn + side, 42) for side in (90, 270)]
            shapes += [line(ends, 22, CARD), line(ends, 17, WEIGHT)]
        return shapes

    return lifted(
        lowered, plates, (232, 347), (252, 158), (222, 384), (252, 200), stand=lambda _: []
    )


# A tyre


def tire_flip(lowered):
    """Deep at the edge of a lying tyre with the hands below it: the legs push it up on
    its edge and the arms push it over."""
    far = (404, 392 - 34)
    if lowered:
        turn, hip, lean = 180, (66, 300), 6
        legs = leg(hip, (12, 370), -40), leg(hip, (118, 386))
        hand = (188, 387)
    else:
        turn, hip, lean = 118, (164, 226), 47
        legs = leg(hip, (74, 376), -36), leg(hip, (214, 386))
        hand = None
    start = at(far, turn, 0)
    end = at(far, turn, 176)
    side = turn - 90
    corners = [at(start, side, 0), at(end, side, 0)]
    if not lowered:
        hand = at(at(end, turn, -30), turn + 90, 44)
    tyre = [line(corners, 84, WEIGHT)]
    for along in range(-18, 206, 28):
        point = at(start, turn, along)
        tyre.append(line([at(point, turn + 90, 40), at(point, turn + 90, 14)], 5, CARD))
        tyre.append(line([at(point, turn - 90, 40), at(point, turn - 90, 14)], 5, CARD))
    shapes = draw(pose(hip, lean, hand, *legs, elbow=-1, hollow=True), tyre)
    way = (
        moving(swing((330, 330), 190, 150, 110), True)
        if lowered
        else moving(swing((250, 330), 230, 72, 42), True)
    )
    return smaller(shapes, 0.84) + way


# Sleds


def sled(x, turned=False):
    """A sled with weights on it."""
    way = -1 if turned else 1
    return [
        line([(x - 44, 390), (x + 44, 390)], 14, WEIGHT),
        line([(x - way * 2, 384), (x - way * 2, 336)], 9, WEIGHT),
        bar(x - 32, 350, 60, 32, 4, WEIGHT),
    ]


def backward_drag(lowered):
    """Leaning back with straight arms: short steps backwards."""
    hip, lean = (150, 252), 112
    hand = hang(hip, lean, -12)
    if lowered:
        legs = leg(hip, (112, 384), -8), leg(hip, (246, 380), 14)
    else:
        legs = leg(hip, (172, 386)), leg(hip, (206, 384))
    return draw(
        pose(hip, lean, hand, *legs, elbow=-1, neck=100),
        [line([hand, (346, 376)], 6, WEIGHT), *sled(388, True)],
        front=[dot(hand, 11, FIGURE)],
    ) + moving([(330, 110), (260, 110)], True)


def bear_crawl_sled_drags(lowered):
    """On hands and feet, a strap from the belt to the sled behind."""
    hip, lean = (236, 278), -4
    shoulder = at(hip, lean, TORSO)
    near = (shoulder[0] + (40 if lowered else -14), 388)
    far = (shoulder[0] + (-14 if lowered else 40), 388)
    legs = leg(hip, (178, 372), -40), leg(hip, (258, 382), -16)
    if not lowered:
        legs = legs[::-1]
    other = [shoulder, fold(shoulder, far, -1), far]
    return draw(
        pose(hip, lean, near, *legs, elbow=-1, neck=16, hollow=True),
        [
            line([(106, 376), (hip[0] - 14, hip[1] - 6)], 6, WEIGHT),
            *sled(62),
            line(other, 20, FIGURE),
        ],
    ) + moving([(200, 180), (270, 180)], True)


def forward_drag_with_press(lowered):
    """Facing away from the sled, a strap in each hand: a step forward, then the arms
    push to the front."""
    hip, lean = (238, 230), 62
    shoulder = at(hip, lean, TORSO)
    hand = (shoulder[0] + 26, shoulder[1] + 40) if lowered else at(shoulder, -6, ARM)
    start = (112, 378)
    return draw(
        pose(hip, lean, hand, *walking(hip, lowered), elbow=-1, hollow=True),
        [line([start, hand], 6, WEIGHT), *sled(66)],
        front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    ) + moving([(356, 60), (424, 60)], not lowered)


# Frames


def in_frame(lowered, body, high, feet, elbows):
    """Standing inside a frame that has a plate on each corner; the hands hold its
    long sides."""
    view = View(230, 372, 48, 18)
    deep, half = 104, 58
    hands = [(8, s * half, high) for s in (-1, 1)]
    sides = []
    for s in (-1, 1):
        shapes = []
        for ahead in (-deep, deep):
            shapes += plate_at(view, (ahead, s * (half + 22), high))
        rail = beams(view, [(-deep, s * half, high), (deep, s * half, high)])
        sides.append([*rail, *shapes] if s < 0 else [*shapes, *rail])
    ends = [beams(view, [(x, -half, high), (x, half, high)]) for x in (-deep, deep)]
    things = [
        ((0, half, high), sides[1]),
        ((-deep, 0, high), ends[0]),
        ((deep, 0, high), ends[1]),
        ((0, -half, high), sides[0]),
    ]
    shapes = figure(
        view, body, hands, feet, elbows, things=things, order={"arm-1": 40, "arm1": 40}
    )
    return on_floor(smaller(shapes, 0.86), view, (-145, 145), (-108, 108), 0.86)


BEHIND = ((-1, -0.2, 0), (-1, 0.2, 0))


def rickshaw_deadlift(lowered):
    """Standing inside the frame with a handle on each side."""
    feet = [(0, s * 20, 14) for s in (-1, 1)]
    if lowered:
        shapes = in_frame(lowered, Trunk((-44, 0, 130), 46), 88, feet, BEHIND)
    else:
        shapes = in_frame(lowered, Trunk((0, 0, 196), 88), 180, feet, BEHIND)
    return shapes + up_down(420, lowered, 130)


def rickshaw_carry(lowered):
    """Upright inside the frame, with short quick steps."""
    shapes = in_frame(lowered, Trunk((0, 0, 190), 86), 174, stepping(lowered), BEHIND)
    return shapes + moving([(376, 90), (424, 116)], True)


def car_deadlift(lowered):
    """Standing between the handles of a long frame, the back to the car that it carries;
    the frame turns around its far end."""
    pivot = (745, 392)
    hip, lean = ((52, 268), 52) if lowered else ((92, 204), 88)
    hand = (96, hang(hip, lean, -98.9 if lowered else -90)[1])
    turn = -math.degrees(math.atan2(hand[1] - pivot[1], hand[0] - pivot[0]))

    def on(along, up):
        return at(at(hand, turn + 180, along), turn - 90, up)

    def car(along, up):
        return on(190 + along, 24 + up)

    outline = [
        (0, 34),
        (2, 78),
        (30, 90),
        (96, 98),
        (140, 150),
        (290, 152),
        (350, 100),
        (420, 92),
        (430, 40),
        (400, 28),
        (40, 28),
    ]
    glass = (
        [(120, 104), (150, 138), (210, 139), (210, 104)],
        [(226, 104), (226, 139), (282, 139), (318, 104)],
    )
    wheels = [car(along, 26) for along in (84, 340)]
    beam = [
        line([at(hand, turn, 26), pivot], 12, WEIGHT),
        curve([car(*point) for point in outline], WEIGHT),
        *(("polygon", CARD, [car(*point) for point in pane], 0) for pane in glass),
        *(
            shape
            for wheel in wheels
            for shape in (dot(wheel, 36, CARD), dot(wheel, 30, WEIGHT), dot(wheel, 11, CARD))
        ),
    ]
    shapes = draw(
        pose(hip, lean, hand, leg(hip, (90, 386)), elbow=-1, hollow=True),
        mirrored([*beam, dot(pivot, 14, SUPPORT)], 96),
        front=[dot(hand, 11, FIGURE)],
    )
    # Small, so that the whole car fits.
    small = smaller(shapes, 0.53)
    small = [small[0]] + [
        (
            kind,
            ink,
            [(x + 224, y) for x, y in place]
            if kind in ("line", "curve", "polygon")
            else (place[0] + 224, *place[1:]),
            size,
        )
        for kind, ink, place, size in small[1:]
    ]
    return small + up_down(434, lowered, 130)


# From the front and half from the front


def stepping(lowered, forward=1):
    """Two moments of a short step: the feet of the right and of the left leg."""
    one, other = (52, 0, 16), (-44, 0, 34)
    right, left = (one, other) if lowered else (other, one)
    return [add(right, (0, -20, 0)), add(left, (0, 20, 0))]


def plate_at(view, middle, radius=36):
    """A plate that stands upright and looks to the side; from the front one sees its
    edge."""
    rim = hull(
        [
            view(add(middle, (radius * math.cos(turn), 0, radius * math.sin(turn))))
            for turn in (math.tau * i / 14 for i in range(14))
        ]
    )
    return [
        line([*rim, rim[0]], 18, CARD),
        line([*rim, rim[0]], 9, WEIGHT),
        ("polygon", WEIGHT, rim, 0),
    ]


def beams(view, *lines, width=11):
    return [line([view(point) for point in points], width, WEIGHT) for points in lines]


def yoke_walk(lowered):
    """The cross beam lies on the upper back, the hands hold the posts; short quick
    steps, the frame just above the floor."""
    view = View(230, 375, 62, 14)
    body = Trunk((0, 0, 190), 86)
    top = TORSO + 190 - 2
    half = 96
    hands = [(6, s * half, top - 74) for s in (-1, 1)]
    frames = []
    for s in (-1, 1):
        foot = 26
        plates = []
        for ahead in (-58, 58):
            plates += plate_at(view, (ahead, s * (half + 16), foot + 34), 32)
        frames.append(
            [
                *beams(view, [(-92, s * half, foot), (92, s * half, foot)], width=12),
                *plates,
                *beams(view, [(0, s * half, foot), (0, s * half, top + 40)]),
            ]
        )
    beam = beams(view, [(-14, -half, top), (-14, half, top)], width=15)
    things = [
        ((0, half, 100), frames[1]),
        ((-60, 0, 200), beam),
        ((0, -half, 100), frames[0]),
    ]
    shapes = figure(
        view,
        body,
        hands,
        stepping(lowered),
        ((-0.6, -1, -0.8), (-0.6, 1, -0.8)),
        things=things,
    )
    shapes = on_floor(smaller(shapes, 0.88), view, (-120, 120), (-150, 150), 0.88)
    return shapes + moving([(388, 80), (424, 116)], True)


def conans_wheel(lowered):
    """The end of a long bar lies in the bend of both elbows; one walks around the post
    in the middle."""
    view = View(150, 366, 78, 20)
    body = Trunk((0, 0, 186), 84)
    high = 186 + 60
    bar_at = 44
    hands = [(bar_at + 20, s * -12, high + 22) for s in (-1, 1)]
    ends = [(bar_at, -78, high), (bar_at, 300, high)]
    post_low, post_high = (bar_at, 300, 0), (bar_at, 300, high + 12)
    things = [
        (
            (bar_at + 8, 0, high - 40),
            [line([view(p) for p in ends], 26, CARD), *beams(view, ends, width=17)],
        ),
        (
            (-100, 300, 0),
            [
                line([view(post_low), view(post_high)], 14, SUPPORT),
                line([view((bar_at, 270, 4)), view((bar_at, 326, 4))], 12, SUPPORT),
            ],
        ),
        (
            (bar_at, 220, 0),
            [shape for along in (196, 214) for shape in plate_at(view, (bar_at, along, high), 42)],
        ),
    ]
    shapes = figure(
        view,
        body,
        hands,
        stepping(lowered),
        ((0.5, -1, -1), (0.5, 1, -1)),
        things=things,
        order={"arm-1": 90, "arm1": 90},
    )
    ring = [(388 + 36 * x, 116 - 14 * y) for x, y in swing((0, 0), 1, -30, -330)]
    shapes = on_floor(smaller(shapes, 0.84), view, (-90, 130), (-100, 326), 0.84)
    return shapes + moving(ring, True)


def log(view, middle, half=112):
    """A thick log with a plate at each end."""
    ahead, aside, up = middle
    ends = [view((ahead, aside + s * half, up)) for s in (-1, 1)]
    outer = [view((ahead, aside + s * (half + 46), up)) for s in (-1, 1)]
    shapes = [line(outer, 9, WEIGHT)]
    for s in (-1, 1):
        shapes += plate_at(view, (ahead, aside + s * (half + 30), up), 42)
    return [*shapes, line(ends, 66, CARD), line(ends, 56, WEIGHT)]


def log_lift(lowered):
    """From the floor to the chest and with a push of the legs over the head."""
    view = View(230, 376, 66, 14)
    if lowered:
        body = Trunk((-70, 0, 138), 34)
        middle = (56, 0, 50)
        hands = [(56, s * 52, 58) for s in (-1, 1)]
        legs = [(0, s * 22, 14) for s in (-1, 1)]
    else:
        body = Trunk((0, 0, 196), 90)
        middle = (12, 0, 196 + TORSO + 118 + 26)
        hands = [(12, s * 50, 196 + TORSO + 112) for s in (-1, 1)]
        legs = [(0, s * 22, 14) for s in (-1, 1)]
    things = [(add(middle, (20 if lowered else -200, 0, 0)), log(view, middle))]
    shapes = figure(view, body, hands, legs, things=things, order={"arm-1": 60, "arm1": 60})
    shapes = on_floor(smaller(shapes, 0.72), view, (-90, 120), (-190, 190), 0.72)
    return shapes + up_down(418, lowered, 250)


def big_bell(middle, turn, half=44, radius=33):
    """An oversized dumbbell with a thick handle and round heads."""
    ends = [at(middle, turn + side, half) for side in (0, 180)]
    return [
        line(ends, 17, WEIGHT),
        *(dot(end, radius, WEIGHT) for end in ends),
    ]


def circus_bell(lowered):
    """From between the feet with both hands to the shoulder, then with one arm over
    the head."""
    if lowered:
        hip, lean = (142, 280), 14
        hand = (232, 364)
        middle, turn = (232, 370), 0
        legs = leg(hip, (186, 386))
        free = []
    else:
        hip, lean = (200, 205), 94
        shoulder = at(hip, lean, TORSO)
        hand = at(shoulder, 84, ARM)
        middle, turn = at(hand, 90, 2), 0
        legs = leg(hip, (196, 386))
        elbow = at(shoulder, -34, 62)
        free = [line([shoulder, elbow, at(elbow, -60, 60)], 20, FIGURE)]
    shapes = draw(
        pose(hip, lean, hand, legs, elbow=-1, hollow=True),
        [*free, *big_bell(middle, turn)],
        front=[dot(hand, 11, FIGURE)],
    )
    return smaller(shapes, 0.76) + up_down(370, lowered, 220)


def crucifix(_):
    """Held: straight arms out to the sides with a hammer in each hand."""
    x, low = 230, 198
    y = low - TORSO
    arms = front_arms(x, y, (SIDE, 0), 1)
    held = []
    for *_, (hx, hy) in arms:
        held += [
            line([(hx, hy + 34), (hx, hy - 78)], 15, CARD),
            line([(hx, hy + 34), (hx, hy - 78)], 7, WEIGHT),
            line([(hx - 15, hy - 78), (hx + 15, hy - 78)], 32, CARD),
            line([(hx - 15, hy - 78), (hx + 15, hy - 78)], 24, WEIGHT),
        ]
    return smaller(front((x, low), arms, near=held), 0.86) + clock((384, 300))


SIDE = 38 + ARM - 0.5


# Stairs


def power_stairs(lowered):
    """A block of plates with a handle, held between the legs: from the floor up onto
    the first stair, one after the other."""
    stairs = [
        bar(258, 316, 90, 88, 3, SUPPORT),
        bar(340, 228, 110, 176, 3, SUPPORT),
    ]
    if lowered:
        hip, lean = (126, 266), 46
        hand = (206, 290)
    else:
        hip, lean = (160, 210), 100
        shoulder = at(hip, lean, TORSO)
        hand = at(shoulder, -46, ARM)
    low = (hand[0] + (12 if lowered else 38), 392 if lowered else 306)
    turn = -math.degrees(math.atan2(low[1] - hand[1], low[0] - hand[0]))
    top = at(low, turn + 180, 78)
    corners = [
        at(end, turn + side, 26) for end, side in ((top, 90), (low, 90), (low, 270), (top, 270))
    ]
    block = [line([*corners, corners[0]], 6, WEIGHT), ("polygon", WEIGHT, corners, 0)]
    shapes = draw(
        pose(hip, lean, hand, leg(hip, (156, 386)), elbow=-1, hollow=True),
        [*stairs, line([hand, top], 9, WEIGHT), *block],
        front=[dot(hand, 11, FIGURE)],
    )
    return smaller(shapes, 0.86) + up_down(60, lowered, 230)


MOVEMENTS = drawn(
    atlas_stones,
    atlas_stone_trainer,
    sandbag_load,
    keg_load,
    tire_flip,
    backward_drag,
    bear_crawl_sled_drags,
    forward_drag_with_press,
    rickshaw_deadlift,
    rickshaw_carry,
    car_deadlift,
    yoke_walk,
    conans_wheel,
    log_lift,
    circus_bell,
    crucifix,
    power_stairs,
)
