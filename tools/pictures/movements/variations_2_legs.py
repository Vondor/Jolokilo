# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""More variations of squat, lunge, leg curl, hip thrust and calf raise."""

import math

from ..parts import (
    CARD,
    FIGURE,
    FOOT,
    FOREARM,
    SHIN,
    SUPPORT,
    THIGH,
    TORSO,
    UPPER_ARM,
    WEIGHT,
    Leg,
    at,
    bar,
    barbell,
    bench,
    dot,
    draw,
    drawn,
    front,
    front_arms,
    front_wide,
    hang,
    hips,
    joint,
    kneeling,
    leg,
    lever,
    line,
    low_tower,
    moving,
    on_back,
    pose,
    smaller,
    swing,
    up_down,
)
from .batch_1 import heels, leg_extension, on_toes
from .variations_legs import NOTHING, dumbbell_step_ups, on_shoulders, squatting
from .variations_push import one_above

# Squats and lunges


def box_squat(lowered):
    """The hips go back until they sit on the box."""
    box = [bar(92, 324, 72, 78, 4, SUPPORT)]
    return squatting(lowered, on_shoulders, barbell, 54, (134, 303), box)


def plie_dumbbell_squat(lowered):
    """From the front: feet wide, trunk upright, one dumbbell between the legs."""
    x, feet, torso = 200, 92, 100
    low = 292 if lowered else 222
    arms = front_arms(x, low - torso, (11, 118), 1)
    held = one_above((x, arms[0][-1][1] + 30)).near
    shapes = front_wide((x, low), torso, arms, feet)
    return [*shapes[:-2], *held, *shapes[-2:]] + up_down(400, lowered, 200)


def hack_squat(lowered):
    """The back and the shoulders on a sled that runs on a slope.

    The feet stand well in front of the hips on a plate at a right angle to the
    slope, so that below the thighs are parallel to it, the heels stay down and the
    knees don't pass the toes. The weight sits on the outside of the sled, behind
    the back, where nothing hides it.
    """
    slope, ankle = 120, (340, 362)
    out = slope - 90
    under = at(ankle, out + 180, 64)
    hip = at(under, slope, 86 if lowered else 171)
    shoulder = at(hip, slope, TORSO)
    sole = at(ankle, slope + 180, 23)
    foot_plate = [at(sole, out + 180, 26), at(sole, out, 50)]
    track = at(under, out + 180, 48)
    rail = [at(track, slope, 318), at(track, slope, (track[1] - 398) / math.sin(math.radians(slope)))]
    pad = [at(at(hip, out + 180, 31), slope, along) for along in (-14, 118)]
    top_pad = [at(at(shoulder, out, side), slope, 16) for side in (-30, 2)]
    middle = at(pad[0], slope, 66)
    plate = at(middle, out + 180, 64)
    hand = at(at(shoulder, out, 44), slope, 10)
    handle = [top_pad[1], at(hand, out, 16)]
    return draw(
        pose(hip, slope, hand, leg(hip, ankle, out), elbow=-1, neck=slope - 14),
        [
            line(rail, 10, SUPPORT),
            line([rail[1], (foot_plate[1][0], 398), foot_plate[1]], 10, SUPPORT),
            line(foot_plate, 12, SUPPORT),
            line([middle, plate], 14, WEIGHT),
            dot(plate, 46, WEIGHT),
            dot(plate, 8, CARD),
            line(pad, 16, WEIGHT),
        ],
        front=[
            line(handle, 17, CARD),
            line(top_pad, 22, CARD),
            line(handle, 8, WEIGHT),
            line(top_pad, 13, WEIGHT),
            dot(hand, 14, CARD),
            dot(hand, 11, FIGURE),
        ],
    ) + moving([(404, 250), (368, 188)], not lowered)


def onward(y):
    """Walking lunges go forward with every step."""
    return moving([(300, y), (366, y)], True)


def barbell_walking_lunge(lowered):
    return walking_lunge(lowered, lambda hip: on_back(hip, 88), barbell)


def walking_lunge(lowered, hand, load=None):
    """Down, then up and on: the other leg swings to the front for the next step."""
    if lowered:
        hip = (186, 300)
        legs = leg(hip, (62, 364), -65), leg(hip, (283, 386))
    else:
        hip = (186, 203.05)
        knee = at(hip, -22, THIGH)
        ankle = at(knee, -104, SHIN)
        legs = Leg(knee, ankle, at(ankle, -6, FOOT)), leg(hip, (182, 386))
    grip = hand(hip)
    held = load(grip) if load else NOTHING
    body = pose(hip, 88, grip, *legs)
    return draw(body, *held) + up_down(370, lowered) + onward(120)


def bodyweight_walking_lunge(lowered):
    """Hands on the hips."""
    return walking_lunge(lowered, lambda hip: (hip[0] + 8, hip[1] - 12))


def barbell_step_ups(lowered):
    return dumbbell_step_ups(lowered, barbell, on_shoulders=True)


# Lifts bent forward


def pull_through(lowered):
    """With the back to a low pulley, the cable between the legs: the hips go
    back, then forward."""
    hip, lean = ((208, 224), 12) if lowered else ((272, 203.05), 88)
    hand = hang(hip, lean, -128 if lowered else -82)
    post, pulley = 72, (106, 372)
    lifted = 0 if lowered else 60
    held = [
        line([(post, 100), (post, 400)], 10, SUPPORT),
        line([(post, pulley[1]), pulley], 10, SUPPORT),
        line([hand, pulley], 5, WEIGHT),
        dot(pulley, 12, SUPPORT),
        dot(pulley, 5, CARD),
        *(bar(post - 26, 326 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
    ]
    body = pose(
        hip, lean, hand, leg(hip, (274, 386)), elbow=-1, neck=22 if lowered else None, hollow=True
    )
    return draw(body, held, front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)]) + hips(
        142 if lowered else 184, hip[1], lowered
    )


def bell(hand, turn):
    """A kettlebell at the end of an arm that points to `turn`."""
    ball = at(hand, turn, 32)
    handle = [
        at(at(hand, turn, along), turn + 90, out)
        for along, out in ((18, -12), (-3, -13), (-3, 13), (18, 12))
    ]
    return (
        [],
        [],
        [
            line(handle, 17, CARD),
            dot(ball, 28, CARD),
            line(handle, 7, WEIGHT),
            dot(ball, 23, WEIGHT),
        ],
    )


def one_arm_kettlebell_swings(lowered):
    """From between the legs up to the chest; the hips do the work, not the arm.
    The other arm swings back, so that one sees that only one holds the weight."""
    hip, lean = ((134, 232), 22) if lowered else ((190, 203.05), 90)
    turn = -122 if lowered else -4
    hand = hang(hip, lean, turn)
    body = pose(
        hip, lean, hand, leg(hip, (192, 386)), elbow=-1, neck=32 if lowered else None, hollow=True
    )
    shoulder, back = at(hip, lean, TORSO), -90 if lowered else -118
    elbow = at(shoulder, back, UPPER_ARM)
    free = [shoulder, elbow, at(elbow, back + 14, FOREARM)]
    return draw(body, [line(free, 20, FIGURE)], *bell(hand, turn)[1:]) + moving(
        swing((192, 110), 196, -66, -30), not lowered
    )


# Hips on the floor


def bridge(lowered, load=None, lifted=None):
    """Shoulders on the floor, the hips rise until trunk and thighs are one line."""
    shoulder = (128, 379)
    lean = 180 if lowered else 208
    hip = at(shoulder, lean - 180, TORSO)
    working = leg(hip, (318, 386))
    legs = [working] if lifted is None else [lifted(hip), working]
    hand = at(hip, 74 if lowered else 92, 33) if load else at(shoulder, -4, 121.8)
    held = load(hand) if load else NOTHING
    return draw(pose(hip, lean, hand, *legs, elbow=-1, neck=176), *held) + up_down(
        400, lowered, 270
    )


def barbell_glute_bridge(lowered):
    return bridge(lowered, barbell)


def butt_lift_bridge(lowered):
    return bridge(lowered)


def single_leg_glute_bridge(lowered):
    """The other knee stays over the belly."""

    def tucked(hip):
        knee = at(hip, 118 if lowered else 128, THIGH)
        ankle = at(knee, 18 if lowered else 14, SHIN)
        return Leg(knee, ankle, at(ankle, 66, FOOT))

    return bridge(lowered, lifted=tucked)


def glute_kickback(lowered):
    """On hands and knees: one leg rises until the thigh is in line with the back."""
    hip, lean = (196, 294), 12
    shoulder = at(hip, lean, TORSO)
    hand = (shoulder[0] + 6, 390)
    stays = kneeling(hip)
    if lowered:
        moves = kneeling(hip, (2 * hip[0] - stays.knee[0], 386))
    else:
        knee = at(hip, 176, THIGH)
        ankle = at(knee, 88, SHIN)
        moves = Leg(knee, ankle, at(ankle, 166, FOOT))
    return draw(pose(hip, lean, hand, stays, moves, elbow=-1, neck=lean + 8)) + moving(
        swing(hip, 158, 199, 166), not lowered
    )


def one_legged_cable_kickback(lowered):
    """Holding on to the tower: the leg with the cuff goes back, almost straight."""
    hip, lean = (188, 206), 72
    hand = (330, 150)
    turn = -108 if lowered else -136
    knee = at(hip, -66 if lowered else -128, THIGH)
    ankle = at(knee, turn, SHIN)
    moves = Leg(knee, ankle, at(ankle, turn + 88, FOOT))
    held = low_tower(at(ankle, turn + 180, 6), 0 if lowered else 60, (300, 384), 346)
    cable = held.behind[2]
    tower = [shape for shape in held.behind if shape is not cable]
    cuff = [at(ankle, turn + side, 11) for side in (90, -90)]
    return draw(
        pose(hip, lean, hand, leg(hip, (196, 386)), moves, elbow=-1),
        tower,
        [cable, line(cuff, 18, CARD), line(cuff, 11, WEIGHT)],
    ) + moving([(124, 226), (58, 226)], not lowered)


# Machines for the legs


def seated_leg_curl(lowered):
    """From straight legs the pad goes down and back under the seat; a second pad
    holds the thighs."""
    hip, shin = (170, 266), -4 if lowered else -104
    knee = at(hip, 0, THIGH)
    ankle = at(knee, shin, SHIN)
    pad = at(at(knee, shin, 76), shin - 90, 27)
    return draw(
        pose(hip, 106, (170, 282), Leg(knee, ankle, at(ankle, shin + 80, FOOT)), elbow=-1, neck=98),
        [
            *bench((142, 293), (232, 293), 160, 216),
            line([(124, 288), (94, 168)], 20, SUPPORT),
        ],
        front=[
            line([(232, 242), (232, 204)], 10, SUPPORT),
            line([(214, 242), (250, 242)], 16, SUPPORT),
            *lever(knee, pad),
        ],
    ) + moving(swing(knee, 132, -72, -30), lowered)


def standing_leg_curl(lowered):
    """Leaning forward on the machine, one heel comes up."""
    hip, lean = (196, 208), 56
    turn = -112 if lowered else 172
    thigh = -86
    knee = at(hip, thigh, THIGH)
    ankle = at(knee, turn, SHIN)
    pad = at(at(knee, turn, 72), turn - 90, 26)
    stands = leg(hip, (214, 386))
    shoulder = at(hip, lean, TORSO)
    rest = [at(at(hip, lean, along), lean - 90, 34) for along in (-4, 58)]
    return draw(
        pose(
            hip, lean, (306, 216), stands, Leg(knee, ankle, at(ankle, turn + 104, FOOT)), elbow=-1
        ),
        [
            line(rest, 20, SUPPORT),
            line([rest[0], (300, 270), (300, 398)], 10, SUPPORT),
            line([(226, 399), (330, 399)], 10, SUPPORT),
            line([(shoulder[0] + 30, 262), (306, 262), (306, 216)], 10, SUPPORT),
        ],
        front=lever(knee, pad),
    ) + moving(swing(knee, 128, 228, 192), not lowered)


def single_leg_leg_extension(lowered):
    """The other leg stays down."""
    shapes = leg_extension(lowered)
    if lowered:
        return shapes
    knee = at((178, 276), 0, THIGH)
    ankle = at(knee, -100, SHIN)
    other = [knee, ankle, at(ankle, -15, FOOT)]
    first = next(i for i, shape in enumerate(shapes) if shape[0] == "line" and shape[3] == 34)
    return [*shapes[:first], line(other, 34, CARD), line(other, 24, FIGURE), *shapes[first:]]


def knees_apart(lowered, out, inside):
    """From the front on the machine; the thighs point at the viewer, so they look
    short. The pads lie `inside` or outside the knees."""
    x, low = 230, 270
    knee = 88 if out else 28
    legs = [
        [
            (x + side * dx, low + dy)
            for dx, dy in (
                (16, 0),
                (knee, 14),
                (knee + (8 if out else 2), 14 + SHIN),
                (knee + (18 if out else 9), 20 + SHIN),
            )
        ]
        for side in (-1, 1)
    ]
    arms = front_arms(x, low - TORSO, (72, 104), -1)
    pads = []
    for side in (-1, 1):
        px = x + side * (knee + (-22 if inside else 23))
        ends = [(px, low + 16), (px, low + 58)]
        pads += [line(ends, 22, CARD), line(ends, 13, WEIGHT)]
    rest = [
        line([(x, low - 74), (x, low - 8)], 108, SUPPORT),
        line([(x, low + 24), (x, 398)], 10, SUPPORT),
        line([(x - 28, 399), (x + 28, 399)], 10, SUPPORT),
        line([(x - 62, low + 24), (x + 62, low + 24)], 20, SUPPORT),
    ]
    ways = [
        shape
        for side in (-1, 1)
        for shape in moving([(x + side * 138, 250), (x + side * 190, 250)], out)
    ]
    return front((x, low), arms, legs=legs, behind=rest, over=pads) + ways


def thigh_abductor(lowered):
    """The knees push the pads outwards."""
    return knees_apart(lowered, not lowered, inside=False)


def thigh_adductor(lowered):
    """The knees press the pads together."""
    return knees_apart(lowered, lowered, inside=True)


# Calves


def calf_press_on_the_leg_press_machine(lowered):
    """The legs stay almost straight: only the balls of the feet push the sled.
    They stand on its lower edge, so the heels are free and first sink past it."""
    hip, foot = (150, 322), 156 if lowered else 104
    ankle = at(hip, 45, 178)
    ball = at(ankle, foot, FOOT)
    toes = at(ball, 135, 16)  # they stay flat on the plate
    sole = at(ball, 45, 18)
    rail, pad = at(hip, -90, 78), at(hip, 228, 33)
    middle = at(sole, 135, 26)
    plate = at(middle, 45, 42)
    down = (rail[0] - plate[0] + rail[1] - plate[1]) / math.sqrt(2)
    return draw(
        pose(
            hip,
            138,
            (152, 346),
            Leg(joint(hip, ankle, THIGH, SHIN, 1), ankle, ball),
            elbow=-1,
            neck=125,
        ),
        [
            line([rail, at(rail, 45, 330)], 10, SUPPORT),
            *bench(at(pad, 138, 135), at(pad, 138, -14), 80),
            line([middle, plate, at(plate, -45, down - 8)], 12, WEIGHT),
            line([at(sole, -45, 8), at(sole, 135, 60)], 12, WEIGHT),
            dot(plate, 32, WEIGHT),
            dot(plate, 7, CARD),
            line([ball, toes], 22, FIGURE),
        ],
    ) + moving([(350, 340), (395, 295)], not lowered)


def standing_barbell_calf_raise(lowered):
    hip, feet, block = on_toes(lowered)
    hand = on_back(hip, 88)
    held = barbell(hand)
    shapes = draw(pose(hip, 88, hand, feet), [*held.behind, *block], [], held.front)
    return smaller(shapes, 0.88) + heels(lowered)


MOVEMENTS = drawn(
    box_squat,
    plie_dumbbell_squat,
    hack_squat,
    barbell_walking_lunge,
    bodyweight_walking_lunge,
    barbell_step_ups,
    pull_through,
    one_arm_kettlebell_swings,
    barbell_glute_bridge,
    butt_lift_bridge,
    single_leg_glute_bridge,
    glute_kickback,
    one_legged_cable_kickback,
    seated_leg_curl,
    standing_leg_curl,
    single_leg_leg_extension,
    thigh_abductor,
    thigh_adductor,
    calf_press_on_the_leg_press_machine,
    standing_barbell_calf_raise,
)
