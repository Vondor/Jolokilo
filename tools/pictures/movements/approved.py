# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The two pictures the maintainer approved as the style (D-006). Placed by hand.

The squat got the trunk with a hollow lower back later (D-039)."""

from ..parts import (
    ARROW,
    CARD,
    FIGURE,
    FLOOR,
    SUPPORT,
    WEIGHT,
    Load,
    back_shapes,
    bar,
    curve,
    dot,
    drawn,
    fold,
    line,
)


def arrow(lowered, dx=0, dy=0):
    x = 258 + dx
    start, end, tip = (150, 215, 1) if lowered else (215, 150, -1)
    start, end = start + dy, end + dy
    return [
        line([(x, start), (x, end)], 6, ARROW),
        ("polygon", ARROW, [(x - 12, end - 6 * tip), (x, end + 12 * tip), (x + 12, end - 6 * tip)], 0),
    ]


def hub_barbell(at):
    return Load([dot(at, 50, WEIGHT), dot(at, 17, CARD)], [], [dot(at, 7, CARD)])


def bench_press(lowered, load=hub_barbell, close=False, rail=False, neck=False):
    """With `close`, the elbows stay at the ribs instead of pointing at
    the viewer; on a `rail` the bar moves straight up; to the `neck` instead of the
    chest."""
    elbow, hand = ((196, 318), (196, 226)) if lowered else ((172, 205), (178, 138))
    shoulder = (166, 268)
    if neck:
        elbow, hand = ((170, 312), (142, 224)) if lowered else ((168, 205), (164, 138))
    if rail:  # the bar stays above the same place
        hand = (190, 226 if lowered else 149 if close else 140)
    elif close:
        hand = (212, 228) if lowered else (178, 147)
    if close:
        elbow = fold(shoulder, hand, -1)
    held = load(hand)
    body = [(140, 258), (170, 247), (215, 247), (262, 257), (306, 263),
            (320, 280), (306, 296), (150, 296), (137, 280)]
    return [
        FLOOR,
        line([(120, 318), (120, 400)], 10, SUPPORT),
        line([(290, 318), (290, 400)], 10, SUPPORT),
        bar(72, 298, 246, 20, 8, SUPPORT),
        *held.behind,
        dot((98, 271), 24, FIGURE),
        line([(306, 282), (388, 262), (388, 386), (410, 390)], 30, CARD),
        curve(body, FIGURE),
        line([(300, 280), (388, 264), (388, 388), (412, 391)], 24, FIGURE),
        *held.near,
        line([shoulder, elbow, hand], 33, CARD),
        line([shoulder, elbow, hand], 22, FIGURE),
        *held.front,
        *arrow(lowered, 52 if close or rail else 0),
    ]


def squat(lowered):
    ankle = (200, 386)
    if lowered:
        knee, hip, shoulder = (250, 311), (158, 332), (212, 246)
        head, barbell, elbow = (243, 206), (201, 246), (158, 282)
    else:
        knee, hip, shoulder = (206, 298), (198, 206), (209, 104)
        head, barbell, elbow = (222, 60), (198, 106), (166, 150)
    toes = (ankle[0] + 30, ankle[1] + 5)
    gap, back = back_shapes(hip, shoulder, hollow=True)
    return [
        FLOOR,
        dot(barbell, 50, WEIGHT),
        gap,
        line([ankle, knee, hip], 36, CARD),
        dot(head, 29, CARD),
        back,
        line([hip, knee], 28, FIGURE),
        line([knee, ankle, toes], 24, FIGURE),
        dot(head, 24, FIGURE),
        line([elbow, barbell], 29, CARD),
        line([elbow, barbell], 19, FIGURE),
        dot(barbell, 15, FIGURE),
        dot(barbell, 7, CARD),
        *arrow(lowered, 60, 60 if lowered else 10),
    ]


MOVEMENTS = drawn(
    bench_press,
    squat,
)
