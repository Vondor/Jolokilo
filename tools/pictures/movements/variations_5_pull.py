# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fifth round for back, neck and arms."""

import math

from ..extras import ARM, STANDING, View, cord, limb, moved
from ..parts import (
    CARD,
    FIGURE,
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
    barbell,
    barbell_front,
    bench,
    dot,
    draw,
    drawn,
    dumbbell,
    fold,
    front,
    front_arms,
    hang,
    leg,
    line,
    machine,
    moving,
    pose,
    smaller,
    swing,
    up_down,
)
from ..space import Trunk, add, disc_at, figure, flat, on_floor, pad
from .variations_2_pull import on_slanted_bench, shoulders_up
from .variations_3_push import at_the_waist
from .variations_4_pull import hanging
from .variations_5_legs import grey
from .variations_push import small_disc

# Pull-ups and a rope


def rocky_pull_ups_pulldowns(lowered):
    """A wide grip: one time up until the bar is in front of the upper chest, the next
    time until it is behind the neck."""
    shapes = hanging(-24 if lowered else 10, 100, bar_y=-14, bar_behind=not lowered)
    return shapes + up_down(400, False, 200)


def under_the_bar(drop, left, right, near=(), x=205, bar_y=-36):
    """From the front, below the bar at hand width: `left` and `right` are the hands
    from the middle of the bar. At the top the elbows point down and forward, to the
    viewer, so the upper arms look shorter."""
    y = bar_y + drop
    arms = []
    for side, hand in ((-1, left), (1, right)):
        shoulder, hand = (x + side * SHOULDERS, y), (x + hand[0], bar_y + hand[1])
        if drop < 60:
            elbow = (shoulder[0] + side * 22, y + 36)
        else:
            elbow = fold(shoulder, hand, -side)
        arms.append([shoulder, elbow, hand])
    frame = [(x - 136, 392), (x - 136, bar_y), (x + 136, bar_y), (x + 136, 392)]
    posts = [line(frame, 20, CARD), line(frame, 10, SUPPORT), *near]
    return smaller(front((x, y + TORSO), arms, feet=14, near=posts), 0.76)


def mixed_grip_chin(lowered):
    """The hands about as far apart as the shoulders."""
    return under_the_bar(ARM - 1 if lowered else 16, (-48, 0), (48, 0)) + up_down(
        400, lowered, 200
    )


def one_arm_chin_up(lowered):
    """One hand on the bar, the other one lower on a towel that hangs from it."""
    towel = [(205 - 64, -36), (205 - 64, 50)]
    near = [line(towel, 26, CARD), line(towel, 16, SUPPORT)]
    return under_the_bar(118 if lowered else 22, (-64, 44), (46, 0), near) + up_down(
        400, lowered, 200
    )


def bodyweight_mid_row(lowered):
    """Hanging below a bar with the legs folded over it: the back is level and the
    chest comes up to the bar."""
    grip = (250, 112)
    y = grip[1] + (118 if lowered else 40)
    hip, shoulder = (150, y + 6), (250, y)
    lean = -math.degrees(math.atan2(shoulder[1] - hip[1], shoulder[0] - hip[0]))
    hip = at(shoulder, lean + 180, TORSO)
    legs = limb(hip, 62, 14, 60) if lowered else limb(hip, 34, 20, 60)
    return draw(
        pose(hip, lean, grip, legs, elbow=1, neck=lean - 6),
        [
            line([(56 + 60, 398), (116, 112)], 10, SUPPORT),
            line([(86, 399), (146, 399)], 10, SUPPORT),
            line([(116, 112), (300, 112)], 10, SUPPORT),
        ],
        front=[dot(grip, 14, CARD), dot(grip, 10, SUPPORT)],
    ) + up_down(410, lowered, 230)


def rope_climb(lowered):
    """The knees come up and the feet hold the rope; then the legs straighten and the
    hands go higher."""
    x = 226
    high = (x, 34)
    if lowered:
        shoulder = (x - 34, 148)
        hip = at(shoulder, 264, TORSO)
        ankle = (x - 6, 292)
        low = (x, 74)
        legs = leg(hip, ankle, -30)
    else:
        shoulder = (x - 24, 102)
        hip = at(shoulder, 268, TORSO)
        ankle = (x - 6, 372)
        low = (x, 78)
        legs = leg(hip, (x - 6, hip[1] + 172), -30)
    other = [shoulder, fold(shoulder, low, -1), low]
    rod = [line([(x, 10), (x, 384)], 9, SUPPORT)]
    return draw(
        pose(hip, 84 if lowered else 88, high, legs, elbow=-1, neck=84),
        [line([(x - 50, 10), (x + 50, 10)], 10, SUPPORT), *rod, line(other, 20, FIGURE)],
        front=[dot(high, 11, FIGURE), dot(low, 11, FIGURE)],
    ) + up_down(370, False, 200)


def london_bridges(lowered):
    """The feet on a fixed bar, both hands on a rope: the straight body leans back
    until it is level, hand below hand, and comes up again."""
    foot = (330, 300)
    slope = 176 if lowered else 104
    ankle = at(foot, slope - 74, 12)
    knee = at(ankle, slope, SHIN)
    hip = at(knee, slope, THIGH)
    shoulder = at(hip, slope, TORSO)
    beam = (232, -70)
    x = shoulder[0] + (16 if lowered else 60)
    hand = (x, shoulder[1] - (118 if lowered else 34))
    second = (x, hand[1] + 30)
    other = [shoulder, fold(shoulder, second, 1 if lowered else -1), second]
    end = 230 if lowered else 250
    shapes = draw(
        pose(hip, slope, hand, Leg(knee, ankle, at(ankle, slope - 88, FOOT)), elbow=-1),
        [
            line([(beam[0] - 60, beam[1]), (beam[0] + 60, beam[1])], 10, SUPPORT),
            line([beam, hand, (hand[0], end)], 8, SUPPORT),
            line([(350, 398), (350, 318)], 10, SUPPORT),
            line([(320, 399), (380, 399)], 10, SUPPORT),
            dot((344, 316), 12, SUPPORT),
            line(other, 20, FIGURE),
        ],
        front=[dot(hand, 11, FIGURE)],
    )
    return smaller(shapes, 0.8) + moving(swing((310, 330), 240, 156, 126), not lowered)


# Rows, shrugs and the back


def straight_bar_bench_mid_rows(lowered):
    """Standing on a bench, so that the plates have room below the feet."""
    hip, lean = (156, 176), 32
    hand = hang(hip, lean, -92) if lowered else (214, 186)
    body = pose(hip, lean, hand, leg(hip, (200, 336)), elbow=-1, hollow=True)
    held = barbell(hand)
    return draw(
        body, [*held.behind, *bench((92, 362), (312, 362), 116, 288)], front=held.front
    ) + up_down(370, lowered, 200)


def shoulder_blades(lowered, move, hand_turn, load, prone, rail=False):
    """On a slanted bench with straight arms: only the shoulders move."""
    hip, lean = ((188, 252), 42) if prone else ((206, 306), 134)
    shoulder = flat_on_it = at(hip, lean, TORSO)
    if not lowered:
        shoulder = at(shoulder, hand_turn + 180 if prone else hand_turn, move)
    hand = at(shoulder, hand_turn, ARM)
    held = load(hand)
    low = at(hip, lean - 90 if prone else lean + 90, 33)
    legs = leg(hip, (74, 376), -30) if prone else leg(hip, (306, 386))
    start = at(flat_on_it, hand_turn, ARM - 1)
    body = pose(hip, lean, start, legs, elbow=-1, neck=48 if prone else None)
    head = at(at(hip, lean, TORSO), 48 if prone else lean - 4, NECK)
    body = body._replace(
        shoulder=shoulder, elbow=at(shoulder, hand_turn, UPPER_ARM), hand=hand, head=head
    )
    rest = [
        line([at(low, lean, 40), (at(low, lean, 40)[0], 398)], 10, SUPPORT),
        line([(at(low, lean, 40)[0] - 34, 399), (at(low, lean, 40)[0] + 34, 399)], 10, SUPPORT),
        line([at(low, lean, -22), at(low, lean, 104 if prone else 156)], 20, SUPPORT),
        *([] if prone else bench((186, 338), (236, 338), 214)),
    ]
    return draw(body, [*rest, *held.behind], held.near, held.front)


def middle_back_shrug(lowered):
    """Face down on the slanted bench, the arms hang straight: only the shoulder
    blades come together and lift the weights a little."""
    return shoulder_blades(lowered, 24, -90, small_disc, True) + up_down(390, lowered, 250)


def leverage_shrug(lowered):
    """Standing inside a machine whose arms turn around a point behind the body: the
    back is to the machine."""
    hip = STANDING
    lift = 0 if lowered else 22
    shoulder = at(hip, 88, TORSO)
    shoulder = (shoulder[0], shoulder[1] - lift)
    hand = at(shoulder, -84, ARM)
    pivot = (-24, 268)
    turn = -math.degrees(math.atan2(hand[1] - pivot[1], hand[0] - pivot[0]))
    plate = at(pivot, turn, 104)
    held = machine(pivot, hand, (-24, 398), pivot)
    head = at(at(hip, 88, TORSO), 88, NECK)
    body = pose(hip, 88, hand, leg(hip, (200, 386)), elbow=-1)
    body = body._replace(
        shoulder=shoulder, elbow=at(shoulder, -84, UPPER_ARM), hand=hand, head=head
    )
    shapes = draw(
        body,
        [
            *held.behind[:-2],
            line([(-44, 399), (146, 399)], 10, SUPPORT),
            dot(plate, 32, WEIGHT),
            dot(plate, 7, CARD),
            *held.behind[-2:],
        ],
        front=[
            line([(hand[0] - 14, hand[1]), (hand[0] + 14, hand[1])], w, ink)
            for w, ink in ((20, CARD), (11, WEIGHT))
        ],
    )
    return moved(shapes, 90) + up_down(390, lowered, 160)


def rails(x, half=104, top=30):
    """A Smith machine from the front."""
    return [
        line([(x - half, 398), (x - half, top), (x + half, top), (x + half, 398)], 10, SUPPORT),
        *(
            line([(x + side * half - 24, 399), (x + side * half + 24, 399)], 10, SUPPORT)
            for side in (-1, 1)
        ),
    ]


def bar_on_rails(x, y, half=104):
    return [
        *barbell_front(x, y, half + 28, 38),
        *(
            line([(x + side * half, y - 12), (x + side * half, y + 12)], 18, SUPPORT)
            for side in (-1, 1)
        ),
    ]


def smith_machine_behind_the_back_shrug(lowered):
    """The bar hangs behind the body and runs on its rails."""

    def load(arms):
        return [], [], []

    shapes = shoulders_up(lowered, load, hand=(52, 121))
    lift = 0 if lowered else 24
    held = bar_on_rails(200, 98 - lift + 121)
    return [shapes[0], *rails(200, 104, 10), *held, *shapes[1:]] + up_down(400, lowered, 100)


def smith_machine_upright_row(lowered):
    """The bar on its rails comes up close to the body, the elbows lead."""
    x, y = 200, 98
    hand = (40, 121) if lowered else (36, 40)
    arms = front_arms(x, y, hand, -1 if lowered else 1)
    return front(
        (x, 200), arms, behind=rails(x, 104, 10), near=bar_on_rails(x, y + hand[1])
    ) + up_down(400, lowered, 100)


def smith_machine_one_arm_upright_row(lowered):
    """The same with one arm, the other hand is on the hip."""
    x, y = 200, 98
    hand = (46, 121) if lowered else (40, 40)
    right = front_arms(x, y, hand, -1 if lowered else 1)[1]
    return front(
        (x, 200),
        [at_the_waist(x, y, -1), right],
        behind=rails(x, 104, 10),
        near=bar_on_rails(x, y + hand[1]),
    ) + up_down(400, lowered, 100)


def hyperextensions_with_no_hyperextension_bench(lowered):
    """The hips at the end of a flat bench, a partner holds the legs: the back goes
    down and comes up until the body is one line."""
    hip, lean = (262, 262), -49 if lowered else 2
    shoulder = at(hip, lean, TORSO)
    hand = at(at(shoulder, lean, -16), lean - 90, 34)
    partner_hip = (66, 236)
    grip = (142, 250)
    partner = grey(
        draw(
            pose(partner_hip, 62, grip, leg(partner_hip, (56, 386)), elbow=-1, neck=60)
        )[1:]
    )
    return smaller(
        [
            *draw(
                pose(hip, lean, hand, limb(hip, 180, 180, 90), elbow=-1, neck=lean),
                [*partner[:-2], *bench((112, 295), (262, 295), 134, 240)],
            ),
            *partner[-2:],
        ],
        0.94,
    ) + moving(swing((254, 262), 184, -42, -8), not lowered)


# Neck


def neck_front(lowered):
    """Standing: the head pushes against the hands and does not move."""
    hip = STANDING
    head = at(at(hip, 88, TORSO), 88, NECK)
    hand = (head[0] + 26, head[1] - 4) if lowered else (head[0] - 26, head[1] - 2)
    body = pose(hip, 88, hand, leg(hip, (200, 386)), elbow=-1)
    if not lowered:  # the elbow points forward, beside the head
        body = body._replace(elbow=(body.shoulder[0] + 30, body.shoulder[1] - 53))
    return draw(body), head


def isometric_neck_exercise_front_and_back(lowered):
    """Held: the hands press against the forehead, then against the back of the
    head; the head doesn't move."""
    shapes, head = neck_front(lowered)
    x, y = head
    way = [(x + 96, y), (x + 44, y)] if lowered else [(x - 96, y), (x - 44, y)]
    return shapes + moving(way, True)


def isometric_neck_exercise_sides(lowered):
    """The same from the front, with one hand at the side of the head."""
    x, y = 215, 98
    side = -1 if lowered else 1
    head = (x, y - NECK)
    shoulder, hand = (x + side * SHOULDERS, y), (head[0] + side * 27, head[1] + 2)
    works = [shoulder, (shoulder[0] + side * 43, shoulder[1] - 14), hand]
    rests = front_arms(x, y, (52, 120), -1)[0 if side > 0 else 1]
    arms = [works, rests] if side < 0 else [rests, works]
    way = [(x + side * 118, head[1]), (x + side * 66, head[1])]
    return front((x, 200), arms) + moving(way, True)


def neck_on_bench(lowered, up):
    """The head hangs over the end of a bench with a plate on it; only the head
    moves."""
    if up:  # on the back
        hip, lean, neck = (258, 288), 180, 214 if lowered else 168
        legs = leg(hip, (346, 386))
        pads = bench((146, 320), (278, 320), 166, 262)
        shoulder = at(hip, 180, TORSO)
        out, side = neck - 90, -1
    else:
        hip, lean, neck = (226, 270), 0, -38 if lowered else 10
        legs = limb(hip, 180, 180, 90)
        pads = bench((66, 303), (330, 303), 96, 300)
        shoulder = at(hip, 0, TORSO)
        out, side = neck + 90, 1
    head = at(shoulder, neck, NECK)
    middle = at(head, out, 36)
    plate = [at(middle, neck + turn, 30) for turn in (0, 180)]
    hand = at(at(middle, out, 6), neck, 6)
    body = pose(hip, lean, hand, legs, elbow=side, neck=neck)
    shapes = draw(
        body, pads, [line(plate, 24, CARD), line(plate, 15, WEIGHT)], [dot(hand, 11, FIGURE)]
    )
    if up:
        way = swing(shoulder, 108, 196, 156)
    else:
        way = swing(shoulder, 112, -36, 4)
    return shapes + moving(way, not lowered)


def lying_face_up_plate_neck_resistance(lowered):
    return neck_on_bench(lowered, True)


def lying_face_down_plate_neck_resistance(lowered):
    return neck_on_bench(lowered, False)


def seated_head_harness_neck_resistance(lowered):
    """Sitting, leaning a little forward: a plate hangs from straps around the head,
    only the head goes down and up."""
    hip, lean = (150, 292), 62
    shoulder = at(hip, lean, TORSO)
    neck = -6 if lowered else 66
    head = at(shoulder, neck, NECK)
    legs = leg(hip, (246, 386))
    hand = (legs.knee[0] - 14, legs.knee[1] - 20)
    ring = at(head, neck - 90, 22)
    x = head[0] + 30
    plate_y = max(head[1] + 118, 286)
    plate_y = head[1] + 124
    straps = [
        line([at(head, neck + 90, 26), at(head, neck - 90, 26)], 8, WEIGHT),
        *cord([ring, (x, plate_y - 26)], 5),
    ]
    disc = [
        line([(x, plate_y - 24), (x, plate_y + 24)], 27, CARD),
        line([(x, plate_y - 24), (x, plate_y + 24)], 17, WEIGHT),
    ]
    return draw(
        pose(hip, lean, hand, legs, elbow=-1, neck=neck),
        bench((104, 323), (184, 323), 118, 168),
        front=[*straps, *disc],
    ) + moving(swing(shoulder, 122, -10, 40), not lowered)


# Arms


def barbell_curls_lying_against_an_incline(lowered):
    """Face down on the slanted bench: the upper arms hang straight down, only the
    forearms move."""
    elbow = at(at((188, 252), 42, TORSO), -90, UPPER_ARM)
    hand = at(elbow, -88 if lowered else 34, FOREARM)
    return on_slanted_bench(False, lambda hand: barbell(hand, 30), hand) + moving(
        swing(elbow, 116, -48, 8), not lowered
    )


def incline_inner_biceps_curl(lowered):
    """Half from the front: leaning back on a slanted bench, the arms are out to the
    sides and curl up to beside the shoulders."""
    view = View(214, 270, 70, 14)
    body = Trunk((0, 0, 0), 180 - 52)
    hands, poles = [], []
    for side in (-1, 1):
        shoulder = body.shoulder(side)
        elbow = add(shoulder, (4, side * 34, -51.7))
        turn = (12, side * 30, -50) if lowered else (8, side * 24, 54)
        far = 60 / math.hypot(*turn)
        hands.append(add(elbow, tuple(far * part for part in turn)))
        poles.append((0, side, -0.6))
    feet = [(96, s * 40, -82) for s in (-1, 1)]
    seat = [(-10, 26, -30), (44, 26, -30), (44, -26, -30), (-10, -26, -30)]
    things = [
        *(
            ((-90, 0, -90), [line([view(end), (view(end)[0], 398)], 10, SUPPORT)])
            for end in (body(96, 0, -30), (20, 0, -30))
        ),
        ((-80, 0, -60), pad(view, body, -6, 158)),
        ((-60, 0, -40), flat(view, seat)),
    ]
    shapes = figure(
        view,
        body,
        hands,
        feet,
        poles,
        ((1, -0.3, 0.6), (1, 0.3, 0.6)),
        held=lambda side, hand: disc_at(hand, 19),
        things=things,
        order={"arm-1": 40, "arm1": 40},
    )
    ways = [[(56, 300), (56, 240)], [(396, 300), (396, 240)]]
    shapes = on_floor(shapes, view, (-130, 140), (-110, 110), up=-96)
    return shapes + [shape for way in ways for shape in moving(way, not lowered)]


def dumbbell_lying_pronation(lowered):
    """Face down on a high bench, the upper arm points out to the side, to the viewer:
    the forearm hangs down and turns forward until it is level."""
    hip = (212, 236)
    shoulder = at(hip, 0, TORSO)
    elbow = (shoulder[0] + 2, shoulder[1] + 14)
    hand = at(elbow, -90 if lowered else -2, FOREARM)
    body = pose(hip, 0, hand, limb(hip, 180, 180, 90), elbow=-1, neck=4)
    body = body._replace(elbow=elbow)
    return draw(
        body,
        [*bench((60, 269), (400, 269), 90, 366)],
        front=small_disc(hand).front,
    ) + moving(swing(elbow, 112, -70, -28), not lowered)


def external_rotation(lowered):
    """Lying on the side on a bench, seen a little from above:
    the elbow stays at the waist, the forearm turns up."""
    view = View(222, 276, 6, 24)
    body = Trunk((0, 0, 0), 0, roll=90)
    return on_side(lowered, view, body)


def on_side(lowered, view, body):
    # The head is ahead, the chest shows to the viewer, the right arm is on top.
    side = max((-1, 1), key=lambda s: body.shoulder(s)[2])
    front_ = body.high[1]
    shoulder = body.shoulder(side)
    elbow = add(shoulder, (-61, 0, 8))
    way = (front_[0], front_[1], -0.12) if lowered else (0, front_[1] * 0.25, 1)
    size = math.hypot(*way)
    hand = add(elbow, tuple(60 * part / size for part in way))
    under = add(body.shoulder(-side), (92, 0, 6))
    hands = {side: hand, -side: under}
    pole = {side: (-1, 0, 1 if lowered else -1), -side: (0, front_[1], 0.2)}
    feet = [(-132, front_[1] * 34, body(0, s * 16)[2]) for s in (-1, 1)]
    knee = (0, front_[1], 0)
    lowest = body(0, -side * 16)[2] - 24
    floor = -120
    top = [(-150, 34, lowest), (190, 34, lowest), (190, -34, lowest), (-150, -34, lowest)]
    things = [
        (
            (0, 0, -300),
            [
                line([view((a, 0, lowest)), view((a, 0, floor))], 10, SUPPORT)
                for a in (-120, 160)
            ],
        ),
        ((0, 0, -200), flat(view, top)),
    ]
    shapes = figure(
        view,
        body,
        [hands[-1], hands[1]],
        feet,
        [pole[-1], pole[1]],
        (knee, knee),
        ((-1, 0, 0), (-1, 0, 0)),
        held=lambda s, place: disc_at(place, 20) if s == side else [],
        things=things,
        order={f"arm{side}": 200, "head": 60},
    )
    x, y = view(elbow)
    shapes = on_floor(shapes, view, (-185, 205), (-66, 66), up=floor)
    return shapes + moving(swing((x, y), 86, 176, 112), not lowered)


def dumbbell_lying_supination(lowered):
    """On the side, but here the arm below works: the forearm is held out in front of the
    bench and turns, so that the dumbbell goes from level to upright."""
    view = View(222, 256, 6, 34)
    body = Trunk((0, 0, 0), 0, roll=90)
    below, above = sorted((-1, 1), key=lambda s: body.shoulder(s)[2])
    front_ = body.high[1][1]
    shoulder = body.shoulder(below)
    elbow = add(shoulder, (-50, front_ * 30, 6))
    hand = add(elbow, (-14, front_ * FOREARM * 0.97, 0))
    hands = {below: hand, above: body(4, above * 42, 4)}
    pole = {below: (-1, front_ * 0.6, 0), above: (0.2, 0, 1)}
    knee = (0, front_, 0)
    feet = [(-132, front_ * 34, body(0, s * 16)[2]) for s in (-1, 1)]
    lowest = body(0, below * 16)[2] - 24
    floor = -120
    top = [(-150, 34, lowest), (190, 34, lowest), (190, -34, lowest), (-150, -34, lowest)]
    legs = [
        line([view((a, 0, lowest)), view((a, 0, floor))], 10, SUPPORT) for a in (-120, 160)
    ]
    shapes = figure(
        view,
        body,
        [hands[-1], hands[1]],
        feet,
        [pole[-1], pole[1]],
        (knee, knee),
        ((-1, 0, 0), (-1, 0, 0)),
        held=lambda s, place: turned_dumbbell(place, 0 if lowered else 90) if s == below else [],
        things=[((0, 0, -300), legs), ((0, 0, -200), flat(view, top))],
        order={f"arm{below}": 300, f"arm{above}": 200, "head": 60},
    )
    shapes = on_floor(shapes, view, (-185, 205), (-96, 66), up=floor)
    return shapes + moving(swing(view(hand), 56, -35, -145), not lowered)


def turned_dumbbell(hand, angle):
    """In the fist of a forearm that points at the viewer."""
    return [*dumbbell(hand, angle, 1.1).near, dot(hand, 11, FIGURE)]


MOVEMENTS = drawn(
    rocky_pull_ups_pulldowns,
    mixed_grip_chin,
    one_arm_chin_up,
    bodyweight_mid_row,
    rope_climb,
    london_bridges,
    straight_bar_bench_mid_rows,
    middle_back_shrug,
    leverage_shrug,
    smith_machine_behind_the_back_shrug,
    smith_machine_upright_row,
    smith_machine_one_arm_upright_row,
    hyperextensions_with_no_hyperextension_bench,
    isometric_neck_exercise_front_and_back,
    isometric_neck_exercise_sides,
    lying_face_up_plate_neck_resistance,
    lying_face_down_plate_neck_resistance,
    seated_head_harness_neck_resistance,
    barbell_curls_lying_against_an_incline,
    incline_inner_biceps_curl,
    dumbbell_lying_pronation,
    external_rotation,
    dumbbell_lying_supination,
)
