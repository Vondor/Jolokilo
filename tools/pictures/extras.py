# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Parts that came later than parts.py: chains and bands on a barbell, a ball, a
figure from the front that bends or lies on its side, and the half-front view.
"""

import math

from .parts import (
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
    Load,
    at,
    bar,
    curve,
    dot,
    fold,
    front_legs,
    front_limbs,
    line,
)

ARM = UPPER_ARM + FOREARM - 0.1  # a straight arm
STANDING = (198, 203.05)  # the hip over the ankle (200, 386)


def limb(hip, thigh, shin, foot=75):
    """A leg by the angles of thigh and shin; the foot is turned from the shin."""
    knee = at(hip, thigh, THIGH)
    ankle = at(knee, shin, SHIN)
    return Leg(knee, ankle, at(ankle, shin + foot, FOOT))


def moved(shapes, dx, dy=0):
    """The same picture further to one side, on the same floor."""

    def place(point):
        return (point[0] + dx, point[1] + dy)

    result = [shapes[0]]
    for kind, ink, points, size in shapes[1:]:
        if kind == "bar":
            points = (*place(points), *points[2:])
        else:
            points = place(points) if kind == "dot" else [place(point) for point in points]
        result.append((kind, ink, points, size))
    return result


# What hangs on a bar


def grip(shapes):
    """The end of the bar in a picture from the side: its small light dot."""
    return next(
        place
        for kind, ink, place, size in shapes[::-1]
        if kind == "dot" and ink == CARD and size < 7.5
    )


def cord(points, width=5):
    """A band or a cable in front of the body."""
    return [line(points, width + 7, CARD), line(points, width, WEIGHT)]


def before_figure(shapes, things):
    """Behind the figure, but in front of the plate."""
    first = next(i for i, shape in enumerate(shapes) if shape[1] == CARD)
    return [*shapes[:first], *things, *shapes[first:]]


def bands_on(shapes, y, spread=48):
    """Two bands from the end of the bar to the height y; they run behind the
    figure, so that head, arms and legs stay whole."""
    x, high = grip(shapes)
    return before_figure(shapes, cord([(x - spread, y), (x, high), (x + spread, y)], 6))


def chain(hand, floor=398, heap=True):
    """Links that hang from the hand or the bar; the last ones lie on the floor."""
    x, y = hand
    links = [(x, floor - 5 - 11 * i) for i in range(int((floor - 5 - y) / 11) + 1)]
    lying = [(x + dx, floor - 5) for dx in (-22, -11, 11, 22)] if heap else []
    return [
        line([(x, y), (x, floor - 5)], 15, CARD),
        *(dot(place, 8, CARD) for place in lying),
        *(dot(place, 4.6, WEIGHT) for place in [*lying, *links]),
    ]


def hanging_chain(top, end, length):
    """The same links between two points; if they are nearer than its `length`, the
    chain hangs down between them."""

    def sagging(low):
        """Points on a curve that goes straight down from both ends."""
        corners = top, (top[0], low), (end[0], low), end
        shares = [i / 60 for i in range(61)]
        weights = [((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t**2 * (1 - t), t**3) for t in shares]
        return [
            tuple(sum(w * corner[k] for w, corner in zip(row, corners)) for k in (0, 1))
            for row in weights
        ]

    low = end[1]
    while sum(map(math.dist, sagging(low), sagging(low)[1:])) < length - 1:
        low += 2
    links, walked = [top], 0
    path = sagging(low)
    for one, other in zip(path, path[1:]):
        walked += math.dist(one, other)
        if walked >= 11:
            links.append(other)
            walked = 0
    return [line(links, 15, CARD), *(dot(place, 4.6, WEIGHT) for place in links)]


def rack(left=92, right=304, top=16):
    """Two posts and the beam above."""
    return [
        line([(left, 398), (left, top), (right, top), (right, 398)], 10, SUPPORT),
    ]


def behind_all(shapes, things):
    return [shapes[0], *things, *shapes[1:]]


def ball(middle, radius=24):
    return [dot(middle, radius + 5, CARD), dot(middle, radius, WEIGHT)]


def bare_bar(hand):
    """A bar without plates, seen from its end."""
    return Load([], [], [dot(hand, 13, CARD), dot(hand, 9, WEIGHT)])


def bare_bar_along(middle, angle=0, half=140):
    """The same bar in its whole length, with the thicker ends for the plates."""
    ends = [(at(middle, angle + turn, half), at(middle, angle + turn, half - 38)) for turn in (180, 0)]
    return [
        line([ends[0][0], ends[1][0]], 8, WEIGHT),
        *(line(end, 13, WEIGHT) for end in ends),
    ]


# A kettlebell at the shoulder: the fist close to the collar bone, the elbow down
# at the ribs, and the ball on the outside of the forearm, not hanging in front.


def bell_at_shoulder(hand, side=1):
    """`side` 1 or -1 is where the ball lies, seen from the hand."""
    x, y = hand
    ball = (x + side * 25, y + 25)
    handle = [(x + side * 24, y + 6), (x + side * 2, y - 9), (x - side * 9, y + 3), (x + side * 6, y + 26)]
    return [
        line(handle, 16, CARD),
        dot(ball, 27, CARD),
        line(handle, 7, WEIGHT),
        dot(ball, 22, WEIGHT),
        dot((x - side * 3, y - 2), 9, FIGURE),
    ]


def racked(hip, lean):
    """From the side: the hand, and the side to which the elbow bends."""
    x, y = at(hip, lean, TORSO)
    return (x + 25, y - 8), -1


def bells_at_shoulders(bells=1):
    """The load for the hand of `racked`; the far one of two shows in front."""

    def load(hand):
        far = bell_at_shoulder((hand[0] + 20, hand[1] - 10)) if bells == 2 else []
        return Load(far, [], bell_at_shoulder(hand))

    return load


def racked_arm(x, y, side):
    """From the front, with the shoulders at the height y."""
    shoulder, hand = (x + side * SHOULDERS, y), (x + side * 20, y + 3)
    return [shoulder, fold(shoulder, hand, side), hand]


def free_arm(shoulder, hand, side=1):
    """The arm that doesn't lift, from the side, for `near` in `draw`: its hand lies on
    a leg, at the waist or on a bench, so that one sees it is only one arm that works."""
    arm = [shoulder, fold(shoulder, hand, side), hand]
    return [line(arm, 28, CARD), line(arm, 20, FIGURE)]


def mirrored(shapes, x):
    """The same shapes, left and right changed around the middle line x."""

    def place(point):
        return (2 * x - point[0], point[1])

    return [
        (kind, ink, place(points) if kind == "dot" else [place(point) for point in points], size)
        for kind, ink, points, size in shapes
    ]


# From the front, bending at the waist


def bending(x, low, tilt, arms, legs=None, feet=22, behind=(), over=(), waist=18):
    """Standing, seen from the front; the trunk leans by `tilt` degrees to the side
    (more than 0: to the left). `arms` gives for each side, left first, the elbow
    and the hand from the shoulder: a function of the shoulder."""
    pivot = (x, low - waist)

    def turned(dx, dy):
        return at(pivot, math.degrees(math.atan2(dy, dx)) + tilt, math.hypot(dx, dy))

    top = TORSO - waist
    half = [(13, top + 19), (36, top + 10), (45, top - 8), (31, 22)]
    hips = [(31, low + 8), (16, low + 18)]
    right = [turned(*point) for point in half] + [(x + dx, y) for dx, y in hips]
    left = [turned(-dx, dy) for dx, dy in half] + [(x - dx, y) for dx, y in hips]
    shoulders = [turned(side * SHOULDERS, top) for side in (-1, 1)]
    limbs = [[shoulder, *arm(shoulder)] for shoulder, arm in zip(shoulders, arms)]
    head = turned(0, top + NECK)
    return [
        FLOOR,
        *behind,
        *front_limbs(legs or front_legs(x, low, feet), 24),
        curve([*right, *left[::-1]], FIGURE),
        *front_limbs(limbs, 20),
        line(shoulders, 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *(over(*[arm[-1] for arm in limbs]) if callable(over) else over),
    ]


def reaching(hand, side):
    """An arm to the point `hand`; `side` 1 or -1 is where the elbow is."""
    return lambda shoulder: (fold(shoulder, hand, side), hand)


class View:
    """Half from the front and a little from above. A point has three numbers: how
    far `ahead` of the middle of the body, `aside` (more than 0: to the left hand,
    the right of the picture) and `up` from the floor. With a `turn` of 0 the figure
    is seen from the side, with 90 from the front."""

    def __init__(self, x, y, turn=55, tilt=12):
        self.x, self.y = x, y
        self.turn, self.tilt = math.radians(turn), math.radians(tilt)

    def __call__(self, point):
        ahead, aside, up = point
        near = ahead * math.sin(self.turn) - aside * math.cos(self.turn)
        across = ahead * math.cos(self.turn) + aside * math.sin(self.turn)
        return (
            self.x + across,
            self.y - up * math.cos(self.tilt) + near * math.sin(self.tilt),
        )

    def limb(self, points, width):
        return front_limbs([[self(point) for point in points]], width)


def space_joint(start, end, first, second, towards):
    """The elbow or knee between two points in space, on the side of `towards`."""
    way = [b - a for a, b in zip(start, end)]
    distance = math.hypot(*way)
    if not abs(first - second) < distance <= first + second:
        raise ValueError(f"no limb of {first} + {second} spans {distance:.1f}")
    way = [part / distance for part in way]
    along = (first**2 - second**2 + distance**2) / (2 * distance)
    out = math.sqrt(max(0, first**2 - along**2))
    share = sum(a * b for a, b in zip(way, towards))
    side = [b - share * a for a, b in zip(way, towards)]
    length = math.hypot(*side)
    return tuple(a + along * b + out * c / length for a, b, c in zip(start, way, side))


def turned(angle, ahead, aside, up):
    """A point turned around the spine, more than 0 to the right of the picture."""
    turn = math.radians(angle)
    return (
        ahead * math.cos(turn) - aside * math.sin(turn),
        ahead * math.sin(turn) + aside * math.cos(turn),
        up,
    )


def standing_in_space(
    view,
    hands,
    twist=0,
    elbows=((0, -1, -1), (0, 1, -1)),
    stance=20,
    behind=(),
    over=(),
):
    """Standing, the shoulders turned by `twist` against the hips. The
    left hand, which is nearer to the viewer, comes first."""
    low = SHIN + THIGH - 0.5 + 18
    top = low + TORSO
    legs = []
    for side in (1, -1):
        hip = (0, side * 16, low)
        foot = (0, side * stance, 18)
        reach = math.hypot(*[a - b for a, b in zip(hip, foot)])
        knee = (
            space_joint(hip, foot, THIGH, SHIN, (1, 0.2 * side, 0))
            if reach < 183
            else (0, side * (16 + (stance - 16) / 2), 18 + SHIN)
        )
        legs.append([hip, knee, foot, (FOOT * 0.9, foot[1] + side * 6, 10)])
    half = [(top + 19, 13, 1), (top + 10, 36, 1), (top - 8, 45, 1), (low + 40, 31, 0.5)]
    low_half = [(low - 8, 31, 0), (low - 18, 16, 0)]
    right = [turned(twist * share, 0, aside, up) for up, aside, share in half + low_half]
    left = [turned(twist * share, 0, -aside, up) for up, aside, share in half + low_half]
    pairs = []
    for (_, aside, _), one, other in zip(half + low_half, right, left):
        # A trunk turned to the viewer's side is still as deep as it is.
        (x, y), (u, v) = view(one), view(other)
        middle, wide = (x + u) / 2, max(abs(x - u) / 2, 0.62 * aside)
        wide = math.copysign(wide, x - u)
        pairs.append(((middle + wide, y), (middle - wide, v)))
    body = [one for one, _ in pairs] + [other for _, other in pairs[::-1]]
    shoulders = [turned(twist, 0, side * SHOULDERS, top) for side in (-1, 1)]
    arms = [
        [shoulder, space_joint(shoulder, hand, UPPER_ARM, FOREARM, elbow), hand]
        for shoulder, hand, elbow in zip(shoulders, hands, elbows)
    ]
    head = view((3, 0, top + NECK))
    return [
        FLOOR,
        *behind,
        *view.limb(legs[0], 24),
        line([*body, body[0]], 10, CARD),
        curve(body, FIGURE),
        *view.limb(legs[1], 24),
        line([view(shoulder) for shoulder in shoulders], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *view.limb(arms[1], 20),
        *view.limb(arms[0], 20),
        *over,
    ]


def tower_beside(x, height, lifted, side=1, top=60, foot=400):
    """A tower beside the figure with its pulley at `height`: what is behind the
    figure, and the pulley, from which the cable starts. `foot` is where it stands."""
    pulley = (x - side * 30, height)
    lowest = foot - (20 if height < 250 else 70)
    return [
        line([(x, top), (x, foot)], 10, SUPPORT),
        line([(x, height), pulley], 10, SUPPORT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
        *(bar(x - 24, lowest - 17 * i - lifted, 48, 14, 3, WEIGHT) for i in range(4)),
    ], pulley
