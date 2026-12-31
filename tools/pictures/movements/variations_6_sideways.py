# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sixth round, jumps and steps to the side: worked out in space and seen from the
front, a little from above. In the air the feet are clearly above the floor."""

import math

from ..extras import View
from ..parts import CARD, SUPPORT, drawn, line, moving, smaller
from ..space import Trunk, add, figure, hull, on_floor, straight_leg

# Things on the floor


def solid(view, corners, edges=()):
    """A thing with flat sides: its outline and the edges that one sees."""
    outline = hull([view(corner) for corner in corners])
    return [
        line([*outline, outline[0]], 6, SUPPORT),
        ("polygon", SUPPORT, outline, 0),
        *(line([view(point) for point in edge], 4, CARD) for edge in edges),
    ]


def cuboid(view, middle, deep, wide, high, low=0):
    """A box; the front edges of its top are light."""
    ahead, aside = middle
    x, y = (ahead - deep / 2, ahead + deep / 2), (aside - wide / 2, aside + wide / 2)
    corners = [(a, b, h) for a in x for b in y for h in (low, high)]
    corner = (x[1], y[0], high)
    edges = [[corner, (x[1], y[1], high)]]
    if view.turn < 1.4:  # also seen from its side
        edges += [[corner, (x[0], y[0], high)], [corner, (x[1], y[0], low)]]
    return solid(view, corners, edges)


def cone_at(view, ahead, aside, high=62):
    def ring(radius, up):
        return [
            view((ahead + radius * math.cos(turn), aside + radius * math.sin(turn), up))
            for turn in (math.tau * i / 12 for i in range(12))
        ]

    foot, body = hull(ring(25, 3)), hull(ring(14, 6) + ring(4, high))
    return [("polygon", SUPPORT, foot, 0), ("polygon", SUPPORT, body, 0)]


# The figure


def seen(x=230, y=386, turn=90, tilt=12):
    return View(x, y, turn, tilt)


def arms_of(body, right, left):
    """Each hand from its shoulder: ahead, aside, up."""
    return [add(body.shoulder(side), way) for side, way in zip((-1, 1), (right, left))]


BACK_AND_FRONT = (-46, -26, -66), (64, 10, -24)
OUT = (30, -72, -46), (30, 72, -46)
UP = (40, -58, 30), (40, 58, 30)


def person(view, hip, feet, hands=OUT, lean=84, side=0, things=(), knees=None, order=None):
    body = Trunk(hip, lean, 0, side)
    return figure(
        view,
        body,
        arms_of(body, *hands),
        feet,
        ((-0.6, -1, -0.6), (-0.6, 1, -0.6)),
        knees or ((1, -0.35, 0.1), (1, 0.35, 0.1)),
        things=things,
        order=order,
    )


def feet_at(aside, up=14, apart=20, ahead=6):
    return [(ahead, aside - apart, up), (ahead, aside + apart, up)]


def squatting(view, aside, things=(), up=14):
    """Ready to jump on both feet."""
    return person(
        view,
        (-26, aside, up + 124),
        feet_at(aside, up),
        ((-40, -40, -80), (-40, 40, -80)),
        62,
        things=things,
    )


def to_side(start, end, high=60):
    """The way over something, from the left to the right of the picture."""
    middle = (start[0] + end[0]) / 2
    return moving(
        [
            (start[0], start[1]),
            (start[0] + 0.22 * (middle - start[0]) * 2, start[1] - 0.75 * high),
            (middle, start[1] - high),
            (end[0] - 0.22 * (end[0] - middle) * 2, end[1] - 0.75 * high),
            end,
        ],
        True,
    )


# Both feet


def lateral_cone_hops(lowered):
    """With both feet sideways over one cone after the other."""
    view = seen()
    if lowered:
        shapes = squatting(view, -128)
        way = to_side((160, 190), (262, 190), 44)
    else:
        shapes = person(view, (-20, 0, 236), feet_at(0, 108, 14), UP, 76)
        way = moving([(74, 200), (134, 200)], True)
    cones = [*cone_at(view, 0, 0), *cone_at(view, 0, 170)]
    return smaller([shapes[0], *cones, *shapes[1:]], 0.8) + way


def side_standing_long_jump(lowered):
    """From both feet as far to the side as possible."""
    view = seen()
    if lowered:
        shapes = squatting(view, -112)
        way = to_side((226, 200), (346, 200), 44)
    else:
        hip = (-10, 60, 200)
        body = Trunk(hip, 84, 0, -16)
        shapes = figure(
            view,
            body,
            arms_of(body, *UP),
            [(0, -52, 58), (0, -14, 46)],
            ((-0.6, -1, -0.6), (-0.6, 1, -0.6)),
            ((1, -0.35, 0.1), (1, 0.1, 0.1)),
        )
        way = moving([(70, 230), (140, 230)], True)
    return smaller(shapes, 0.86) + way


def lateral_box_jump(lowered):
    """From beside the box with both feet onto it."""
    view = seen(tilt=14)
    case = [((-40, 90, 20), cuboid(view, (0, 90), 110, 120, 84))]
    if lowered:
        body = Trunk((-20, -84, 152), 66)
        shapes = figure(
            view,
            body,
            arms_of(body, (-40, -40, -80), (-40, 40, -80)),
            feet_at(-84),
            ((-0.6, -1, -0.6), (-0.6, 1, -0.6)),
            ((1, -0.35, 0.1), (1, 0.35, 0.1)),
            things=case,
        )
        way = to_side((190, 170), (300, 170), 40)
    else:
        shapes = person(view, (-26, 90, 222), feet_at(90, 98), OUT, 66, things=case)
        way = moving([(120, 270), (124, 222), (144, 186), (176, 168)], True)
    return smaller(shapes, 0.76) + way


# One foot


def lateral_bound(lowered):
    """From one leg far to the side; one lands on the other leg and goes back."""
    view = seen()
    if lowered:
        hip = (-24, -86, 136)
        body = Trunk(hip, 62)
        feet = [(8, -104, 14), (-62, -40, 66)]
        shapes = figure(
            view,
            body,
            arms_of(body, *BACK_AND_FRONT),
            feet,
            ((-0.6, -1, -0.6), (-0.6, 1, -0.6)),
            ((1, -0.35, 0), (1, 0.2, -0.6)),
        )
        way = to_side((236, 200), (350, 200), 44)
    else:
        hip = (0, 30, 206)
        body = Trunk(hip, 80, 0, -8)
        feet = [straight_leg(0, -0.86, -0.72), (20, 104, 92)]
        shapes = figure(
            view,
            body,
            arms_of(body, *OUT),
            feet,
            ((-0.6, -1, -0.6), (-0.6, 1, -0.6)),
            ((1, -0.3, 0), (0.8, 0.9, 0.3)),
        )
        way = moving([(40, 200), (104, 200)], True)
    return smaller(shapes, 0.86) + way


def single_leg_lateral_hop(lowered):
    """On one leg sideways over the cone and back again."""
    view = seen()
    if lowered:
        hip = (-16, -110, 160)
        feet = [(-80, -122, 92), (6, -92, 14)]
        way = to_side((186, 180), (290, 180), 44)
    else:
        hip = (-10, 0, 240)
        feet = [(-80, -16, 172), (6, 14, 86)]
        way = moving([(74, 200), (134, 200)], True)
    body = Trunk(hip, 74)
    shapes = figure(
        view,
        body,
        arms_of(body, *OUT),
        feet,
        ((-0.6, -1, -0.6), (-0.6, 1, -0.6)),
        ((0.5, -0.4, -1), (1, 0.3, 0.1)),
    )
    return smaller([shapes[0], *cone_at(view, 0, 0), *shapes[1:]], 0.8) + way


def side_hop_sprint(lowered):
    """Sideways over the cone and back, and from the last landing a sprint forward."""
    view = seen(200, 380, 52, 16)
    if lowered:
        shapes = person(view, (-20, 0, 226), feet_at(0, 100, 14), UP, 74)
        shapes = [shapes[0], *cone_at(view, 0, 0), *shapes[1:]]
        way = to_side((310, 84), (394, 84), 34)
    else:
        hip = (130, 0, 176)
        body = Trunk(hip, 66)
        feet = [(196, -16, 92), (40, 16, 20)]
        shapes = figure(
            view,
            body,
            arms_of(body, (58, 0, -44), (-60, 20, -56)),
            feet,
            ((-0.6, -0.6, -1), (-0.6, 0.6, -1)),
            ((1, -0.1, 0.5), (1, 0.1, 0)),
        )
        shapes = [shapes[0], *cone_at(view, -60, 60), *shapes[1:]]
        way = moving([(342, 320), (404, 338)], True)
    shapes = on_floor(smaller(shapes, 0.84), view, (-80, 196), (-42, 80), 0.84)
    return shapes + way


def beside_box(view, side, case, hands=OUT):
    """One foot on the box, the other one on the floor beside it; `side` is where the
    figure stands."""
    hip = (-14, side * 86, 172)
    on_top, floor = (4, side * 22, 88), (4, side * 124, 14)
    feet = [floor, on_top] if side < 0 else [on_top, floor]
    body = Trunk(hip, 76)
    return figure(
        view,
        body,
        arms_of(body, *hands),
        feet,
        ((-0.6, -1, -0.6), (-0.6, 1, -0.6)),
        ((1, -0.35, 0.1), (1, 0.35, 0.1)),
        things=case,
    )


def side_to_side_box_shuffle(lowered):
    """From one side of the box to the other: the foot that was on the box is then on
    the floor."""
    view = seen(tilt=14)
    case = [((-60, 0, 20), cuboid(view, (0, 0), 110, 130, 74))]
    side = -1 if lowered else 1
    way = to_side((180, 90), (280, 90), 40)
    if not lowered:
        way = moving([(460 - x, y) for x, y in _arc((180, 90), (280, 90), 40)], True)
    return smaller(beside_box(view, side, case), 0.8) + way


def _arc(start, end, high):
    return to_side(start, end, high)[0][2]


def single_leg_stride_jump(lowered):
    """The foot on the box pushes straight up, the other knee comes high; one lands
    again as one stood."""
    view = seen(tilt=14)
    case = [((-60, 0, 20), cuboid(view, (0, 0), 110, 130, 74))]
    if lowered:
        shapes = beside_box(view, -1, case, ((-30, -40, -90), (-30, 40, -90)))
    else:
        hip = (0, -40, 326)
        body = Trunk(hip, 88)
        shapes = figure(
            view,
            body,
            arms_of(body, (24, -24, 110), (24, 24, 110)),
            [(88, -70, 258), (0, -10, 146)],
            ((-0.6, -1, 0), (-0.6, 1, 0)),
            ((1, -0.35, 0.4), (1, 0.1, 0.1)),
            things=case,
        )
    return smaller(shapes, 0.62) + moving([(380, 233), (380, 167)], not lowered)


def alternate_leg_diagonal_bound(lowered):
    """From one leg to the other, forward and to the side, across a line on the
    floor."""
    view = seen(230, 372, 82, 26)
    side = -1 if lowered else 1
    hip = (0, side * 70, 214)
    body = Trunk(hip, 78, 0, side * -6)
    up = (52, side * 104, 150)
    push = straight_leg(-0.55, -side * 0.62, -0.9)
    feet = [up, push] if side < 0 else [push, up]
    arms = (-46, -26, -66), (64, 10, -24)
    arms = arms if side > 0 else ((64, -10, -24), (-46, 26, -66))
    shapes = figure(
        view,
        body,
        arms_of(body, *arms),
        feet,
        ((-0.6, -0.8, -0.8), (-0.6, 0.8, -0.8)),
        ((1, -0.3, 0.5), (1, 0.3, 0.5)),
    )
    stripe = line([view((-190, 0, 0)), view((60, 0, 0))], 8, SUPPORT)
    way = to_side((150, 390), (300, 390), 26)
    if lowered:
        way = moving([(460 - x, y) for x, y in _arc((150, 390), (300, 390), 26)], True)
    shapes = smaller([shapes[0], stripe, *shapes[1:]], 0.86)
    return on_floor(shapes, view, (-230, 75), (-190, 190), 0.86) + way


def carioca_quick_step(lowered):
    """Quickly to the side: one foot crosses behind the other, then its knee comes
    straight up."""
    view = seen(y=379, tilt=16)
    hip = (0, 0, 196)
    body = Trunk(hip, 88)
    if lowered:
        feet = [(-46, 62, 14), (30, 4, 14)]
        arms = (20, -88, -24), (20, 88, -24)
    else:
        feet = [(66, -16, 126), (0, 22, 14)]
        arms = (44, -70, 20), (44, 70, 20)
    shapes = figure(
        view,
        body,
        arms_of(body, *arms),
        feet,
        ((-0.4, -1, -0.6), (-0.4, 1, -0.6)),
        ((1, 0, 0.4), (1, 0.3, 0.1)),
    )
    return smaller(shapes, 0.9) + moving([(330, 330), (396, 330)], True)


MOVEMENTS = drawn(
    lateral_cone_hops,
    side_standing_long_jump,
    lateral_box_jump,
    lateral_bound,
    single_leg_lateral_hop,
    side_hop_sprint,
    side_to_side_box_shuffle,
    single_leg_stride_jump,
    alternate_leg_diagonal_bound,
    carioca_quick_step,
)
