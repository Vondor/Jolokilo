# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What all movement pictures are made of: the figure, equipment and arrows.

A step is a list of shapes, the later ones on top. An ink is a role, not a
colour; the app decides the colour (lib/pictures/picture_colours.dart). Green is
what the weight moves: plates, dumbbells, and the part of a machine that a
person pushes.

Say where the hip, the feet and the hands are and how far the body leans; `pose`
finds the knees and elbows, so every limb keeps its length. `draw` paints it from
the side. A movement to the side is drawn from the front: `front`, `front_bent`
with the back leaning forward, or `front_lying` on a bench, with `front_arms`.
Equipment is a function of its own: a variation is the same movement with
another `load`.

A weight plate always lies behind head and arms, so that these stay visible
(D-040): it belongs to `Load.behind`, never to `near` or `front`.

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
SHOULDERS = 38  # from the middle line to each shoulder, seen from the front
BENT_TORSO = 72  # the height of a back that leans forward by 45 degrees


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
    waist: tuple = ()  # only where the back is round: the point where it bends
    hollow: bool = False  # the trunk has a chest and a hollow lower back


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


def fold(shoulder, hand, side=1):
    """The elbow of a bent arm."""
    return joint(shoulder, hand, UPPER_ARM, FOREARM, side)


def leg(hip, ankle, foot=-9, side=1):
    return Leg(joint(hip, ankle, THIGH, SHIN, side), ankle, at(ankle, foot, FOOT))


def kneeling(hip, knee=None):
    """The shin on the floor behind the knee, which is below or in front of the hip."""
    knee = knee or (hip[0] + math.sqrt(THIGH**2 - (386 - hip[1]) ** 2), 386)
    ankle = (knee[0] - math.sqrt(SHIN**2 - 4), 388)
    return Leg(knee, ankle, at(ankle, 180, FOOT))


def pose(hip, lean, hand, *legs, elbow=1, neck=None, low=None, hollow=False):
    """`lean` is the angle of the back; `neck` that of the head and `low` that of
    the lower half of the back, if they differ. `hollow` is for every figure that
    holds a weight bent forward: see `trunk`."""
    waist = () if low is None else at(hip, low, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2) if waist else at(hip, lean, TORSO)
    head = at(shoulder, lean if neck is None else neck, NECK)
    arm = fold(shoulder, hand, elbow)
    return Pose(head, shoulder, arm, hand, hip, legs, waist, hollow)


def hang(hip, lean, angle):
    """The hand at the end of a straight arm."""
    return at(at(hip, lean, TORSO), angle, UPPER_ARM + FOREARM - 0.1)


# The trunk from the side: how far along from the hip to the shoulder, and how far
# out from that line, to the front of the body or (below zero) to its back.
TRUNK = [
    (-20, -13), (-4, -24), (16, -22), (42, -11), (68, -16), (92, -21), (114, -18),
    (123, -3), (118, 14), (98, 26), (72, 27), (44, 23), (16, 20), (-8, 18), (-21, 5),
]


def trunk(hip, shoulder):
    """Bottom, hollow lower back, straight upper back and chest.

    A plain line can't show whether a back is held or round, so a lift with the
    trunk bent forward would look as if one simply went down (D-039).
    """
    share = math.dist(hip, shoulder) / TORSO
    lean = -math.degrees(math.atan2(shoulder[1] - hip[1], shoulder[0] - hip[0]))
    return [at(at(hip, lean, along * share), lean - 90, out) for along, out in TRUNK]


def back_shapes(hip, shoulder, waist=(), hollow=False):
    """The gap around the trunk, which lies below the legs, and the trunk."""
    if hollow:
        outline = trunk(hip, shoulder)
        return line([*outline, outline[0]], 10, CARD), curve(outline, FIGURE)
    spine = [hip, *([waist] if waist else []), shoulder]
    return line(spine, 52, CARD), line(spine, 42, FIGURE)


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
    gap, back = back_shapes(pose.hip, pose.shoulder, pose.waist, pose.hollow)
    return [
        FLOOR,
        *behind,
        gap,
        dot(pose.head, 29, CARD),
        *limbs,
        back,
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
        small.append((kind, ink, points, size if kind == "curve" else size * share))
    return small


# The figure from the front


def front_arms(x, y, hand, elbow=1):
    """Both arms from shoulders at the height y, mirrored at the middle line x.

    `hand` is where the right hand is, seen from the middle between the
    shoulders; `elbow` is 1 or -1, the side to which it bends.
    """
    shoulder = (SHOULDERS, 0)
    arm = shoulder, fold(shoulder, hand, elbow), hand
    return [[(x + side * dx, y + dy) for dx, dy in arm] for side in (-1, 1)]


def front_limbs(limbs, width):
    return [
        shape
        for limb in limbs
        for shape in (line(limb, width + 10, CARD), line(limb, width, FIGURE))
    ]


def front_legs(x, low, feet):
    """Straight, from the hip at the height `low`."""
    legs = []
    for side in (-1, 1):
        start = (x + side * 16, low)
        reach = math.sqrt((SHIN + THIGH - 0.1) ** 2 - (feet - 16) ** 2)
        ankle = (x + side * feet, low + reach)
        knee = joint(start, ankle, THIGH, SHIN, -side)
        legs.append([start, knee, ankle, (ankle[0] + side * 7, ankle[1] + 5)])
    return legs


def sitting_legs(x, low):
    """The thighs point at the viewer, so they look short."""
    return [
        [(x + side * dx, low + dy) for dx, dy in ((16, 0), (44, 12), (44, 12 + SHIN), (51, 17 + SHIN))]
        for side in (-1, 1)
    ]


def front(hip, arms, lift=0, feet=22, sitting=False, legs=(), behind=(), near=(), over=()):
    """Standing, hanging or sitting, seen from the front.

    `lift` is how far the shoulders are pulled up, `feet` how far each foot is
    from the middle; `legs` gives all their points instead. `near` lies between
    the body and the hands.
    """
    x, low = hip
    top = low - TORSO - lift
    half = [
        (13, low - TORSO - 19), (36, top - 10), (45, top + 8),
        (31, low - 40), (31, low + 8), (16, low + 18),
    ]
    body = [(x + dx, y) for dx, y in half] + [(x - dx, y) for dx, y in half[::-1]]
    legs = legs or (sitting_legs(x, low) if sitting else front_legs(x, low, feet))
    head = (x, low - TORSO - NECK)
    return [
        FLOOR,
        *behind,
        *front_limbs(legs, 24),
        curve(body, FIGURE),
        *front_limbs(arms, 20),
        line([(x - SHOULDERS, top), (x + SHOULDERS, top)], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *near,
        *(dot(hand, 11, FIGURE) for *_, hand in arms),
        *over,
    ]


def front_wide(hip, torso, arms, feet, over=()):
    """Standing with the feet far apart. `torso` is how high the trunk looks: less
    than TORSO when it leans towards the viewer."""
    x, low = hip
    y = low - torso
    legs = []
    for side in (-1, 1):
        start, ankle = (x + side * 16, low), (x + side * feet, 383)
        knee = joint(start, ankle, THIGH, SHIN, side)
        legs.append([start, knee, ankle, (ankle[0] + side * 14, ankle[1] + 4)])
    half = [
        (13, y - 17), (36, y - 10), (45, y + 8),
        (31, low - 0.4 * torso), (31, low + 8), (16, low + 18),
    ]
    body = [(x + dx, py) for dx, py in half] + [(x - dx, py) for dx, py in half[::-1]]
    head = (x, y - NECK * (0.45 + 0.55 * torso / TORSO))
    return [
        FLOOR,
        *front_limbs(legs, 24),
        line([*body, body[0]], 10, CARD),
        curve(body, FIGURE),
        *front_limbs(arms, 20),
        line([(x - SHOULDERS, y), (x + SHOULDERS, y)], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *over,
        *(dot(hand, 11, FIGURE) for *_, hand in arms),
    ]


def front_bent(hip, arms, over=()):
    """Standing, the back at about 45 degrees and the face to the floor.

    From the front the back looks shorter. Its upper end shows above the head,
    the chest below it, and a gap parts the chest from the hip farther behind.
    """
    x, low = hip
    y = low - BENT_TORSO
    half = [(20, y - 34), (42, y - 26), (47, y + 2), (39, y + 30), (25, y + 57), (9, y + 66)]
    trunk = [(x + dx, py) for dx, py in half] + [(x - dx, py) for dx, py in half[::-1]]
    head = (x, y + 2)
    return [
        FLOOR,
        *front_limbs(front_legs(x, low, 30), 24),
        line([(x - 18, low - 2), (x + 18, low - 2)], 36, FIGURE),
        line([*trunk, trunk[0]], 10, CARD),
        curve(trunk, FIGURE),
        *front_limbs(arms, 20),
        line([(x - SHOULDERS, y), (x + SHOULDERS, y)], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *over,
    ]


def front_lying(x, y, arms, over=()):
    """On the back on a flat bench, seen from the end where the head is."""
    legs = [
        [(x + side * 24, y + 4), (x + side * 56, y + 10), (x + side * 56, y + 10 + SHIN)]
        for side in (-1, 1)
    ]
    return [
        FLOOR,
        *front_limbs(legs, 24),
        line([(x, y + 32), (x, 398)], 10, SUPPORT),
        line([(x - 24, 399), (x + 24, 399)], 10, SUPPORT),
        line([(x - 26, y + 32), (x + 26, y + 32)], 30, CARD),
        line([(x - 26, y + 32), (x + 26, y + 32)], 20, SUPPORT),
        line([(x - 20, y), (x + 20, y)], 42, FIGURE),
        *front_limbs(arms, 20),
        dot((x, y - 4), 29, CARD),
        dot((x, y - 4), 24, FIGURE),
        *over,
    ]


# Equipment


class Load(NamedTuple):
    """What the hands hold, in the three layers of `draw`."""

    behind: list
    near: list
    front: list


def barbell(at, plate=PLATE):
    """Seen from its end: the plate behind the body, the end of the bar in front."""
    return Load([dot(at, plate, WEIGHT)], [], [dot(at, 7, CARD)])


def smith(at, plate=PLATE, top=20, post=-66):
    """A barbell that runs up and down on a rail, so its x has to stay the same.

    What makes the machine known at a glance: the thin rail with the sleeve that
    carries the bar, and `post` beside it the thick upright with a row of hooks to
    hang the bar in, joined by a beam above and a foot below."""
    held = barbell(at, plate)
    x, y = at
    out = 1 if post > 0 else -1
    hooks = [top + 34 + 40 * i for i in range(int((398 - top - 60) / 40) + 1)]
    tip_x = x + post - out * 16
    frame = [
        line([(x, top), (x, 398)], 8, SUPPORT),
        line([(x + post, top), (x + post, 398)], 14, SUPPORT),
        line([(x + post + out * 8, top), (x - out * 14, top)], 12, SUPPORT),
        line([(x + post + out * 20, 399), (x - out * 40, 399)], 10, SUPPORT),
        *(
            line([(x + post, low), (tip_x, low), (tip_x, low - 7)], 5, SUPPORT)
            for low in hooks
        ),
    ]
    sleeve = [(x, max(top + 18, y - plate - 16)), (x, min(384, y + plate + 16))]
    carriage = [line(sleeve, 28, CARD), line(sleeve, 20, SUPPORT)]
    return held._replace(behind=[*frame, *carriage, *held.behind])


def on_back(hip, lean, up=65):
    """Where the hands hold a bar that lies on the upper back."""
    return at(at(hip, lean, TORSO), lean + up, 14)


def kettlebell(hand):
    """Held by the sides of its handle, the ball below."""
    x, y = hand[0] + 8, hand[1] + 28
    handle = [(x - 12, y - 14), (x - 13, y - 36), (x + 13, y - 36), (x + 12, y - 14)]
    return Load(
        [],
        [],
        [
            line(handle, 17, CARD),
            dot((x, y), 28, CARD),
            line(handle, 7, WEIGHT),
            dot((x, y), 23, WEIGHT),
        ],
    )


def dumbbell(middle, angle=0, size=1, head=11, thick=14):
    ends = [at(middle, angle + turn, 23 * size) for turn in (0, 180)]
    heads = [[at(end, angle + turn, head * size) for turn in (90, 270)] for end in ends]
    return Load(
        [],
        [
            *(line(head, thick + 10, CARD) for head in heads),
            *(line(head, thick, WEIGHT) for head in heads),
            line(ends, 8, WEIGHT),
        ],
        [],
    )


def disc(at, radius=24):
    """A dumbbell seen from its end."""
    return Load([], [], [dot(at, radius + 5, CARD), dot(at, radius, WEIGHT), dot(at, 7, CARD)])


def barbell_front(x, y, half=125, plate=42):
    """The whole barbell, with the plates seen from their edge."""
    return [
        line([(x - half - 24, y), (x + half + 24, y)], 8, WEIGHT),
        *(line([(end, y - plate), (end, y + plate)], 16, WEIGHT) for end in (x - half, x + half)),
    ]


def cable_tower(load, lifted, pulley=(262, 48), stack=372):
    """A cable from the hands over a high pulley to the weights of a tower."""
    return Load(
        [
            line([(stack, 48), (stack, 400)], 10, SUPPORT),
            line([pulley, (stack, 48)], 10, SUPPORT),
            line([load, pulley], 5, WEIGHT),
            dot(pulley, 12, SUPPORT),
            dot(pulley, 5, CARD),
            *(bar(stack - 26, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
        ],
        [],
        [dot(load, 14, CARD), dot(load, 10, WEIGHT)],
    )


def low_tower(load, lifted, pulley=(330, 380), stack=376):
    """A cable from the hands to a pulley near the floor."""
    return Load(
        [
            line([(stack, 90), (stack, 400)], 10, SUPPORT),
            line([(stack, pulley[1]), pulley], 10, SUPPORT),
            line([load, pulley], 5, WEIGHT),
            dot(pulley, 12, SUPPORT),
            dot(pulley, 5, CARD),
            *(bar(stack - 26, 330 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
        ],
        [],
        [dot(load, 14, CARD), dot(load, 10, WEIGHT)],
    )


def low_bar(x, y, lifted):
    """From the front: a short bar on a cable from a pulley between the feet."""
    pulley, post = (x, 384), 392
    return Load(
        [
            line([(post, 90), (post, 400)], 10, SUPPORT),
            line([(post, 394), (x, 394)], 10, SUPPORT),
            *(bar(post - 26, 330 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
        ],
        [
            line([(x, y), pulley], 13, CARD),
            line([(x, y), pulley], 5, WEIGHT),
            dot(pulley, 10, SUPPORT),
            dot(pulley, 4, CARD),
            line([(x - 62, y), (x + 62, y)], 10, WEIGHT),
        ],
        [],
    )


def two_towers(hands, lifted, high=True, apart=158):
    """From the front: a cable for each hand, the left one first, from pulleys far
    apart at the height of the head or, if not `high`, near the floor. `apart` is
    from the middle to each post."""
    y, lowest = (34, 380) if high else (380, 330)
    shapes = []
    for side, hand in zip((-1, 1), hands):
        post, pulley = 230 + side * apart, (230 + side * (apart - 24), y)
        shapes += [
            line([(post, 34 if apart < 200 else 120), (post, 400)], 10, SUPPORT),
            line([(post, y), pulley], 10, SUPPORT),
            line([hand, pulley], 5, WEIGHT),
            dot(pulley, 12, SUPPORT),
            dot(pulley, 5, CARD),
            *(bar(post - 22, lowest - 17 * i - lifted, 44, 14, 3, WEIGHT) for i in range(4)),
        ]
    grips = [dot(hand, size, ink) for hand in hands for size, ink in ((14, CARD), (10, WEIGHT))]
    return Load(shapes, [], grips)


def rope(held, hand, angle):
    """The same cable with a rope: its end sticks out of the fist."""
    end = at(hand, angle, 24)
    return held._replace(
        front=[
            line([hand, end], 17, CARD),
            dot(end, 13, CARD),
            line([hand, end], 7, WEIGHT),
            dot(end, 9, WEIGHT),
        ]
    )


def bench(start, end, *legs, thick=20):
    """A pad along two points at any angle, on posts at the given x."""
    posts = [between(start, end, (x - start[0]) / (end[0] - start[0])) for x in legs]
    return [
        *(line([post, (post[0], 400)], 10, SUPPORT) for post in posts),
        line([start, end], thick, SUPPORT),
    ]


def seat(hip, lean=None):
    """A bench to sit on, with a rest behind the back at the angle `lean`."""
    x, y = hip
    pad = bench((x - 22, y + 31), (x + 58, y + 31), x - 4, x + 42)
    if lean is None:
        return pad
    low = at(hip, lean + 90, 32)
    return [*pad, line([at(low, lean, -8), at(low, lean, 112)], 20, SUPPORT)]


def machine(pivot, hand, *frame, stack=None, lifted=0):
    """The arm of a machine from its pivot to the handle, and the weights."""
    weights = [] if stack is None else [
        bar(stack - 26, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)
    ]
    return Load(
        [
            line(frame, 10, SUPPORT),
            *weights,
            line([pivot, hand], 8, WEIGHT),
            dot(pivot, 12, SUPPORT),
            dot(pivot, 5, CARD),
        ],
        [],
        [dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    )


def pivot_of(first, second, away):
    """Where the arm of a machine turns whose handle goes from `first` to `second`:
    equally far from both; `away` is the distance from the middle between them."""
    middle = between(first, second, 0.5)
    way = -math.degrees(math.atan2(second[1] - first[1], second[0] - first[0]))
    return at(middle, way + 90, away)


def plate_machine(pivot, hand, plate, *frame, radius=30, corner=None):
    """A machine that is loaded with plates: `plate` is where they sit on the arm
    that turns around the pivot, so they go up when the handle moves. An arm that would
    be hidden behind the head goes around it at the `corner`."""
    held = machine(pivot, hand, *frame)
    if corner:
        held.behind[-3] = line([pivot, corner, hand], 8, WEIGHT)
    return held._replace(
        behind=[
            *held.behind[:-2],
            line([pivot, plate], 8, WEIGHT),
            dot(plate, radius, WEIGHT),
            dot(plate, 7, CARD),
            *held.behind[-2:],
        ]
    )


def beside(elbow, hand, side):
    """The arm of a machine that turns around the elbow: it runs beside the
    forearm, where it can be seen."""
    turn = -math.degrees(math.atan2(hand[1] - elbow[1], hand[0] - elbow[0])) + side * 90
    low, high = at(elbow, turn, 19), at(hand, turn, 19)
    return [line([low, high, hand], 8, WEIGHT), dot(low, 9, SUPPORT)]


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


def hips(x, y, back):
    """The way of the hips, behind the body: back, or forward again."""
    return moving([(x + 33, y), (x - 33, y)], back)


def up_down(x, lowered, middle=250):
    return moving([(x, middle + 33), (x, middle - 33)], not lowered)


def clock(middle):
    """For a position that is held and not moved."""
    x, y = middle
    return [
        dot(middle, 40, ARROW),
        dot(middle, 34, CARD),
        line([(x, y - 20), middle, (x + 14, y + 10)], 6, ARROW),
        line([(x, y - 44), (x, y - 52)], 8, ARROW),
    ]


def drawn(*movements):
    """The drawings of one file under the permanent keys of their exercises."""
    return {movement.__name__: movement for movement in movements}
