# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The movement pictures: the project's own drawings, not traced from any picture.

Each exercise has two steps, each on a sheet of 460 x 430. A step is a list of
shapes, the later ones on top. An ink is a role, not a colour; the app decides
the colour (lib/pictures/picture_colours.dart). After a change run

    python3 tools/convert_pictures.py

To add an exercise, write a function that takes `lowered` (True for step 1)
and list it in MOVEMENTS under the exercise's permanent key.
"""

SHEET = (460, 430)

FIGURE, WEIGHT, SUPPORT, ARROW, CARD = "figure", "weight", "support", "arrow", "card"


def line(points, width, ink):
    return ("line", ink, points, width)


def dot(at, radius, ink):
    return ("dot", ink, at, radius)


def bar(x, y, width, height, radius, ink):
    return ("bar", ink, (x, y, width, height), radius)


def curve(points, ink):
    """A closed shape with rounded corners through all points."""
    return ("curve", ink, points, 0.17)


FLOOR = bar(20, 404, 420, 4, 2, SUPPORT)


def arrow(lowered, dx=0, dy=0):
    x = 258 + dx
    start, end, tip = (150, 215, 1) if lowered else (215, 150, -1)
    start, end = start + dy, end + dy
    return [
        line([(x, start), (x, end)], 6, ARROW),
        ("polygon", ARROW, [(x - 12, end - 6 * tip), (x, end + 12 * tip), (x + 12, end - 6 * tip)], 0),
    ]


def bench_press(lowered):
    elbow, hand = ((196, 318), (196, 226)) if lowered else ((172, 205), (178, 138))
    shoulder = (166, 268)
    body = [(140, 258), (170, 247), (215, 247), (262, 257), (306, 263),
            (320, 280), (306, 296), (150, 296), (137, 280)]
    return [
        FLOOR,
        line([(120, 318), (120, 400)], 10, SUPPORT),
        line([(290, 318), (290, 400)], 10, SUPPORT),
        bar(72, 298, 246, 20, 8, SUPPORT),
        dot(hand, 50, WEIGHT),
        dot(hand, 17, CARD),
        dot((98, 271), 24, FIGURE),
        line([(306, 282), (388, 262), (388, 386), (410, 390)], 30, CARD),
        curve(body, FIGURE),
        line([(300, 280), (388, 264), (388, 388), (412, 391)], 24, FIGURE),
        line([shoulder, elbow, hand], 33, CARD),
        line([shoulder, elbow, hand], 22, FIGURE),
        dot(hand, 7, CARD),
        *arrow(lowered),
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
    return [
        FLOOR,
        dot(barbell, 50, WEIGHT),
        line([hip, shoulder], 52, CARD),
        line([ankle, knee, hip], 36, CARD),
        dot(head, 29, CARD),
        line([hip, shoulder], 42, FIGURE),
        line([hip, knee], 28, FIGURE),
        line([knee, ankle, toes], 24, FIGURE),
        dot(head, 24, FIGURE),
        line([elbow, barbell], 29, CARD),
        line([elbow, barbell], 19, FIGURE),
        dot(barbell, 15, FIGURE),
        dot(barbell, 7, CARD),
        *arrow(lowered, 60, 60 if lowered else 10),
    ]


MOVEMENTS = {"bench_press": bench_press, "squat": squat}
