# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A figure in space, for movements that neither the side nor the front can show:
turns, arms that open to the sides, and positions seen from above.

A point has three numbers, as in `extras.View`: `ahead`, `aside` (more than 0: to
the left hand of a figure that looks ahead) and `up` from the floor. `View` says
from where it is seen; what is nearer to the viewer is painted later.
"""

import itertools
import math

from .extras import ARM, space_joint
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
    bar,
    curve,
    dot,
    front_limbs,
    line,
)

LEG = THIGH + SHIN - 0.1
# How far along the spine, half as wide and half as deep, from the hip up.
LEVELS = [
    (-18, 16, 12), (-8, 31, 20), (40, 31, 19), (52, 34, 19), (94, 45, 20), (112, 36, 15),
    (119, 13, 9),
]


def add(*points):
    return tuple(map(sum, zip(*points)))


def times(point, share):
    return tuple(share * part for part in point)


def away(start, end):
    return tuple(b - a for a, b in zip(start, end))


def unit(point):
    return times(point, 1 / math.hypot(*point))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def mix(one, other, angle):
    """`one` turned towards `other` by `angle`; both are at a right angle."""
    turn = math.radians(angle)
    return add(times(one, math.cos(turn)), times(other, math.sin(turn)))


def to(start, end, longest):
    """`end`, or the point on the way to it that a straight limb still reaches."""
    way = away(start, end)
    far = math.hypot(*way)
    return end if far <= longest else add(start, times(way, longest / far))


def nearness(view, point):
    ahead, aside, up = point
    near = ahead * math.sin(view.turn) - aside * math.cos(view.turn)
    return near * math.cos(view.tilt) + up * math.sin(view.tilt)


class Trunk:
    """From the middle of the hips. `lean` is the angle of the spine: 90 stands, 180
    lies on the back with the head behind, 0 is bent forward or face down. Above the
    waist it can `curl` forward, go to the `side` (more than 0: left) and `twist`
    (more than 0: the left shoulder comes forward)."""

    def __init__(self, hip, lean=90, curl=0, side=0, twist=0, heading=0, roll=0):
        self.hip = hip
        turn = math.radians(heading)
        forward, left = (math.cos(turn), math.sin(turn), 0), (-math.sin(turn), math.cos(turn), 0)
        up = mix(forward, (0, 0, 1), lean)
        out = mix(forward, (0, 0, 1), lean - 90)
        self.low = up, mix(out, left, -roll), mix(left, out, roll)
        up, out, left = self.low
        up, out = mix(up, out, curl), mix(out, up, -curl)
        up, left = mix(up, left, side), mix(left, up, -side)
        out, left = mix(out, left, -twist), mix(left, out, twist)
        self.high = up, out, left

    def __call__(self, along, aside=0, out=0):
        half = TORSO / 2
        if along <= half:
            up, front, left = self.low
            return add(self.hip, times(up, along), times(front, out), times(left, aside))
        up, front, left = self.high
        return add(
            self.hip,
            times(self.low[0], half),
            times(up, along - half),
            times(front, out),
            times(left, aside),
        )

    def shoulder(self, side):
        return self(TORSO, side * SHOULDERS)

    def head(self):
        return self(TORSO + NECK, 0, 3)


def hull(points):
    """The outline around points on the sheet."""
    points = sorted(set(points))

    def half(run):
        kept = []
        for point in run:
            while len(kept) > 1 and (
                (kept[-1][0] - kept[-2][0]) * (point[1] - kept[-2][1])
                - (kept[-1][1] - kept[-2][1]) * (point[0] - kept[-2][0])
                <= 0
            ):
                kept.pop()
            kept.append(point)
        return kept[:-1]

    return half(points) + half(points[::-1])


def outline(points, count=16):
    """The hull with evenly spread points, so that the data stay small."""
    ring = hull(points)
    ring.append(ring[0])
    whole = sum(map(math.dist, ring, ring[1:]))
    result, walked, i = [], 0, 0
    for step in range(count):
        goal = whole * step / count
        while walked + math.dist(ring[i], ring[i + 1]) < goal:
            walked += math.dist(ring[i], ring[i + 1])
            i += 1
        share = (goal - walked) / math.dist(ring[i], ring[i + 1])
        result.append(tuple(a + (b - a) * share for a, b in zip(ring[i], ring[i + 1])))
    return result


def trunk_shapes(view, trunk):
    def ring(level):
        along, wide, deep = level
        return [
            view(trunk(along, wide * math.cos(turn), deep * math.sin(turn)))
            for turn in (math.tau * i / 16 for i in range(16))
        ]

    halves = [
        outline([point for level in part for point in ring(level)])
        for part in (LEVELS[:4], LEVELS[2:])
    ]
    shoulders = [view(trunk.shoulder(side)) for side in (-1, 1)]
    return [
        *(line([*points, points[0]], 10, CARD) for points in halves),
        *(curve(points, FIGURE) for points in halves),
        line(shoulders, 22, FIGURE),
    ]


def arm_of(trunk, side, hand, pole):
    """`hand` is a point or a function of the shoulder; the elbow bends to `pole`."""
    shoulder = trunk.shoulder(side)
    hand = to(shoulder, hand(shoulder) if callable(hand) else hand, ARM)
    if math.dist(shoulder, hand) > ARM - 0.5:
        middle = add(shoulder, times(away(shoulder, hand), UPPER_ARM / ARM))
        return [shoulder, middle, hand]
    return [shoulder, space_joint(shoulder, hand, UPPER_ARM, FOREARM, pole), hand]


def leg_of(trunk, side, foot, pole, toes):
    hip = trunk(0, side * 16)
    foot = to(hip, foot(hip) if callable(foot) else foot, LEG)
    if math.dist(hip, foot) > LEG - 0.5:
        knee = add(hip, times(away(hip, foot), THIGH / LEG))
    else:
        knee = space_joint(hip, foot, THIGH, SHIN, pole)
    return [hip, knee, foot, add(foot, times(unit(toes), 0.9 * FOOT))]


def straight(*way):
    """A straight arm in this direction from the shoulder."""
    return lambda shoulder: add(shoulder, times(unit(way), ARM))


def straight_leg(*way):
    return lambda hip: add(hip, times(unit(way), LEG))


def figure(
    view,
    trunk,
    hands,
    feet,
    elbows=((0, -1, -1), (0, 1, -1)),
    knees=((1, -0.2, 0), (1, 0.2, 0)),
    toes=((1, -0.2, -0.3), (1, 0.2, -0.3)),
    held=lambda side, hand: [],
    things=(),
    order=None,
):
    """All parts, the nearest last. Arms and legs come right first. `held` gives what
    a hand holds; `things` are pairs of nearness (a point) and shapes; `order` moves a
    part, "head", "arm-1", "leg1" and so on, nearer to the viewer or farther away."""
    order = order or {}
    parts = [("trunk", trunk(60), trunk_shapes(view, trunk))]
    for i, side in enumerate((-1, 1)):
        arm = arm_of(trunk, side, hands[i], elbows[i])
        middle = times(add(arm[1], arm[2]), 0.5)
        seen = [view(point) for point in arm]
        shapes = [*front_limbs([seen], 20), dot(seen[-1], 11, FIGURE), *held(side, seen[-1])]
        parts.append((f"arm{side}", middle, shapes))
        leg = leg_of(trunk, side, feet[i], knees[i], toes[i])
        middle = times(add(leg[1], leg[2]), 0.5)
        parts.append((f"leg{side}", middle, front_limbs([[view(p) for p in leg]], 24)))
    head = view(trunk.head())
    parts.append(("head", trunk.head(), [dot(head, 29, CARD), dot(head, 24, FIGURE)]))
    ranked = [(nearness(view, point) + order.get(name, 0), shapes) for name, point, shapes in parts]
    ranked += [(nearness(view, point), list(shapes)) for point, shapes in things]
    ranked.sort(key=lambda part: part[0])
    return [FLOOR, *(shape for _, shapes in ranked for shape in shapes)]


# Things in space


def flat(view, corners, ink=SUPPORT, width=10):
    """A pad or a board by its corners."""
    points = [view(corner) for corner in corners]
    return [line([*points, points[0]], width, ink), ("polygon", ink, points, 0)]


def pad(view, trunk, start, end, half=26, below=30):
    """A bench along the trunk, below the back."""
    return flat(
        view,
        [
            trunk(along, aside, -below)
            for along, aside in ((start, half), (end, half), (end, -half), (start, -half))
        ],
    )


def on_floor(shapes, view, ahead, aside, share=1, up=0):
    """The same picture on a piece of floor instead of the line.

    Seen from above, a line behind or below the body says nothing about the ground,
    and the figure seems to fly. The piece of floor lies in the same space as the
    figure, between two distances `ahead` and two `aside`, so what stands on the
    height `up` touches it. It replaces the first shape, the line. `share` is that
    of `smaller`, if the picture went through it. Benches, boxes and posts have the
    colour of the floor and get a light rim."""
    corners = [view((ahead[a], aside[b], up)) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]
    corners = [(230 + (x - 230) * share, 404 + (y - 404) * share) for x, y in corners]
    result = [("polygon", SUPPORT, corners, 0)]
    for ink, run in itertools.groupby(shapes[1:], lambda shape: shape[1]):
        run = list(run)
        if ink == SUPPORT:
            result += [rim for shape in run for rim in light_rim(shape)]
        result += run
    return result


def light_rim(shape, wide=4):
    kind, _, place, size = shape
    if kind == "line":
        return [line(place, size + 2 * wide, CARD)]
    if kind == "dot":
        return [dot(place, size + wide, CARD)]
    if kind in ("polygon", "curve"):
        return [line([*place, place[0]], 2 * wide, CARD)]
    x, y, width, height = place
    return [bar(x - wide, y - wide, width + 2 * wide, height + 2 * wide, size, CARD)]


def post(view, point, width=10):
    ahead, aside, _ = point
    return line([view(point), view((ahead, aside, 4))], width, SUPPORT)


def disc_at(place, radius=20):
    """A dumbbell seen from its end."""
    return [dot(place, radius + 5, CARD), dot(place, radius, WEIGHT), dot(place, 7, CARD)]


def handle_at(place):
    return [dot(place, 14, CARD), dot(place, 10, WEIGHT)]




def round_plate(view, middle, one, other, radius=30):
    """A weight plate in the plane of two directions, seen at any angle."""
    rim = [
        view(add(middle, times(one, radius * math.cos(a)), times(other, radius * math.sin(a))))
        for a in (math.tau * i / 12 for i in range(12))
    ]
    return [line([*rim, rim[0]], 16, CARD), line([*rim, rim[0]], 7, WEIGHT), curve(rim, WEIGHT)]
