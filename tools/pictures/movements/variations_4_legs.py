# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fourth round for the legs: bands and chains, one leg, Olympic lifts, jumps."""

import math

from ..extras import (
    ARM,
    STANDING,
    bands_on,
    bare_bar,
    before_figure,
    behind_all,
    bells_at_shoulders,
    chain,
    cord,
    grip,
    hanging_chain,
    limb,
    moved,
    rack,
    racked,
)
from ..parts import (
    CARD,
    FIGURE,
    FOOT,
    FOREARM,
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
    front_wide,
    hang,
    hips,
    kettlebell,
    leg,
    line,
    moving,
    on_back,
    pose,
    smaller,
    smith,
    swing,
    up_down,
)
from .approved import squat
from .batch_1 import deadlift, on_toes
from .variations_2_legs import bell as hanging_bell
from .variations_2_legs import box_squat, bridge
from .variations_3_legs import caught, from_floor, overhead, rack_pulls, two_bells
from .variations_3_push import bell
from .variations_legs import on_chest, on_shoulders, squatting, sumo_deadlift

NOTHING = Load([], [], [])


# Squats and deadlifts with bands or chains


def with_bands(shapes):
    """The bands are held down by a heavy dumbbell on the floor at each side."""
    x, _ = grip(shapes)
    spread = 78
    weights = [shape for side in (-1, 1) for shape in lying_dumbbell(x + side * spread)]
    return before_figure(bands_on(shapes, 386, spread), weights)


def lying_dumbbell(x):
    """On the floor, seen from its side: two heads and the handle between them."""
    y = 386
    heads = [bar(x + side * 23 - 9, y - 18, 18, 36, 5, WEIGHT) for side in (-1, 1)]
    rims = [bar(x + side * 23 - 14, y - 23, 28, 41, 8, CARD) for side in (-1, 1)]
    return [*rims, line([(x - 20, y), (x + 20, y)], 9, WEIGHT), *heads]


def with_chains(shapes):
    x, y = grip(shapes)
    return [*shapes, *chain((x, y)), dot((x, y), 7, CARD)]


def from_above(shapes, left=92, right=304):
    """The bands hang from the top of the rack, so they carry part of the weight."""
    return bands_on(behind_all(shapes, rack(left, right)), 20, 54)


def olympic_squat(lowered):
    """The trunk stays upright, the knees go far forward and the hips deep."""
    return squatting(lowered, on_shoulders, barbell, 80, (174, 332))


def squat_with_bands(lowered):
    return with_bands(squat(lowered))


def squat_with_chains(lowered):
    return with_chains(squat(lowered))


def reverse_band_power_squat(lowered):
    return from_above(squat(lowered), 104, 346)


def box_squat_with_bands(lowered):
    return with_bands(box_squat(lowered))


def box_squat_with_chains(lowered):
    return with_chains(box_squat(lowered))


def reverse_band_box_squat(lowered):
    return from_above(box_squat(lowered), 78)


PLATFORM = 16


def on_platform(shapes):
    """The same lift on a low platform, on which feet and plates stand."""
    platform = bar(40, 404 - PLATFORM, 320, PLATFORM, 3, SUPPORT)
    return behind_all(moved(shapes, 0, -PLATFORM), [platform])


def band_loop(over, sole):
    """A closed band: over the bar and down on both sides of a foot, below its sole."""
    x, y = over
    low = 404 - PLATFORM - 3
    top = [(x - 11, y), (x - 7, y - 9), (x + 7, y - 9), (x + 11, y)]
    return cord([*top, (sole[1], low), (sole[0], low), top[0]], 6)


def deadlift_with_bands(lowered):
    """On a low platform: each band goes over the bar and under a foot."""
    shapes = on_platform(deadlift(lowered))
    x, y = grip(shapes)
    return [*shapes, *band_loop((x, y), (182, 240)), dot((x, y), 7, CARD)]


def deadlift_with_chains(lowered):
    return with_chains(deadlift(lowered))


def reverse_band_deadlift(lowered):
    return from_above(deadlift(lowered), 104)


def rack_pull_with_bands(lowered):
    return with_bands(rack_pulls(lowered))


def sumo_bar(lowered):
    """The height of the bar in `sumo_deadlift`."""
    low, torso = (296, 64) if lowered else (222, 102)
    return low - torso + 121.4


def sumo_deadlift_with_bands(lowered):
    """The bands lie over the bar and under the feet."""
    y = sumo_bar(lowered) - PLATFORM
    feet = [200 + side * 98 for side in (-1, 1)]
    loops = [
        band_loop((200 + side * 92, y), (foot - 24, foot + 24)) for side, foot in zip((-1, 1), feet)
    ]
    return [*on_platform(sumo_deadlift(lowered)), *(shape for loop in loops for shape in loop)]


def sumo_deadlift_with_chains(lowered):
    y = sumo_bar(lowered)
    ends = [chain((200 + side * 146, y), heap=not lowered) for side in (-1, 1)]
    return [*sumo_deadlift(lowered), *(shape for end in ends for shape in end)]


def reverse_band_sumo_deadlift(lowered):
    y = sumo_bar(lowered)
    shapes = moved(sumo_deadlift(lowered), 24)
    lines = [cord([(224 + side * 146, y), (224 + side * 118, 16)]) for side in (-1, 1)]
    frame = [line([(71, 398), (71, 16), (377, 16), (377, 398)], 10, SUPPORT)]
    return [
        shapes[0],
        *frame,
        *shapes[1:-2],
        *(s for one in lines for s in one),
        *moved([shapes[0], *shapes[-2:]], -10)[1:],
    ]


# With a band alone


def squats_with_bands(lowered):
    """Standing on the band, its handles at the shoulders."""

    def hold(hip, lean):
        return at(at(hip, lean, TORSO), 14 if lowered else 20, 40), -1

    shapes = squatting(lowered, hold, None, 66, (160, 330))
    hip, lean = ((160, 330), 66) if lowered else ((198, 206), 86)
    hand = hold(hip, lean)[0]
    head = next(i for i, s in enumerate(shapes) if s[0] == "dot")
    grips = [
        line([(hand[0], hand[1] - 12), (hand[0], hand[1] + 12)], w, ink)
        for w, ink in ((17, CARD), (10, WEIGHT))
    ]
    band = cord([hand, (212, 394)])
    return [*shapes[:head], *shapes[head:-2], *band, *grips, *shapes[-2:]]


def calf_raises_with_bands(lowered):
    """Standing on the band with its handles beside the head: up on the toes."""
    ankle = at((229, 391), 170.4 if lowered else 136, FOOT)
    hip = (ankle[0] - 2, ankle[1] - 182.9)
    hand = at(at(hip, 88, TORSO), 22, 42)
    body = pose(hip, 88, hand, leg(hip, ankle)._replace(toes=(229, 391)), elbow=-1)
    handle = [
        line([(hand[0], hand[1] - 12), (hand[0], hand[1] + 12)], w, ink)
        for w, ink in ((17, CARD), (10, WEIGHT))
    ]
    return draw(body, front=[*cord([hand, (232, 397)]), *handle]) + moving(
        [(120, 392), (120, 342)], not lowered
    )


def band_good_morning(lowered):
    """The band runs from the back of the neck to the feet."""
    hip, lean = ((150, 213), 20) if lowered else (STANDING, 88)
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, lean - 70, 34)
    neck = at(at(hip, lean, TORSO + 10), lean + 90, 14)
    body = pose(
        hip, lean, hand, leg(hip, (200, 386)), elbow=-1, neck=26 if lowered else None, hollow=True
    )
    return draw(body, near=cord([neck, hand, (212, 394)], 6)) + hips(
        66 if lowered else 98, hip[1], lowered
    )


def hip_lift_with_band(lowered):
    """The band goes over the hips and is held on the floor on both sides."""
    shapes = bridge(lowered)
    shoulder, lean = (128, 379), 180 if lowered else 208
    x, y = at(shoulder, lean - 180, TORSO)
    top = (x - 2, y - 20)
    return [*shapes[:-2], *cord([(x - 34, 394), top, (x + 30, 394)], 7), *shapes[-2:]]


def post_with_band(x, y, ankle, near=()):
    """A post with a band from the height y to a cuff at the ankle."""
    return [
        line([(x, 90), (x, 398)], 10, SUPPORT),
        line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        line([(x, y), ankle], 6, WEIGHT),
        dot((x, y), 9, WEIGHT),
    ]


def cuff(knee, ankle):
    """Around the shin just above the foot."""
    turn = -math.degrees(math.atan2(ankle[1] - knee[1], ankle[0] - knee[0]))
    return [
        line([at(ankle, turn + side, 12) for side in (90, -90)], width, ink)
        for width, ink in ((19, CARD), (11, WEIGHT))
    ]


def hip_extension_with_bands(lowered):
    """Facing the post and holding on to it: the straight leg goes back."""
    hip = (196, 203.05)
    turn = -80 if lowered else -128
    moves = limb(hip, turn, turn - 2, 84)
    hand = (312, 142)
    return draw(
        pose(hip, 84, hand, leg(hip, (198, 386)), moves, elbow=-1),
        post_with_band(312, 372, moves.ankle),
        cuff(moves.knee, moves.ankle),
    ) + moving([(122, 250), (62, 226)], not lowered)


def hip_flexion_with_band(lowered):
    """With the back to the post: the knee comes up until the thigh is level."""
    hip = (210, 203.05)
    moves = limb(hip, -100, -104, 84) if lowered else limb(hip, 2, -88, 84)
    hand = hang(hip, 88, -100)
    return draw(
        pose(hip, 88, hand, leg(hip, (212, 386)), moves, elbow=-1),
        post_with_band(84, 374, moves.ankle),
        cuff(moves.knee, moves.ankle),
    ) + moving(swing(hip, 150, -34, 4), not lowered)


def leg_lift(lowered):
    """Holding on to something steady: the straight leg goes back and up."""
    hip = (206, 203.05)
    turn = -92 if lowered else -132
    hand = (318, 150)
    return draw(
        pose(
            hip,
            86 if lowered else 80,
            hand,
            leg(hip, (208, 386)),
            limb(hip, turn, turn, 84),
            elbow=-1,
        ),
        [line([(318, 398), (318, 150)], 10, SUPPORT), line([(290, 399), (346, 399)], 10, SUPPORT)],
        front=[dot(hand, 12, FIGURE)],
    ) + moving(swing(hip, 150, 232, 206), not lowered)


def flutter_kicks(lowered):
    """Face down on a bench, the hips at its edge: one straight leg goes higher
    than the other one, in turn."""
    hip = (224, 270)
    far, near = (-10, 6) if lowered else (-22, 24)
    return draw(
        pose(
            hip,
            178,
            (104, 318),
            limb(hip, far, far, -62),
            limb(hip, near, near, -62),
            elbow=1,
            neck=168,
        ),
        bench((84, 302), (232, 302), 112, 206),
    ) + up_down(410, lowered, 130)


def seated_band_hamstring_curl(lowered):
    """Sitting on a bench: the heels pull the band back below the seat."""
    hip = (150, 282)
    legs = limb(hip, -4, -8, 84) if lowered else limb(hip, -4, -112, 84)
    return draw(
        pose(hip, 96, (142, 300), legs, elbow=-1),
        [
            *bench((96, 313), (236, 313), 114, 216),
            line([(404, 280), (404, 398)], 10, SUPPORT),
            line([(376, 399), (430, 399)], 10, SUPPORT),
            line([(404, 330), legs.ankle], 6, WEIGHT),
            dot((404, 330), 9, WEIGHT),
        ],
        cuff(legs.knee, legs.ankle),
    ) + moving(swing(legs.knee, 112, -20, -62), not lowered)


def natural_glute_ham_raise(lowered):
    """Kneeling on a seat, the ankles held under a pad: the body goes forward in
    one line and comes back up."""
    knee, turn = (178, 300), 14 if lowered else 86
    ankle = at(knee, 180, SHIN)
    hip = at(knee, turn, THIGH)
    shoulder = at(hip, turn, TORSO)
    hand = at(shoulder, turn - 100, 66)
    return draw(
        pose(hip, turn, hand, Leg(knee, ankle, at(ankle, 200, 28)), elbow=-1),
        [
            line([(84, 324), (196, 324)], 20, SUPPORT),
            line([(150, 330), (150, 398)], 10, SUPPORT),
            line([(70, 399), (206, 399)], 10, SUPPORT),
            line([(58, 398), (58, 262), (92, 262)], 10, SUPPORT),
        ],
        front=[dot((98, 268), 15, SUPPORT)],
    ) + moving(swing(knee, 236, 30, 58), not lowered)


def platform_hamstring_slides(lowered):
    """On the back: one heel slides on a cloth towards the body."""
    hip = (208, 379)
    moves = leg(hip, (386, 387), 60) if lowered else leg(hip, (292, 384), 20)
    other = leg(hip, (390, 383), 70)
    x = moves.ankle[0]
    legs = [moves] if lowered else [other, moves]
    return draw(
        pose(hip, 180, at(at(hip, 180, TORSO), -4, ARM), *legs, elbow=-1, neck=176),
        front=[line([(x - 22, 398), (x + 24, 398)], 8, WEIGHT)],
    ) + moving([(330, 262), (270, 262)], not lowered)


# On one leg


def bulgarian(lowered, load, hold, side, rest):
    """The foot behind lies on a bench or in a strap."""
    hip = (190, 300) if lowered else (190, 222)
    hand = hold(hip)
    held = load(hand) if load else NOTHING
    legs = leg(hip, (84, 312), 200), leg(hip, (256, 386))
    return draw(
        pose(hip, 88, hand, *legs, elbow=side), [*rest, *held.behind], held.near, held.front
    ) + up_down(370, lowered)


def one_leg_barbell_squat(lowered):
    return bulgarian(
        lowered, barbell, lambda hip: on_back(hip, 88), 1, bench((36, 340), (100, 340), 48, 88)
    )


def suspended_split_squat(lowered):
    """The foot behind hangs in a strap."""
    strap = [
        line([(56, 78), (104, 78)], 10, SUPPORT),
        line([(80, 78), (64, 326), (98, 328), (80, 78)], 5, SUPPORT),
        line([(62, 332), (100, 334)], 10, SUPPORT),
    ]
    return bulgarian(lowered, None, lambda hip: at(at(hip, 88, TORSO), -40, 60), -1, strap)


def smith_machine_pistol_squat(lowered):
    """On one leg, the bar stays on its rail; the other leg points forward."""
    (x, y), lean = ((157, 326), 64) if lowered else ((190, 206), 89)
    hip = (x + 185 - on_back((x, y), lean)[0], y)
    hand = on_back(hip, lean)
    turn = -4 if lowered else -58
    free = limb(hip, turn, turn - (0 if lowered else 6), 78)
    body = pose(hip, lean, hand, free, leg(hip, (212, 386)), hollow=True)
    return draw(body, *smith(hand)) + up_down(410, lowered, 200)


def weighted_sissy_squat(lowered):
    """Holding on with one hand, a plate at the chest: up on the toes, the knees go
    far forward and the trunk leans back in line with the thighs."""
    toes = (206, 391)
    ankle = at(toes, 122 if lowered else 150, FOOT)
    turn = 44 if lowered else 86
    knee = at(ankle, turn, SHIN)
    lean = 140 if lowered else 92
    hip = at(knee, lean, THIGH)
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, lean - 118, 46)
    post = 96
    rest = (post, 262 if lowered else 178)
    far = [shoulder, fold(shoulder, rest, -1), rest]
    return draw(
        pose(hip, lean, hand, Leg(knee, ankle, toes), elbow=-1, neck=lean - 14),
        [
            line([(post, 90), (post, 398)], 10, SUPPORT),
            line([(post - 28, 399), (post + 28, 399)], 10, SUPPORT),
            line(far, 20, FIGURE),
        ],
        cord(
            [at(at(hand, lean - 90, 8), lean, 30), at(at(hand, lean - 90, 8), lean + 180, 30)], 14
        ),
    ) + up_down(400, lowered, 220)


def single_leg_high_box_squat(lowered):
    """One foot on a high box, one hand on a hanging band: down until the thigh is
    level; the other leg hangs."""
    step = (258, 296)
    if lowered:
        hip, lean = (180, 224), 60
        other = limb(hip, -84, -150, 80)
    else:
        hip, lean = (256, 296 - 182.9), 88
        other = limb(hip, -98, -104, 80)
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, 34 if lowered else 20, 100 if lowered else 70)
    shapes = draw(
        pose(hip, lean, hand, other, leg(hip, step), elbow=-1),
        [
            line([(354, -60), (354, 398)], 10, SUPPORT),
            line([(330, -60), (354, -60)], 10, SUPPORT),
            line([(330, -60), hand], 6, WEIGHT),
            bar(218, 314, 96, 90, 4, SUPPORT),
        ],
        front=[line([hand, (hand[0] - 2, hand[1] + 26)], 6, WEIGHT)],
    )
    return smaller(shapes, 0.76) + up_down(400, lowered, 220)


def one_arm_overhead_kettlebell_squats(lowered):
    """The arm with the weight stays straight up."""
    hip, lean = ((162, 328), 72) if lowered else (STANDING, 88)
    shoulder = at(hip, lean, TORSO)
    hand = overhead(shoulder, 208)
    free = [shoulder, at(shoulder, -34, UPPER_ARM), at(at(shoulder, -34, UPPER_ARM), 6, FOREARM)]
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    shapes = draw(body, [line(free, 20, FIGURE)], front=bell(hand, hand[0] + 1))
    return smaller(shapes, 0.8) + up_down(350, lowered, 230)


def frankenstein_squat(lowered):
    """The bar lies on the front of the shoulders, the straight arms point
    forward and don't hold it."""
    hip, lean = ((172, 332), 76) if lowered else ((198, 206), 86)
    shoulder = at(hip, lean, TORSO)
    place = at(shoulder, lean - 60, 24)
    body = pose(hip, lean, at(shoulder, 6, ARM), leg(hip, (200, 386)), elbow=-1, hollow=True)
    shapes = draw(body, [dot(place, 50, WEIGHT)])
    return [*shapes, dot(place, 12, CARD), dot(place, 8, WEIGHT)] + up_down(
        370, lowered, 310 if lowered else 220
    )


def one_arm_side_deadlift(lowered):
    """The bar lies beside the feet and is held in its middle, like a suitcase."""
    hip, lean = ((142, 290), 46) if lowered else (STANDING, 88)
    hand = hang(hip, lean, -90)
    y = hand[1]
    held = barbell_front(hand[0], y, 112, 38)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    return draw(body, near=[line([(hand[0] - 100, y), (hand[0] + 100, y)], 15, CARD), *held]) + (
        up_down(390, lowered, 180)
    )


def lunge_pass_through(lowered):
    """In the lunge the weight goes from hand to hand below the front thigh."""
    hip = (186, 300) if lowered else (190, 203.05)
    if lowered:
        legs = leg(hip, (62, 364), -65), leg(hip, (283, 386))
        lean, hand = 62, (228, 330)
    else:
        legs = (leg(hip, (192, 386)),)
        lean, hand = 88, hang(hip, 88, -90)
    shoulder, other = at(hip, lean, TORSO), []
    if lowered:  # the other hand takes the handle from behind the thigh
        takes = (hand[0] + 24, hand[1])
        other = [line([shoulder, fold(shoulder, takes, 1), takes], 20, FIGURE)]
    held = kettlebell((hand[0] + (4 if lowered else -8), hand[1] - 2))
    body = pose(hip, lean, hand, *legs, elbow=-1)
    fists = [dot(takes, 11, FIGURE), dot(hand, 11, FIGURE)] if lowered else []
    return draw(body, other, front=[*held.front, *fists]) + up_down(390, lowered, 200)


# Calves


def calf_raise_on_a_dumbbell(lowered):
    """The balls of the feet on the handle, one hand holds on to a post."""
    ball_, foot = (216, 366), 14 if lowered else -50
    ankle = at(ball_, foot + 180, FOOT)
    hip = at(ankle, 90, SHIN + THIGH - 0.05)
    hand = (288, at(hip, 88, TORSO)[1] + 60)
    feet = leg(hip, ankle)._replace(toes=ball_)
    shapes = draw(
        pose(hip, 88, hand, feet, elbow=-1),
        [
            line([(294, 60), (294, 398)], 10, SUPPORT),
            line([(266, 399), (322, 399)], 10, SUPPORT),
        ],
        front=[dot((220, 386), 18, WEIGHT), dot((220, 386), 6, CARD), dot(hand, 11, FIGURE)],
    )
    return smaller(shapes, 0.9) + moving([(130, 385), (130, 335)], not lowered)


def donkey_calf_raises(lowered):
    """Bent forward with the arms on a rest, the pad on the lower back."""
    hip, feet, block = on_toes(lowered)
    lean = 6
    shoulder = at(hip, lean, TORSO)
    rest_y = 262
    hand = (shoulder[0] + 50, rest_y - 16)
    top = at(at(hip, lean, 16), 90, 30)
    pad = [(top[0] - 24, top[1]), (top[0] + 24, top[1])]
    pivot = (68, 214)
    body = pose(hip, lean, hand, feet, elbow=-1, neck=16)
    return draw(
        body,
        [
            *block,
            line([(68, 214), (68, 398)], 10, SUPPORT),
            line([(44, 399), (92, 399)], 10, SUPPORT),
            line([(344, 398), (344, rest_y), (hand[0] - 26, rest_y)], 14, SUPPORT),
            line([pivot, (top[0], top[1])], 8, WEIGHT),
            dot((112, (pivot[1] + top[1]) / 2 - 6), 28, WEIGHT),
            dot((112, (pivot[1] + top[1]) / 2 - 6), 7, CARD),
            dot(pivot, 10, SUPPORT),
        ],
        front=[line(pad, 24, CARD), line(pad, 15, WEIGHT)],
    ) + moving([(150, 392), (150, 342)], not lowered)


# Good mornings from a rack


def low_bar(lowered, rest, load=barbell, near=lambda low, hand: []):
    hip, lean = ((150, 214), 16) if lowered else (STANDING, 88)
    low = on_back((150, 214), 16, 80)
    hand = low if lowered else on_back(hip, lean, 65)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), neck=22 if lowered else None, hollow=True)
    held = load(hand)
    return (
        draw(body, [*rest(low, hand), *held.behind], front=[*near(low, hand), *held.front])
        + hips(66 if lowered else 98, hip[1], lowered)
        + up_down(384, lowered, 300)
    )


def good_morning_off_pins(lowered):
    """The bare bar starts on the pins of a rack: the back is already bent below it."""

    def rest(low, _):
        return [
            line([(low[0], 40), (low[0], 398)], 10, SUPPORT),
            line([(low[0] - 40, 399), (low[0] + 40, 399)], 10, SUPPORT),
        ]

    def pin(low, _):
        y = low[1] + 15
        ends = [(low[0] - 20, y), (low[0] + 20, y)]
        return [line(ends, 18, CARD), line(ends, 10, SUPPORT)]

    return low_bar(lowered, rest, bare_bar, pin)


def hanging_bar_good_morning(lowered):
    """The bare bar hangs in chains from the top of the rack: they carry it when the
    back is bent, and they are slack when one stands."""

    def rest(low, hand):
        frame = [
            line([(330, 398), (330, 14), (low[0] - 40, 14)], 10, SUPPORT),
            line([(290, 399), (356, 399)], 10, SUPPORT),
        ]
        # The slack chain is on the far side, so that it doesn't lie across the chest.
        return frame if lowered else [*frame, *hanging_chain((low[0], 20), hand, low[1] - 20)]

    def chains(low, hand):
        return hanging_chain((low[0], 20), hand, low[1] - 20) if lowered else []

    return low_bar(lowered, rest, bare_bar, chains)


# Olympic lifts


def blocks(shapes, hand):
    """The plates start on boxes."""
    x, y = hand[0], hand[1] + 50
    return behind_all(shapes, [bar(x - 58, y, 116, 404 - y, 4, SUPPORT)])


KNEES, THIGHS = ((142, 238), 30, -96), ((160, 219), 48, -94)
ON_BLOCKS = (150, 226), 40, -95


def start(place):
    return from_floor(*place)[:-2]


def from_blocks(lowered, end):
    x, y = hang(*ON_BLOCKS)
    return blocks(start(ON_BLOCKS) if lowered else end, (x, y))


ARROW_X = 360


def clean_from_blocks(lowered):
    end = caught(STANDING, 88)[:-2]
    return from_blocks(lowered, end) + up_down(ARROW_X, lowered, 230)


def power_clean_from_blocks(lowered):
    end = caught(STANDING, 88)[:-2]
    return from_blocks(lowered, end) + up_down(ARROW_X, lowered, 230)


def hang_clean_below_the_knees(lowered):
    """The bar starts just below the knees."""
    return from_floor(*KNEES) if lowered else caught(STANDING, 88)


def held_high(hip, lean, over=206, *legs, load=barbell):
    """Straight arms over the head."""
    hand = overhead(at(hip, lean, TORSO), over)
    legs = legs or (leg(hip, (200, 386)),)
    return draw(pose(hip, lean, hand, *legs, elbow=-1, hollow=True), *load(hand))


DEEP = (164, 326), 70
SPLIT = (190, 268)


def split_legs(hip):
    return leg(hip, (92, 369), -50), leg(hip, (282, 386))


def snatching(lowered, place, end, box=False):
    first = start(place)
    last = held_high(*end) if len(end) == 2 else held_high(end[0], end[1], end[2], *end[3])
    shapes = first if lowered else last
    if box:
        shapes = blocks(shapes, hang(*ON_BLOCKS))
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 230)


FLOOR_START = ((139, 299), 42, -91)
UPRIGHT = STANDING, 88
IN_SPLIT = (SPLIT, 88, 200, split_legs(SPLIT))


def power_snatch(lowered):
    """From the floor over the head; at the end one stands upright."""
    return snatching(lowered, FLOOR_START, UPRIGHT)


def split_snatch(lowered):
    """Caught over the head with one foot in front and one behind."""
    return snatching(lowered, FLOOR_START, IN_SPLIT)


def hang_snatch(lowered):
    """The bar starts at the thighs; at the end one stands upright below it."""
    return snatching(lowered, THIGHS, UPRIGHT)


def hang_snatch_below_knees(lowered):
    return snatching(lowered, KNEES, UPRIGHT)


def snatch_from_blocks(lowered):
    return snatching(lowered, ON_BLOCKS, UPRIGHT, box=True)


def power_snatch_from_blocks(lowered):
    return snatching(lowered, ON_BLOCKS, UPRIGHT, box=True)


def muscle_snatch(lowered):
    """From the thighs over the head without bending the knees again."""
    return snatching(lowered, THIGHS, UPRIGHT)


def split_clean(lowered):
    """Caught on the shoulders with one foot in front and one behind."""
    if lowered:
        return from_floor()
    hand, elbow = on_chest(SPLIT, 86)
    body = pose(SPLIT, 86, hand, *split_legs(SPLIT), hollow=True)._replace(elbow=elbow)
    return draw(body, *barbell(hand)) + up_down(ARROW_X, lowered, 230)


def clean_pull(lowered):
    """From the floor to standing tall on the toes; the arms stay straight."""
    if lowered:
        return from_floor()
    ankle = at((228, 391), 138, FOOT)
    hip = (ankle[0] + 1, ankle[1] - 182.9)
    hand = hang(hip, 90, -84)
    legs = leg(hip, ankle)._replace(toes=(228, 391))
    return draw(pose(hip, 90, hand, legs, elbow=-1, hollow=True), *barbell(hand)) + up_down(
        ARROW_X, lowered, 230
    )


def dipped(load, behind_neck=False, hip=(188, 226)):
    """The knees give way a little, the weight at the shoulders."""
    shoulder = at(hip, 88, TORSO)
    if behind_neck:
        hand = on_back(hip, 88)
        return draw(pose(hip, 88, hand, leg(hip, (200, 386)), hollow=True), *load(hand))
    hand = (shoulder[0] + 38, shoulder[1] + 4)
    return draw(
        pose(hip, 88, hand, leg(hip, (200, 386)), elbow=-1, neck=80, hollow=True), *load(hand)
    )


def driven(lowered, end, load=barbell, behind_neck=False):
    shapes = dipped(load, behind_neck) if lowered else end
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 220)


def push_press_behind_the_neck(lowered):
    """The bar starts on the upper back; the legs help to push it up."""
    return driven(lowered, held_high(STANDING, 88, 200), behind_neck=True)


def power_jerk(lowered):
    """Pushed up with the legs; at the end one stands upright below the bar."""
    return driven(lowered, held_high(*UPRIGHT))


def split_jerk(lowered):
    return driven(lowered, held_high(SPLIT, 88, 200, *split_legs(SPLIT)))


def jerk_dip_squat(lowered):
    """Only the short dip with the upright trunk, the bar stays on the shoulders."""
    hip = (184, 238) if lowered else STANDING
    shoulder = at(hip, 88, TORSO)
    hand = (shoulder[0] + 38, shoulder[1] + 4)
    body = pose(hip, 88, hand, leg(hip, (200, 386)), elbow=-1, neck=80)
    return draw(body, *barbell(hand)) + up_down(350, lowered, 230)


def snatch_balance(lowered):
    """From the upper back: one drops under the bar into a deep squat with straight
    arms. The deep squat is step 2, because the drop is what this drill is about; the
    arrow says that one stands up from there."""
    if lowered:
        hand = on_back(STANDING, 88)
        shapes = draw(
            pose(STANDING, 88, hand, leg(STANDING, (200, 386)), hollow=True), *barbell(hand)
        )
    else:
        shapes = held_high(*DEEP)
    return smaller(shapes, 0.8) + moving([(330, 200), (330, 266)], lowered)


def clean_and_press(lowered):
    """From the floor over the shoulders until the arms are straight."""
    shapes = start(FLOOR_START) if lowered else held_high(STANDING, 88, 204)
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 230)


def dumbbell_clean(lowered):
    """From beside the feet to the shoulders; at the end one stands upright."""
    hip, lean = ((139, 296), 40) if lowered else (STANDING, 88)
    hand = hang(hip, lean, -88) if lowered else at(at(hip, lean, TORSO), -8, 42)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    held = dumbbell(hand, 0 if lowered else 20)
    return draw(body, held.behind, front=held.near) + up_down(350, lowered, 230)


def kettlebell_from(lowered, bells, low, end):
    """From between the legs to the shoulder or over the head."""
    if lowered:
        hip, lean, turn = low
        hand = hang(hip, lean, turn)
        body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, neck=lean + 8, hollow=True)
        near = hanging_bell(hand, turn)[2]
        far = []
        if bells == 2:
            other = hang(hip, lean, turn + 12)
            far = hanging_bell(other, turn + 12)[2]
        return draw(body, far, front=near)
    return end


SWUNG, HUNG = ((134, 236), 26, -118), ((150, 248), 38, -100)


def at_shoulder(bells):
    hip = STANDING
    hand, elbow = racked(hip, 88)
    held = bells_at_shoulders(bells)(hand)
    return draw(pose(hip, 88, hand, leg(hip, (200, 386)), elbow=elbow, hollow=True), *held)


def bells_high(hip, lean, bells, *legs, over=206):
    def load(hand):
        far = bell((hand[0] - 24, hand[1] + 2), hand[0]) if bells == 2 else []
        return Load(far, [], bell(hand, hand[0] + 1))

    return held_high(hip, lean, over, *legs, load=load)


def kettlebell_hang_clean(lowered):
    """The weight hangs between the legs above the floor, then goes to the
    shoulder."""
    return kettlebell_from(lowered, 1, HUNG, at_shoulder(1)) + up_down(ARROW_X, lowered, 230)


def two_arm_kettlebell_clean(lowered):
    low = ((139, 296), 42, -98)
    if not lowered:
        return at_shoulder(2) + up_down(ARROW_X, lowered, 230)
    hip, lean, turn = low
    hand = hang(hip, lean, turn)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    held = two_bells((hand[0] - 14, hand[1] - 2))
    return draw(body, held.near, front=held.front) + up_down(ARROW_X, lowered, 230)


def one_arm_kettlebell_snatch(lowered):
    """In one swing from between the legs to a straight arm over the head."""
    shapes = kettlebell_from(lowered, 1, SWUNG, bells_high(STANDING, 88, 1))
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 230)


def double_kettlebell_snatch(lowered):
    shapes = kettlebell_from(lowered, 2, SWUNG, bells_high(STANDING, 88, 2))
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 230)


def one_arm_kettlebell_split_snatch(lowered):
    end = bells_high(SPLIT, 88, 1, *split_legs(SPLIT), over=200)
    return smaller(kettlebell_from(lowered, 1, SWUNG, end), 0.8) + up_down(ARROW_X, lowered, 230)


def driven_bells(lowered, bells, end):
    """The knees give way a little with the weights at the shoulders."""
    hip = (188, 226)
    hand, elbow = racked(hip, 88)
    body = pose(hip, 88, hand, leg(hip, (200, 386)), elbow=elbow, hollow=True)
    shapes = draw(body, *bells_at_shoulders(bells)(hand)) if lowered else end
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 220)


def one_arm_kettlebell_push_press(lowered):
    """The knees give way a little, then the legs help to push the weight up."""
    return driven_bells(lowered, 1, bells_high(STANDING, 88, 1))


def double_kettlebell_push_press(lowered):
    return driven_bells(lowered, 2, bells_high(STANDING, 88, 2))


def one_arm_kettlebell_jerk(lowered):
    """Under the weight the knees bend once more; at the end one stands upright."""
    return driven_bells(lowered, 1, bells_high(*UPRIGHT, 1))


def two_arm_kettlebell_jerk(lowered):
    return driven_bells(lowered, 2, bells_high(*UPRIGHT, 2))


def one_arm_kettlebell_split_jerk(lowered):
    end = bells_high(SPLIT, 88, 1, *split_legs(SPLIT), over=200)
    return driven_bells(lowered, 1, end)


def double_kettlebell_jerk(lowered):
    """On the way the feet go apart; at the end they are side by side again."""
    return driven_bells(lowered, 2, bells_high(*UPRIGHT, 2))


def kettlebell_sumo_high_pull(lowered):
    """From the front: feet wide, both hands on one handle, the elbows go high."""
    x, feet = 200, 88
    low, torso = (290, 66) if lowered else (222, 102)
    y = low - torso
    arms = front_arms(x, y, (9, 116), 1)
    if not lowered:  # the elbows also point at the viewer
        high = (SHOULDERS, 0), (74, -10), (15, 16)
        arms = [[(x + side * dx, y + dy) for dx, dy in high] for side in (-1, 1)]
    hand_y = arms[0][-1][1]
    handle = [(x - 13, hand_y + 20), (x - 15, hand_y), (x + 15, hand_y), (x + 13, hand_y + 20)]
    held = [
        line(handle, 17, CARD),
        dot((x, hand_y + 36), 28, CARD),
        line(handle, 8, WEIGHT),
        dot((x, hand_y + 36), 23, WEIGHT),
    ]
    return front_wide((x, low), torso, arms, feet, over=held) + up_down(370, lowered, 200)


# Jumps


def crouched(hip=(150, 292), lean=52, arm=-140, ankle=(200, 386)):
    """Ready to jump: the arms swing back."""
    hand = hang(hip, lean, arm)
    return draw(pose(hip, lean, hand, leg(hip, ankle), elbow=-1, hollow=True))


def in_the_air(hip, lean, hand_turn, *legs):
    hand = hang(hip, lean, hand_turn)
    return draw(pose(hip, lean, hand, *legs, elbow=-1, hollow=True))


def rocket_jump(lowered):
    """From a half squat straight up, the arms reach high."""
    hip = (200, 150)
    shapes = crouched() if lowered else in_the_air(hip, 88, 88, limb(hip, -88, -92, 28))
    return smaller(shapes, 0.76) + up_down(350, lowered, 220)


def knee_tuck_jump(lowered):
    """The knees come up to the hands."""
    if lowered:
        hip = (164, 260)
        hand = at(at(hip, 64, TORSO), -10, 66)
        shapes = draw(pose(hip, 64, hand, leg(hip, (200, 386)), elbow=-1, hollow=True))
    else:
        hip = (190, 214)
        hand = at(at(hip, 80, TORSO), -40, 78)
        shapes = draw(pose(hip, 80, hand, limb(hip, 32, -74, 50), elbow=-1, hollow=True))
    return smaller(shapes, 0.9) + up_down(380, lowered, 200)


def front_box_jump(lowered):
    """With both feet onto the box."""
    box = bar(258, 312, 120, 92, 4, SUPPORT)
    if lowered:
        shapes = moved(crouched(), -62)
    else:
        hip, foot = (260, 206), (306, 294)
        hand = at(at(hip, 66, TORSO), 14, 108)
        shapes = draw(pose(hip, 66, hand, leg(hip, foot), elbow=-1, hollow=True))
    shapes = smaller(behind_all(shapes, [box]), 0.86)
    way = [(220, 186), (234, 156), (258, 140), (288, 142)]
    return shapes + (moving(way, True) if lowered else [])


def standing_long_jump(lowered):
    """As far forward as possible with both feet."""
    if lowered:
        shapes = moved(crouched(), -56)
        way = moving([(210, 210), (240, 180), (280, 166), (320, 170)], True)
        return shapes + way
    hip = (250, 236)
    hand = at(at(hip, 66, TORSO), 10, ARM)
    return draw(pose(hip, 66, hand, limb(hip, 8, -44, 80), elbow=-1, hollow=True)) + moving(
        [(90, 200), (160, 200)], True
    )


def lunge_jump(lowered, flying=None):
    """From a lunge up into the air; `flying` gives the legs there."""
    if lowered:
        hip = (186, 300)
        legs = leg(hip, (62, 364), -65), leg(hip, (283, 386))
    else:
        hip = (186, 152)
        legs = limb(hip, -112, -128, 60), limb(hip, -62, -84, 50)
        legs = flying(hip) if flying else legs
    shoulder = at(hip, 86, TORSO)
    elbow = at(shoulder, -108 if lowered else -70, UPPER_ARM)
    hand = at(elbow, 10 if lowered else 40, FOREARM)
    return smaller(draw(pose(hip, 86, hand, *legs, elbow=-1, hollow=True)), 0.88) + up_down(
        380, lowered, 220
    )


def split_jump(lowered):
    """In the air the feet come together; they land as they stood before."""
    return lunge_jump(lowered, lambda hip: (limb(hip, -86, -94, 34), limb(hip, -80, -92, 34)))


def scissors_jump(lowered):
    """In the air the legs change places: the arrows below the feet."""
    shapes = lunge_jump(lowered)
    if lowered:
        return shapes
    ways = moving([(126, 366), (202, 366)], True), moving([(232, 388), (156, 388)], True)
    return [*shapes, *ways[0], *ways[1]]


def star_jump(lowered):
    """From the front: arms and legs spread in the air."""
    x = 205
    if lowered:
        low, torso = 276, 78
        arms = front_arms(x, low - torso, (52, 104), -1)
        shapes = front_wide((x, low), torso, arms, 40)
    else:
        low = 170
        legs = []
        for side in (-1, 1):
            hip = (x + side * 16, low)
            turn = -90 + side * 26
            knee, ankle = at(hip, turn, THIGH), at(hip, turn, THIGH + SHIN)
            legs.append([hip, knee, ankle, at(ankle, turn + side * 14, 14.56)])
        arms = front_arms(x, low - TORSO, (124, -85.9), -1)
        shapes = front((x, low), arms, legs=legs)
    return smaller(shapes, 0.8) + up_down(390, lowered, 220)


# Sleds


def walking(hip, lowered):
    """Two moments of a step."""
    if lowered:
        return leg(hip, (hip[0] - 80, 371), -44), leg(hip, (hip[0] + 34, 384), 4)
    return leg(hip, (hip[0] - 52, 380), -24), limb(hip, -18, -124, 84)


def sled_push(lowered):
    """Leaning far forward with straight arms, step after step."""
    hip = (150, 246)
    lean = 30
    hand = hang(hip, lean, -4)
    x = hand[0] + 6
    legs = walking(hip, lowered)
    return draw(
        pose(hip, lean, hand, *legs, elbow=-1, hollow=True),
        [
            line([(x, hand[1] - 34), (x, 384)], 10, WEIGHT),
            line([(x - 34, 390), (x + 52, 390)], 14, WEIGHT),
            bar(x + 8, 348, 38, 36, 4, WEIGHT),
        ],
        front=[dot(hand, 11, FIGURE)],
    ) + moving([(250, 110), (320, 110)], True)


def sled_drag_harness(lowered):
    """A strap from the hips to a sled behind the body."""
    hip = (276, 228)
    lean = 62
    hand = at(at(hip, lean, TORSO), -78, 82)
    return draw(
        pose(hip, lean, hand, *walking(hip, lowered), elbow=1, hollow=True),
        [
            line([(118, 376), (256, 236)], 6, WEIGHT),
            line([(40, 390), (126, 390)], 14, WEIGHT),
            line([(82, 384), (82, 336)], 9, WEIGHT),
            bar(52, 350, 60, 32, 4, WEIGHT),
        ],
    ) + moving([(70, 240), (140, 240)], True)


MOVEMENTS = drawn(
    olympic_squat,
    squat_with_bands,
    squat_with_chains,
    reverse_band_power_squat,
    box_squat_with_bands,
    box_squat_with_chains,
    reverse_band_box_squat,
    deadlift_with_bands,
    deadlift_with_chains,
    reverse_band_deadlift,
    rack_pull_with_bands,
    sumo_deadlift_with_bands,
    sumo_deadlift_with_chains,
    reverse_band_sumo_deadlift,
    squats_with_bands,
    band_good_morning,
    good_morning_off_pins,
    hanging_bar_good_morning,
    one_leg_barbell_squat,
    suspended_split_squat,
    smith_machine_pistol_squat,
    weighted_sissy_squat,
    single_leg_high_box_squat,
    one_arm_overhead_kettlebell_squats,
    frankenstein_squat,
    one_arm_side_deadlift,
    lunge_pass_through,
    calf_raise_on_a_dumbbell,
    calf_raises_with_bands,
    donkey_calf_raises,
    hip_lift_with_band,
    hip_extension_with_bands,
    hip_flexion_with_band,
    leg_lift,
    flutter_kicks,
    seated_band_hamstring_curl,
    natural_glute_ham_raise,
    platform_hamstring_slides,
    clean_from_blocks,
    power_clean_from_blocks,
    hang_clean_below_the_knees,
    split_clean,
    clean_pull,
    clean_and_press,
    dumbbell_clean,
    power_snatch,
    split_snatch,
    hang_snatch,
    hang_snatch_below_knees,
    snatch_from_blocks,
    power_snatch_from_blocks,
    muscle_snatch,
    snatch_balance,
    push_press_behind_the_neck,
    power_jerk,
    split_jerk,
    jerk_dip_squat,
    kettlebell_hang_clean,
    two_arm_kettlebell_clean,
    one_arm_kettlebell_snatch,
    double_kettlebell_snatch,
    one_arm_kettlebell_split_snatch,
    one_arm_kettlebell_push_press,
    double_kettlebell_push_press,
    one_arm_kettlebell_jerk,
    two_arm_kettlebell_jerk,
    one_arm_kettlebell_split_jerk,
    double_kettlebell_jerk,
    kettlebell_sumo_high_pull,
    rocket_jump,
    knee_tuck_jump,
    front_box_jump,
    standing_long_jump,
    split_jump,
    scissors_jump,
    star_jump,
    sled_push,
    sled_drag_harness,
)
