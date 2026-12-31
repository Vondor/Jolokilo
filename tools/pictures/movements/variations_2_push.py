# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""More variations for chest, shoulders and triceps."""

import math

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
    Leg,
    at,
    bar,
    bench,
    beside,
    curve,
    disc,
    dot,
    draw,
    drawn,
    dumbbell,
    front,
    front_arms,
    front_limbs,
    leg,
    line,
    low_bar,
    low_tower,
    machine,
    moving,
    pivot_of,
    plate_machine,
    pose,
    seat,
    smaller,
    smith,
    swing,
    two_towers,
    up_down,
)
from .batch_3 import sideways
from .variations_push import decline_barbell_bench_press, one_above, small_disc

ARM = UPPER_ARM + FOREARM - 0.1


def sin(angle):
    return math.sin(math.radians(angle))


def cos(angle):
    return math.cos(math.radians(angle))


# Presses


def decline_dumbbell_bench_press(lowered):
    return decline_barbell_bench_press(lowered, disc)


def smith_machine_decline_press(lowered):
    return decline_barbell_bench_press(lowered, smith, rail=True)


def smith_machine_incline_bench_press(lowered):
    """The bar stays on its rail above the upper chest."""
    hip, lean, reach = (206, 306), 135, 36
    x, y = at(hip, lean, TORSO)
    hand = (x + reach, y - (18 if lowered else math.sqrt(ARM**2 - reach**2)))
    held = smith(hand)
    low = at(hip, 225, 33)
    return draw(
        pose(hip, lean, hand, leg(hip, (306, 386)), elbow=-1),
        [
            *held.behind[:-1],
            *bench(at(low, 135, -4), at(low, 135, 158), 120),
            *bench((186, 338), (236, 338), 214),
            held.behind[-1],
        ],
        front=held.front,
    ) + up_down(350, lowered, 190)


def leverage_incline_chest_press(lowered):
    """Sitting, leaning back: the plates go up as the handles go up and forward.
    The arm of the machine comes over the head to the front."""
    hip, lean = (176, 300), 112
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -104, UPPER_ARM)
    low, high = at(elbow, 34, FOREARM), at(shoulder, 28, ARM)
    hand = low if lowered else high
    pivot = pivot_of(low, high, 118)
    turn = -math.degrees(math.atan2(hand[1] - pivot[1], hand[0] - pivot[0]))
    held = plate_machine(
        pivot,
        hand,
        at(pivot, turn + 40, 150),
        (64, 398),
        (64, pivot[1]),
        pivot,
        radius=28,
        corner=at(pivot, turn + 40, 74),
    )
    return draw(
        pose(hip, lean, hand, leg(hip, (268, 386)), elbow=-1, neck=100),
        [*held.behind, *seat(hip, lean)],
        held.near,
        held.front,
    ) + moving([(340, 250), (394, 214)], not lowered)


# Push-ups


def push_up(lowered, ankle, down, up, hand, slant, close=False, behind=(), back=None):
    """The body is one line that turns around the feet: `down` and `up` are its
    slopes. Unless the hands are `close`, the elbows also point at the viewer, so
    the arms look shorter below; `back` is how far behind the shoulder they are."""
    slope = down if lowered else up
    knee = at(ankle, slope, SHIN)
    hip = at(knee, slope, THIGH)
    shoulder = at(hip, slope, TORSO)
    body = pose(
        hip, slope, hand, Leg(knee, ankle, at(ankle, slant, FOOT)), elbow=-1, neck=slope + 6
    )
    if lowered and back:
        body = body._replace(elbow=at(at(shoulder, slope + 180, back), slope + 90, 18))
    elif lowered and not close:
        body = body._replace(elbow=(hand[0] - 8, (shoulder[1] + hand[1]) / 2 - 32))
    return draw(body, behind)


def pushups(lowered, close=False):
    ankle, up = (62, 363), 20
    hand = (62 + 285 * math.cos(math.radians(up)) - 2, 387)
    return push_up(lowered, ankle, 3, up, hand, -82, close) + up_down(434, lowered, 210)


def push_ups_close_triceps_position(lowered):
    """The elbows stay at the body and go back."""
    return pushups(lowered, close=True)


def incline_push_up(lowered):
    """Hands on a bench: easier than on the floor. The chest comes to its edge."""
    ankle, hand = (62, 363), (314, 305)
    shapes = push_up(
        lowered,
        ankle,
        19.5,
        38.3,
        hand,
        -62,
        behind=bench((304, 328), (412, 328), 322, 396),
        back=44,
    )
    return shapes + up_down(430, lowered, 180)


def decline_push_up(lowered):
    """Feet on a bench: harder than on the floor."""
    return push_up(
        lowered,
        (68, 272),
        -17.5,
        0.5,
        (325, 388),
        -82,
        behind=bench((36, 314), (100, 314), 48, 88),
        back=44,
    ) + up_down(410, lowered, 160)


# Machines and cables


def dip_machine(lowered):
    """Sitting: the handles beside the body go down. The elbows are behind the
    body and above the hands, so that the forearms push down."""
    hip, lean = (226, 292), 80
    shoulder = at(hip, lean, TORSO)
    high = at(at(shoulder, 200, UPPER_ARM), -62, FOREARM)
    low = at(shoulder, -98, ARM)
    hand = high if lowered else low
    pivot = pivot_of(high, low, -112)
    held = machine(
        pivot, hand, (56, 398), (56, pivot[1]), pivot, stack=56, lifted=0 if lowered else 26
    )
    return draw(
        pose(hip, lean, hand, leg(hip, (318, 386)), elbow=-1),
        [*seat(hip, 92), *held.behind],
        held.near,
        held.front,
    ) + up_down(380, not lowered, 170)


def both_ways(x, y, out):
    """Two arrows from the middle to the sides, or back."""
    return [
        shape
        for side in (-1, 1)
        for shape in moving([(x + side * 86, y), (x + side * 140, y)], out)
    ]


def sitting_flat_arms(lowered, pad):
    """From the front: arms at the height of the shoulders, out to the sides or
    towards the viewer, where they look short."""
    x, low = 230, 281
    y = low - TORSO
    elbow, hand = ((96, 12), (155, 4)) if lowered else ((60, 22), (18, 14))
    arms = [
        [(x + side * dx, y + dy) for dx, dy in ((SHOULDERS, 0), elbow, hand)] for side in (-1, 1)
    ]
    grips = [
        line([(end[0], end[1] - 26), (end[0], end[1] + 26)], width, ink)
        for *_, end in arms
        for width, ink in ((20, CARD), (10, WEIGHT))
    ]
    levers = [line([(x, 72), (end[0], 72), (end[0], end[1] - 26)], 8, WEIGHT) for *_, end in arms]
    stool = [
        line([(x, 72), (x, 398)], 10, SUPPORT),
        line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        line([(x - 30, low + 26), (x + 30, low + 26)], 20, SUPPORT),
    ]
    behind, before = (
        ([line([(x, y + 6), (x, low - 10)], 108, SUPPORT)], [])
        if pad == "back"
        else (
            [],
            [
                line([(x, y + 22), (x, y + 66)], size, ink)
                for size, ink in ((58, CARD), (48, SUPPORT))
            ],
        )
    )
    return [
        *front(
            (x, low), [], sitting=True, behind=[*stool, *levers, dot((x, 72), 12, SUPPORT), *behind]
        ),
        *before,
        *grips,
        *front_limbs(arms, 20),
    ]


def butterfly(lowered):
    """The back at the pad: the handles come together in front of the chest."""
    return sitting_flat_arms(lowered, "back") + both_ways(230, 250, lowered)


def reverse_machine_flyes(lowered):
    """The chest at the pad: from the front out to the sides."""
    return sitting_flat_arms(not lowered, "chest") + both_ways(230, 250, not lowered)


def cable_crossover(lowered):
    """Between two high pulleys: the almost straight arms come down in front of
    the hips."""
    x, low = 230, 200
    arms = front_arms(x, low - TORSO, (150, 30) if lowered else (22, 112), -1 if lowered else 1)
    held = two_towers([hand for *_, hand in arms], 0 if lowered else 60)
    return front((x, low), arms, behind=held.behind, over=held.front) + sideways(
        x, low - TORSO, lowered is False, -62, -30
    )


def standing_cable_chest_press(lowered):
    """With the back to the pulley, one foot in front."""
    hip, lean = (212, 212), 82
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -148, UPPER_ARM)
    hand = at(elbow, 6, FOREARM) if lowered else at(shoulder, -8, ARM)
    post, pulley = 78, (104, shoulder[1] + 30)
    lifted = 0 if lowered else 60
    held = [
        line([(post, 84), (post, 400)], 10, SUPPORT),
        line([(post, pulley[1]), pulley], 10, SUPPORT),
        line([hand, pulley], 5, WEIGHT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
        *(bar(post - 26, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
    ]
    legs = leg(hip, (172, 373), -35), leg(hip, (262, 386))
    return draw(
        pose(hip, lean, hand, *legs, elbow=-1),
        held,
        front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    ) + moving([(330, 190), (396, 190)], not lowered)


def incline_dumbbell_flyes(lowered):
    return flyes_on_a_bench(lowered)


# For `flyes_on_a_bench`: from the shoulder to elbow and hand, below and above, and
# from the hip over the knee and the ankle to the toes.
INCLINE_ARMS = ((6, 60, -8), (12, 118, 0)), ((32, 20, 50), (58, -16, 92))
INCLINE_LEGS = (0, 16, 0), (88, 30, 4), (90, 32, -84), (116, 36, -86)


def flyes_on_a_bench(
    lowered, slope=34, middle=(208, 277), arms=INCLINE_ARMS, legs=INCLINE_LEGS, seated=True,
    cables=None, ways=(((128, 211), 92, 170, 110), ((206, 191), 100, 10, 70)),
):
    """Half from the front and a little from above: from the side both arms would
    lie on one spot, and from the front it would look like a press overhead. The
    arms, slightly bent, open to the sides and close over the chest.

    The points are in space: `ahead` from the hip to the feet, `aside` to the
    right of the picture, and `up`.
    """
    turn, tilt = 42, 16

    def seen(point):
        ahead, aside, up = point
        near = ahead * sin(turn) - aside * cos(turn)
        across = ahead * cos(turn) + aside * sin(turn)
        return (middle[0] + across, middle[1] - up * cos(tilt) + near * sin(tilt))

    def lying(along, aside, out=0):
        """A point of the trunk or the pad; `out` is the way to the chest."""
        return (
            out * sin(slope) - along * cos(slope),
            aside,
            along * sin(slope) + out * cos(slope),
        )

    def limb(points, width):
        return front_limbs([[seen(point) for point in points]], width)

    def flat(points, width):
        """A pad: its outline gives it round corners."""
        points = [seen(point) for point in points]
        return [line([*points, points[0]], width, SUPPORT), curve(points, SUPPORT)]

    def arm(side):
        ahead, aside, up = lying(TORSO, side * SHOULDERS)
        elbow, hand = arms[0 if lowered else 1]
        return [
            (ahead, aside, up),
            *((ahead + x, aside + side * y, up + z) for x, y, z in (elbow, hand)),
        ]

    def held(side):
        points = arm(side)
        hand = seen(points[-1])
        if cables:
            return [*cables(lowered, side, hand, seen), *limb(points, 20),
                    dot(hand, 14, CARD), dot(hand, 10, WEIGHT)]
        return [*limb(points, 20), *small_disc(hand).front]

    def one_leg(side):
        ahead, aside, up = zip(*legs)
        return limb(zip(ahead, [side * y for y in aside], up), 24)

    half = [(116, 14), (110, 38), (94, 44), (45, 31), (-6, 30), (-14, 14)]
    body = [seen(lying(*point)) for point in half]
    body += [seen(lying(along, -aside)) for along, aside in half[::-1]]
    head = seen(lying(TORSO + NECK, 0, 4))
    low = -10 if seated else -96
    rest = [lying(along, y, -26) for along, y in ((low, 26), (164, 26), (164, -26), (low, -26))]
    pad = [(ahead, y, -27) for ahead, y in ((0, 28), (50, 28), (50, -28), (0, -28))]
    posts = [seen(lying(110, 0, -26)), seen((30, 0, -27) if seated else lying(-76, 0, -26))]
    circles = [swing(*way) for way in ways]
    return [
        FLOOR,
        *(line([post, (post[0], 398)], 10, SUPPORT) for post in posts),
        *(flat(pad, 14) if seated else []),
        *flat(rest, 12),
        *one_leg(1),
        *(held(1) if lowered else []),
        line([*body, body[0]], 10, CARD),
        curve(body, FIGURE),
        *one_leg(-1),
        line([seen(lying(TORSO, side * SHOULDERS)) for side in (-1, 1)], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
        *([] if lowered else held(1)),
        *held(-1),
    ] + [shape for way in circles for shape in moving(way, not lowered)]


# Shoulders


def stool(x):
    return [
        line([(x, 307), (x, 398)], 10, SUPPORT),
        line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        line([(x - 30, 307), (x + 30, 307)], 20, SUPPORT),
    ]


def arnold_dumbbell_press(lowered):
    """Starts in front of the chin with the palms to the face; the hands turn on
    the way up."""
    x, low = 200, 281
    y = low - TORSO
    arms = (
        [
            [(x + side * dx, y + dy) for dx, dy in ((SHOULDERS, 0), (45, 56), (35, 2))]
            for side in (-1, 1)
        ]
        if lowered
        else front_arms(x, y, (34, -121.8), -1)
    )
    rest = [
        line([(x, low - 70), (x, low - 8)], 86, SUPPORT),
        *stool(x),
    ]
    held = [shape for *_, hand in arms for shape in dumbbell(hand, size=0.9).near]
    return smaller(front((x, low), arms, sitting=True, behind=rest, over=held), 0.96) + up_down(
        390, lowered, 180
    )


def seated_side_lateral_raise(lowered):
    x, low = 230, 281
    y = low - TORSO
    arms = front_arms(x, y, (74, 113) if lowered else (158, 6), -1)
    held = [shape for *_, hand in arms for shape in small_disc(hand).front]
    return front((x, low), arms, sitting=True, behind=stool(x), over=held) + sideways(
        x, y, lowered, -58, -24
    )


def front_two_dumbbell_raise(lowered, both=True):
    """From the thighs forward to the height of the shoulders."""
    hip, lean = (180, 203.05), 88
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -80 if lowered else 3, 121.4)
    wait = at(shoulder, -80, 121.4)
    other = [] if both else [line([shoulder, wait], 20, FIGURE), *small_disc(wait).front]
    shapes = draw(
        pose(hip, lean, hand, leg(hip, (178, 386)), elbow=-1), front=small_disc(hand).front
    )
    if other and not lowered:  # the waiting arm lies on the far side, only its weight shows
        shapes = [*shapes[:1], *small_disc(wait).front, *shapes[1:]]
    return shapes + moving(swing(shoulder, 152, -58, -14), not lowered)


def front_dumbbell_raise(lowered):
    """One arm after the other: the other dumbbell stays down."""
    return front_two_dumbbell_raise(lowered, both=False)


def standing_low_pulley_deltoid_raise(lowered):
    """Side raise at a low pulley: the cable runs in front of the body, the other
    hand holds on to the tower."""
    x, low = 220, 200
    y = low - TORSO
    left, right = front_arms(x, y, (100, 104), -1)
    left = front_arms(x, y, (-2, 114) if lowered else (156, 8), 1 if lowered else -1)[0]
    held = low_tower(left[-1], 0 if lowered else 60, (330, 380), 380)
    cable = held.behind[2]
    tower = [shape for shape in held.behind if shape is not cable]
    right = [right[0], *front_arms(x, y, (114, 92), -1)[1][1:]]
    grip = [line([right[-1], (380, right[-1][1])], 8, SUPPORT)]
    return front(
        (x, low), [left, right], behind=[*tower, *grip], near=[cable], over=held.front
    ) + moving(
        [(2 * x - px, py) for px, py in swing((x + SHOULDERS, y), 122, -62, -28)], not lowered
    )


def standing_dumbbell_upright_row(lowered):
    """The dumbbells rise close to the body, the elbows lead."""
    x, low = 200, 200
    y = low - TORSO
    arms = front_arms(x, y, (40, 121) if lowered else (36, 42), -1 if lowered else 1)
    held = [shape for *_, hand in arms for shape in dumbbell(hand, size=0.95).near]
    return front((x, low), arms, over=held) + up_down(400, lowered, 170)


def upright_cable_row(lowered):
    x, low = 200, 200
    y = low - TORSO
    hand = (36, 121.8) if lowered else (32, 40)
    arms = front_arms(x, y, hand, -1 if lowered else 1)
    held = low_bar(x, y + hand[1], 0 if lowered else 60)
    return front((x, low), arms, feet=34, behind=held.behind, near=held.near) + up_down(
        330, lowered, 170
    )


# Triceps


def lying_dumbbell_tricep_extension(lowered):
    """The upper arms stay upright, the dumbbells come beside the head."""
    hip = (284, 288)
    elbow = at(at(hip, 180, TORSO), 93, UPPER_ARM)
    turn = 186 if lowered else 91
    hand = at(elbow, turn, FOREARM)
    return draw(
        pose(hip, 180, hand, leg(hip, (372, 386)), elbow=-1),
        bench((116, 320), (300, 320), 150, 280),
        dumbbell(hand, turn + 90, 0.95).near,
    ) + moving(swing(elbow, 96, 112, 166)[::-1], not lowered)


def seated_triceps_press(lowered):
    """One dumbbell in both hands goes behind the head, the elbows stay up."""
    hip, lean = (190, 292), 90
    elbow = at(at(hip, lean, TORSO), 88, UPPER_ARM)
    hand = at(elbow, 206 if lowered else 90, FOREARM)
    pad = seat(hip, lean)
    low = at(hip, lean + 90, 32)
    pad[-1] = line([at(low, lean, -8), at(low, lean, 74)], 20, SUPPORT)
    return draw(
        pose(hip, lean, hand, leg(hip, (280, 386)), elbow=-1, neck=74),
        pad,
        one_above(hand).near,
    ) + up_down(350, lowered, 190)


def machine_triceps_extension(lowered):
    """The upper arms lie on the pad: the forearms push the handles down."""
    hip, lean, slope = (150, 292), 80, -34
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, slope, UPPER_ARM)
    turn = 74 if lowered else -26
    hand = at(elbow, turn, FOREARM)
    pad = [at(at(shoulder, slope, along), slope - 90, 24) for along in (24, 78)]
    held = machine(
        elbow, hand, (386, 398), (386, elbow[1]), elbow, stack=386, lifted=0 if lowered else 40
    )
    return draw(
        pose(hip, lean, hand, leg(hip, (216, 386)), elbow=-1),
        [
            *bench((120, 323), (188, 323), 134, 174),
            line([pad[1], (pad[1][0] + 34, 398)], 10, SUPPORT),
            *held.behind,
        ],
        [line(pad, 28, CARD), line(pad, 18, SUPPORT)],
        [*beside(elbow, hand, -1), *held.front],
    ) + moving(swing(elbow, 96, -12, 44), lowered)


MOVEMENTS = drawn(
    decline_dumbbell_bench_press,
    smith_machine_decline_press,
    smith_machine_incline_bench_press,
    leverage_incline_chest_press,
    pushups,
    push_ups_close_triceps_position,
    incline_push_up,
    decline_push_up,
    dip_machine,
    butterfly,
    reverse_machine_flyes,
    cable_crossover,
    standing_cable_chest_press,
    incline_dumbbell_flyes,
    arnold_dumbbell_press,
    seated_side_lateral_raise,
    front_two_dumbbell_raise,
    front_dumbbell_raise,
    standing_low_pulley_deltoid_raise,
    standing_dumbbell_upright_row,
    upright_cable_row,
    lying_dumbbell_tricep_extension,
    seated_triceps_press,
    machine_triceps_extension,
)
