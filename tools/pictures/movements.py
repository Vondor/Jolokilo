# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The movement pictures: the project's own drawings, not traced from any picture.

Each exercise has two steps, each on a sheet of 460 x 430. A step is a list of
shapes, the later ones on top. An ink is a role, not a colour; the app decides
the colour (lib/pictures/picture_colours.dart). Green is what the weight moves:
plates, dumbbells, and the part of a machine that a person pushes. After a
change run

    python3 tools/convert_pictures.py

To add an exercise, write a function that takes `lowered` (True for step 1, the
weight down) and list it in MOVEMENTS under the exercise's permanent key. Say
where the hip, the feet and the hands are and how far the body leans; `pose`
finds the knees and elbows, so every limb keeps its length. Equipment is a
function of its own: a variation is the same movement with another `load`.

Angles are in degrees: 0 points right, 90 up.
"""

import math
from typing import NamedTuple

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


PLATE = 50  # radius


# The figure. Every length is that of the approved squat.
SHIN, THIGH, FOOT, TORSO, NECK = 90, 93, 30, 102, 46
UPPER_ARM, FOREARM = 62, 60


class Leg(NamedTuple):
    knee: tuple
    ankle: tuple
    toes: tuple


class Pose(NamedTuple):
    """Where the joints are; `legs` holds the far leg first."""

    head: tuple
    shoulder: tuple
    elbow: tuple
    hand: tuple
    hip: tuple
    legs: tuple


def at(start, angle, length):
    """The point `length` away from `start`."""
    turn = math.radians(angle)
    return (start[0] + length * math.cos(turn), start[1] - length * math.sin(turn))


def between(start, end, share):
    return tuple(a + (b - a) * share for a, b in zip(start, end))


def joint(start, end, first, second, side):
    """The knee or elbow between two points; `side` 1 or -1 is where it bends."""
    distance = math.dist(start, end)
    if not abs(first - second) < distance <= first + second:
        raise ValueError(f"no limb of {first} + {second} spans {distance:.1f}")
    along = (first**2 - second**2 + distance**2) / (2 * distance)
    out = side * math.sqrt(max(0, first**2 - along**2))
    x, y = ((end[k] - start[k]) / distance for k in (0, 1))
    return (start[0] + along * x + out * y, start[1] + along * y - out * x)


def leg(hip, ankle, foot=-9, side=1):
    return Leg(joint(hip, ankle, THIGH, SHIN, side), ankle, at(ankle, foot, FOOT))


def pose(hip, lean, hand, *legs, elbow=1, neck=None):
    """`lean` is the angle of the back, `neck` that of the head if it differs."""
    shoulder = at(hip, lean, TORSO)
    head = at(shoulder, lean if neck is None else neck, NECK)
    return Pose(head, shoulder, joint(shoulder, hand, UPPER_ARM, FOREARM, elbow), hand, hip, legs)


def hang(hip, lean, angle):
    """The hand at the end of a straight arm."""
    return at(at(hip, lean, TORSO), angle, UPPER_ARM + FOREARM - 0.1)


def draw(pose, behind=(), near=(), front=()):
    """The figure with things behind it, between body and arm, and in front."""
    limbs = [
        shape
        for knee, ankle, toes in pose.legs
        for shape in (
            line([pose.hip, knee, ankle], 34, CARD),
            line([pose.hip, knee], 28, FIGURE),
            line([knee, ankle, toes], 24, FIGURE),
        )
    ]
    arm = [pose.shoulder, pose.elbow, pose.hand]
    return [
        FLOOR,
        *behind,
        line([pose.hip, pose.shoulder], 52, CARD),
        dot(pose.head, 29, CARD),
        *limbs,
        line([pose.hip, pose.shoulder], 42, FIGURE),
        dot(pose.head, 24, FIGURE),
        *near,
        line(arm, 30, CARD),
        line(arm, 20, FIGURE),
        *front,
    ]


def smaller(shapes, share):
    """For a movement that needs more height: smaller, on the same floor."""

    def place(point):
        return (230 + (point[0] - 230) * share, 404 + (point[1] - 404) * share)

    small = [FLOOR]
    for kind, ink, points, size in shapes[1:]:
        if kind == "bar":
            points = (*place(points), points[2] * share, points[3] * share)
        else:
            points = place(points) if kind == "dot" else [place(point) for point in points]
        small.append((kind, ink, points, size * share))
    return small


# Equipment


class Load(NamedTuple):
    """What the hands hold, in the three layers of `draw`."""

    behind: list
    near: list
    front: list


def barbell(at, plate=PLATE):
    """Seen from its end: the plate behind the body, the end of the bar in front."""
    return Load([dot(at, plate, WEIGHT)], [], [dot(at, 7, CARD)])


def dumbbell(middle, angle=0):
    ends = [at(middle, angle + turn, 23) for turn in (0, 180)]
    heads = [[at(end, angle + turn, 11) for turn in (90, 270)] for end in ends]
    return Load(
        [],
        [
            *(line(head, 24, CARD) for head in heads),
            *(line(head, 14, WEIGHT) for head in heads),
            line(ends, 8, WEIGHT),
        ],
        [],
    )


def cable(pulley, load):
    """What the hands hold, pulled by a cable instead of its own weight."""
    return Load([line([pulley, load], 5, WEIGHT)], [], [dot(load, 7, WEIGHT)])


def bench(start, end, *legs, thick=20):
    """A pad along two points at any angle, on posts at the given x."""
    posts = [between(start, end, (x - start[0]) / (end[0] - start[0])) for x in legs]
    return [
        *(line([post, (post[0], 400)], 10, SUPPORT) for post in posts),
        line([start, end], thick, SUPPORT),
    ]


def lever(knee, pad):
    """The arm of a machine that turns with the knee, with its round pad."""
    return [
        line([knee, pad], 16, CARD),
        dot(pad, 18, CARD),
        line([knee, pad], 8, WEIGHT),
        dot(pad, 14, WEIGHT),
    ]


def tip(before, end):
    angle = -math.degrees(math.atan2(end[1] - before[1], end[0] - before[0]))
    return ("polygon", ARROW, [at(end, angle + turn, 12) for turn in (90, 0, 270)], 0)


def moving(points, forward):
    """The way of the weight, as an arrow in one direction or the other."""
    *_, before, end = points = points if forward else points[::-1]
    return [line(points, 6, ARROW), tip(before, end)]


def swing(centre, radius, start, end):
    """Points on part of a circle, for `moving`."""
    return [at(centre, start + (end - start) * i / 8, radius) for i in range(9)]


def arrow(lowered, dx=0, dy=0):
    x = 258 + dx
    start, end, tip = (150, 215, 1) if lowered else (215, 150, -1)
    start, end = start + dy, end + dy
    return [
        line([(x, start), (x, end)], 6, ARROW),
        ("polygon", ARROW, [(x - 12, end - 6 * tip), (x, end + 12 * tip), (x + 12, end - 6 * tip)], 0),
    ]


def up_down(x, lowered, middle=250):
    return moving([(x, middle + 33), (x, middle - 33)], not lowered)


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


def leg_press(lowered):
    """A sled on a slope of 45 degrees; the back stays on the pad."""
    hip = (150, 322)
    ankle = at(hip, 45, 112 if lowered else 176)
    sole = at(ankle, 45, 18)
    rail, pad = at(hip, -90, 78), at(hip, 228, 33)
    plate = at(sole, 45, 42)
    return draw(
        pose(hip, 138, (152, 346), leg(hip, ankle, 135), elbow=-1, neck=125),
        behind=[
            line([rail, at(rail, 45, 330)], 10, SUPPORT),
            *bench(at(pad, 138, 135), at(pad, 138, -14), 80),
            line([sole, plate], 12, WEIGHT),
            line([at(sole, 135, 48), at(sole, -45, 50)], 12, WEIGHT),
            dot(plate, 32, WEIGHT),
            dot(plate, 7, CARD),
        ],
    ) + moving([(330, 340), (375, 295)], not lowered)


def lunge(lowered, load=dumbbell):
    """The front thigh is level and the back knee just above the floor."""
    hip = (196, 300) if lowered else (196, 203.05)
    if lowered:
        legs = leg(hip, (57, 352), -65), leg(hip, (283, 386))
    else:
        legs = (leg(hip, (194, 386)),)
    hand = hang(hip, 88, -90)
    return draw(pose(hip, 88, hand, *legs, elbow=-1), *load(hand)) + up_down(350, lowered)


def deadlift(lowered, load=barbell):
    """The bar starts on the floor, close to the shins, and ends at the thighs."""
    hip, lean = ((133, 277), 26) if lowered else ((198, 203.05), 88)
    hand = hang(hip, lean, -92 if lowered else -83)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1)
    return draw(body, *load(hand)) + up_down(350, lowered)


def romanian_deadlift(lowered, load=barbell):
    """Almost straight knees: the hips go back and the bar stays at the legs."""
    hip, lean = ((142, 220), 12) if lowered else ((198, 203.05), 88)
    hand = hang(hip, lean, -98 if lowered else -83)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1)
    return draw(body, *load(hand)) + up_down(350, lowered)


def hip_thrust(lowered, load=barbell):
    """The shoulder blades stay on the bench; at the top the shins are upright."""
    shoulder, lean = (128, 288), 136 if lowered else 180
    hip = at(shoulder, lean + 180, TORSO)
    hand = at(hip, lean - 90, 30)
    held = load(hand)
    return draw(
        pose(hip, lean, hand, leg(hip, (318, 386)), elbow=-1),
        [*bench((88, 322), (142, 322), 98, 132), *held.behind],
        held.near,
        held.front,
    ) + up_down(400, lowered)


def leg_curl(lowered):
    """Face down, the knees at the edge of the bench and the pad above the heels."""
    hip, shin = (206, 262), -4 if lowered else 105
    knee = at(hip, -2, THIGH)
    ankle = at(knee, shin, SHIN)
    pad = at(at(knee, shin, 78), shin + 90, 27)
    return draw(
        pose(hip, 178, (92, 345), Leg(knee, ankle, at(ankle, shin - 75, FOOT)), elbow=1, neck=170),
        [
            *bench((92, 294), (282, 294), 130, 262),
            line([(130, 345), (84, 345)], 10, SUPPORT),
        ],
        front=lever(knee, pad),
    ) + moving(swing(knee, 132, 22, 68), not lowered)


def leg_extension(lowered):
    """Upright on the seat, the knees at its edge and the pad on the shins."""
    hip, shin = (178, 276), -100 if lowered else -4
    knee = at(hip, 0, THIGH)
    ankle = at(knee, shin, SHIN)
    pad = at(at(knee, shin, 76), shin + 90, 27)
    return draw(
        pose(hip, 100, (178, 294), Leg(knee, ankle, at(ankle, shin + 85, FOOT)), elbow=-1),
        [
            *bench((150, 307), (250, 307), 170, 232),
            line([(133, 300), (112, 170)], 20, SUPPORT),
        ],
        front=lever(knee, pad),
    ) + moving(swing(knee, 132, -62, -22), not lowered)


def calf_raise(lowered):
    """Only the ankles move: the heels sink below the block, then rise high."""
    ball, foot = (214, 354), 24 if lowered else -52
    ankle = at(ball, foot + 180, FOOT)
    hip = at(ankle, 90, SHIN + THIGH - 0.05)
    shoulder = at(hip, 88, TORSO)
    feet = Leg(joint(hip, ankle, THIGH, SHIN, 1), ankle, ball)
    pad = [at(shoulder, turn, 27) for turn in (145, 35)]
    shapes = draw(
        pose(hip, 88, at(shoulder, 8, 52), feet, elbow=-1),
        [
            line([(330, 60), (330, 400)], 10, SUPPORT),
            bar(200, 367, 64, 37, 4, SUPPORT),
            line([pad[1], (330, 75)], 10, WEIGHT),
        ],
        [],
        [line(pad, 22, CARD), line(pad, 14, WEIGHT)],
    )
    return smaller(shapes, 0.88) + moving([(130, 385), (130, 335)], not lowered)


def row(lowered, load=barbell):
    """The back stays still at a slant, the bar comes to the belly."""
    hip, lean = (146, 226), 32
    hand = hang(hip, lean, -92) if lowered else (204, 236)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1)
    return draw(body, *load(hand)) + up_down(350, lowered)


def overhead_press(lowered, load=barbell):
    """From the front of the shoulders to straight arms over the head."""
    hip = (196, 203.05)
    hand = (230, 92) if lowered else hang(hip, 88, 88)
    body = pose(hip, 88, hand, leg(hip, (194, 386)), elbow=-1, neck=80)
    return smaller(draw(body, *load(hand)), 0.8) + up_down(350, lowered, 200)


MOVEMENTS = {
    movement.__name__: movement
    for movement in (
        bench_press,
        squat,
        leg_press,
        lunge,
        deadlift,
        romanian_deadlift,
        hip_thrust,
        leg_curl,
        leg_extension,
        calf_raise,
        row,
        overhead_press,
    )
}
