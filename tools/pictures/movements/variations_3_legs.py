# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Third round for the legs: squats, deadlifts, lunges, calves, lifts from the floor."""

import math

from ..extras import bare_bar, bare_bar_along, bells_at_shoulders, racked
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
    Load,
    at,
    bar,
    barbell,
    bench,
    disc,
    dot,
    draw,
    drawn,
    dumbbell,
    front,
    front_arms,
    hang,
    hips,
    joint,
    kettlebell,
    kneeling,
    leg,
    line,
    low_tower,
    moving,
    on_back,
    pose,
    smaller,
    smith,
    swing,
    up_down,
)
from .variations_3_push import bell
from .variations_legs import on_chest, squatting

ARM = UPPER_ARM + FOREARM - 0.1
STANDING = (198, 203.05)


# Squats


def dumbbell_squat_to_a_bench(lowered):
    """Until the hips touch the bench, a dumbbell in each hand."""

    def hold(hip, lean):
        return hang(hip, lean, -90), -1

    pad = bench((92, 334), (152, 334), 104, 140)
    return squatting(lowered, hold, dumbbell, 56, (136, 303), pad)


def front_barbell_squat_to_a_bench(lowered):
    pad = bench((92, 334), (152, 334), 104, 140)
    return squatting(lowered, on_chest, barbell, 62, (138, 303), pad)


def zercher_squats(lowered):
    """The bar lies in the bend of the elbows, the hands are up."""
    hip, lean = ((153, 324), 62) if lowered else ((198, 206), 88)
    shoulder = at(hip, lean, TORSO)
    elbow = at(shoulder, -74, UPPER_ARM)
    hand = at(elbow, 46, FOREARM)
    held = barbell((elbow[0] + 11, elbow[1] - 14))
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    return draw(body, held.behind, front=held.front) + up_down(
        360, lowered, 310 if lowered else 200
    )


def overhead(shoulder, over):
    """Straight arms up; `over` is the x above which the hands are."""
    return over, shoulder[1] - math.sqrt(ARM**2 - (over - shoulder[0]) ** 2)


def overhead_squat(lowered):
    """The bar stays over the middle of the feet, the arms straight."""
    hip, lean = ((164, 326), 70) if lowered else (STANDING, 88)
    hand = overhead(at(hip, lean, TORSO), 206)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    return smaller(draw(body, *barbell(hand)), 0.8) + up_down(350, lowered, 230)


def chair_squat(lowered):
    """In the Smith machine with the feet far in front: as if sitting on a chair."""
    hip = (180, 303) if lowered else (180, 224)
    hand = on_back(hip, 88)
    body = pose(hip, 88, hand, leg(hip, (258, 386)))
    return draw(body, *smith(hand)) + up_down(350, lowered, 240)


def barbell_hack_squat(lowered):
    """The bar hangs behind the legs."""
    hip, lean = ((150, 308), 64) if lowered else ((198, 206), 88)
    hand = hang(hip, lean, -114 if lowered else -100)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    return draw(body, *barbell(hand)) + up_down(350, lowered, 250)


def kneeling_squat(lowered):
    """On the knees: the hips go back to the heels and up again."""
    knee = (246, 386)
    hip, lean = (at(knee, 146, THIGH), 62) if lowered else (at(knee, 94, THIGH), 88)
    hand = on_back(hip, lean)
    body = pose(hip, lean, hand, kneeling(hip, knee), hollow=True)
    return draw(body, *bare_bar(hand)) + up_down(370, lowered, 230)


def freehand_jump_squat(lowered):
    """Arms crossed on the chest: down, then a jump."""
    hip, lean = ((158, 326), 60) if lowered else ((200, 134), 88)
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, lean - 118, 42)
    if lowered:
        legs = leg(hip, (200, 386))
    else:
        knee = at(hip, -88, THIGH)
        ankle = at(knee, -95, SHIN)
        legs = Leg(knee, ankle, at(ankle, -58, FOOT))
    body = pose(hip, lean, hand, legs, elbow=-1, hollow=True)
    return smaller(draw(body), 0.88) + up_down(350, lowered, 220)


def kettlebell_pistol_squat(lowered):
    """On one leg; the other one points forward, clear of the floor."""
    hip, lean = ((154, 322), 54) if lowered else (STANDING, 88)
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -14 if lowered else -24, 60 if lowered else 46)
    turn = -4 if lowered else -66
    knee = at(hip, turn, THIGH)
    ankle = at(knee, turn - (0 if lowered else 8), SHIN)
    free = Leg(knee, ankle, at(ankle, turn + 76, FOOT))
    body = pose(hip, lean, hand, free, leg(hip, (200, 386)), elbow=-1, hollow=True)
    return draw(body, *kettlebell(hand)) + up_down(410, lowered, 200)


def two_bells(hand):
    """A kettlebell in each hand: the far one shows beside the near one."""
    near = kettlebell(hand)
    far = kettlebell((hand[0] + 26, hand[1] - 12))
    return Load([], far.front, near.front)


def front_squats_with_two_kettlebells(lowered):
    return squatting(lowered, racked, bells_at_shoulders(2), 68, (158, 326))


# Split squats and steps


def smith_single_leg_split_squat(lowered):
    """The back foot lies on a bench, the bar stays on its rail."""
    hip = (190, 300) if lowered else (190, 222)
    hand = on_back(hip, 88)
    legs = leg(hip, (84, 312), 200), leg(hip, (256, 386))
    held = smith(hand, post=-54)
    return draw(
        pose(hip, 88, hand, *legs),
        [*held.behind[:-1], *bench((36, 340), (100, 340), 48, 88), held.behind[-1]],
        front=held.front,
    ) + up_down(370, lowered)


def elevated_back_lunge(lowered):
    """From a low platform one foot goes back to the floor."""
    ankle = (270, 366)
    hip = (173, 289) if lowered else (268, 366 - 182.95)
    other = leg(hip, (56, 366), -62) if lowered else leg(hip, ankle)
    hand = on_back(hip, 88)
    held = barbell(hand)
    way = [(124, 318), (62, 318)] if lowered else [(204, 372), (138, 372)]
    return draw(
        pose(hip, 88, hand, other, leg(hip, ankle)),
        [bar(236, 384, 90, 20, 4, SUPPORT), *held.behind],
        front=held.front,
    ) + moving(way, lowered)


def step_up_with_knee_raise(lowered):
    """One foot on the box; up there the other knee comes high."""
    step = (258, 314)
    hip, lean = ((176, 214), 80) if lowered else ((256, 314 - 182.9), 88)
    if lowered:
        other = leg(hip, (160, 386))
    else:
        knee = at(hip, 8, THIGH)
        ankle = at(knee, -92, SHIN)
        other = Leg(knee, ankle, at(ankle, -8, FOOT))
    hand = hang(hip, lean, -96)
    shapes = draw(
        pose(hip, lean, hand, other, leg(hip, step), elbow=-1),
        [bar(216, 332, 100, 72, 4, SUPPORT)],
    )
    return smaller(shapes, 0.8) + up_down(390, lowered, 200)


def barbell_side_split_squat(lowered):
    """From the front: feet wide apart, the weight goes over one bent leg."""
    x, low = (236, 287) if lowered else (190, 234)
    feet = (70, 383), (310, 383)
    legs = []
    for side, ankle in zip((-1, 1), feet):
        start = (x + side * 16, low)
        knee = joint(start, ankle, THIGH, SHIN, side)
        legs.append([start, knee, ankle, (ankle[0] + side * 14, ankle[1] + 4)])
    y = low - TORSO
    return front(
        (x, low), front_arms(x, y, (78, 0), -1), legs=legs, behind=bare_bar_along((x, y - 2))
    ) + moving([(420, 200), (420, 266)], lowered)


# Deadlifts


def raised(height):
    """What one stands on to get a longer way down; wide enough to be seen beside a
    plate."""
    return bar(126, 404 - height, 188, height, 4, SUPPORT)


def deficit_deadlift(lowered):
    """Standing on a block, so the bar starts deeper on the shins."""
    hip, lean = ((120, 263), 18) if lowered else ((186, 183.05), 88)
    hand = hang(hip, lean, -90 if lowered else -83)
    held = barbell(hand)
    body = pose(
        hip, lean, hand, leg(hip, (188, 366)), elbow=-1, neck=20 if lowered else None, hollow=True
    )
    ways = up_down(350, lowered) + hips(52 if lowered else 86, hip[1], lowered)
    return draw(body, [raised(20), *held.behind], front=held.front) + ways


def romanian_deadlift_from_deficit(lowered):
    hip, lean = ((134, 207), 8) if lowered else ((198, 183.05), 88)
    hand = hang(hip, lean, -100 if lowered else -83)
    held = barbell(hand)
    body = pose(
        hip, lean, hand, leg(hip, (200, 366)), elbow=-1, neck=18 if lowered else None, hollow=True
    )
    return draw(body, [raised(20), *held.behind], front=held.front) + hips(
        58 if lowered else 98, hip[1], lowered
    )


def rack_pulls(lowered):
    """The bar starts on the pins of a rack at the height of the knees."""
    hip, lean = ((142, 228), 36) if lowered else (STANDING, 88)
    low = hang((142, 228), 36, -94)
    hand = low if lowered else hang(hip, lean, -83)
    held = barbell(hand)
    pins = low[1] + 9
    rack = [
        line([(312, 90), (312, 398)], 10, SUPPORT),
        line([(146, 399), (330, 399)], 10, SUPPORT),
        line([(150, pins), (312, pins)], 10, SUPPORT),
    ]
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    ways = up_down(376, lowered) + hips(66 if lowered else 98, hip[1], lowered)
    return draw(body, [*rack, *held.behind], front=held.front) + ways


def clean_deadlift(lowered):
    """Lower hips and a more upright trunk than in the deadlift."""
    hip, lean = ((139, 299), 42) if lowered else (STANDING, 88)
    hand = hang(hip, lean, -91 if lowered else -83)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    return draw(body, *barbell(hand)) + up_down(350, lowered)


def smith_machine_stiff_legged_deadlift(lowered):
    """As with a free bar, but this one stays on its rail."""
    top = hang(STANDING, 88, -83)
    hip, lean = ((150, 211), 6) if lowered else (STANDING, 88)
    shoulder = at(hip, lean, TORSO)
    down = shoulder[1] + math.sqrt(ARM**2 - (top[0] - shoulder[0]) ** 2)
    hand = (top[0], down) if lowered else top
    body = pose(
        hip, lean, hand, leg(hip, (200, 386)), elbow=-1, neck=16 if lowered else None, hollow=True
    )
    return draw(body, *smith(hand)) + hips(72 if lowered else 98, hip[1], lowered)


def stiff_leg_barbell_good_morning(lowered):
    """The knees stay almost straight."""
    hip, lean = ((161, 208), 14) if lowered else (STANDING, 88)
    hand = on_back(hip, lean, 80 if lowered else 65)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), neck=20 if lowered else None, hollow=True)
    return draw(body, *barbell(hand)) + hips(76 if lowered else 98, hip[1], lowered)


def seated_good_mornings(lowered):
    """Sitting on a bench: the back stays held while it leans forward."""
    hip, lean = (150, 296), 36 if lowered else 86
    hand = on_back(hip, lean, 78 if lowered else 65)
    held = bare_bar(hand)
    return draw(
        pose(hip, lean, hand, leg(hip, (246, 386)), neck=42 if lowered else None, hollow=True),
        [*bench((106, 327), (186, 327), 122, 170), *held.behind],
        front=held.front,
    ) + moving(swing(hip, 186, 56, 24), lowered)


def kettlebell_one_legged_deadlift(lowered):
    """On one leg; the other one goes back in line with the trunk."""
    hip, lean = ((222, 212), 8) if lowered else ((232, 203.05), 88)
    hand = hang(hip, lean, -90)
    turn = 184 if lowered else -96
    knee = at(hip, turn, THIGH)
    ankle = at(knee, turn - (0 if lowered else 42), SHIN)
    free = Leg(knee, ankle, at(ankle, turn + (76 if lowered else 40), FOOT))
    body = pose(
        hip,
        lean,
        hand,
        free,
        leg(hip, (236, 386)),
        elbow=-1,
        neck=18 if lowered else None,
        hollow=True,
    )
    return draw(body, *kettlebell((hand[0] - 8, hand[1] - 8))) + up_down(420, lowered, 270)


def farmers_walk(lowered):
    """Upright with a heavy weight in each hand, step after step."""
    hip = (200, 206)
    if lowered:  # the feet far apart
        legs = leg(hip, (142, 370), -50), leg(hip, (256, 379), 14)
    else:  # one foot stands, the other one passes it
        knee = at(hip, -66, THIGH)
        ankle = at(knee, -124, SHIN)
        legs = Leg(knee, ankle, at(ankle, -34, FOOT)), leg(hip, (198, 386))
    hand = hang(hip, 88, -90)
    held = dumbbell(hand, size=1.45, thick=20)
    return draw(pose(hip, 88, hand, *legs, elbow=-1), *held) + moving(
        [(340, 200), (406, 200)], True
    )


# Hips and the back of the thighs


def physioball_hip_bridge(lowered):
    """The shoulder blades on the ball, the hips rise until the body is level."""
    shoulder, lean = (128, 288), 140 if lowered else 180
    hip = at(shoulder, lean + 180, TORSO)
    hand = at(at(shoulder, lean + 180, 52), lean - 90, 30)
    return draw(
        pose(hip, lean, hand, leg(hip, (318, 386)), elbow=-1),
        [dot((112, 354), 50, SUPPORT)],
    ) + up_down(400, lowered)


def ball_leg_curl(lowered):
    """The hips stay up; the heels pull the ball towards the body."""
    shoulder = (92, 379)
    if lowered:
        lean, ankle = 195, at(shoulder, 15, TORSO + THIGH + SHIN - 0.1)
    else:
        lean, ankle = 214, (292, at(shoulder, 15, TORSO + THIGH + SHIN)[1])
    hip = at(shoulder, lean - 180, TORSO)
    ball = (ankle[0], 356)
    return draw(
        pose(hip, lean, at(shoulder, -4, ARM), leg(hip, ankle, 78), elbow=-1, neck=176),
        [dot(ball, 46, SUPPORT)],
    ) + moving([(270, 230), (336, 230)], lowered)


def glute_ham_raise(lowered):
    """The feet are held, the pad is just above the knees: the knees bend until
    the body is upright."""
    knee, turn = (152, 272), -4 if lowered else 78
    ankle = at(knee, 180, SHIN)
    hip = at(knee, turn, THIGH)
    shoulder = at(hip, turn, TORSO)
    hand = at(at(shoulder, turn + 180, 24), turn - 90, 36)
    plate = [(ankle[0] - 18, 246), (ankle[0] - 18, 312)]
    return draw(
        pose(hip, turn, hand, Leg(knee, ankle, at(ankle, -86, FOOT)), elbow=-1, hollow=False),
        [
            line(plate, 10, SUPPORT),
            line([(plate[0][0], 330), (182, 330)], 10, SUPPORT),
            line([plate[1], (plate[1][0], 398)], 10, SUPPORT),
            line([(182, 306), (182, 398)], 10, SUPPORT),
            line([(plate[1][0], 399), (232, 399)], 10, SUPPORT),
            dot((186, 306), 21, SUPPORT),
        ],
        front=[dot((ankle[0] + 14, 250), 11, SUPPORT)],
    ) + moving(swing(knee, 236, 16, 46), not lowered)


def floor_glute_ham_raise(lowered):
    """On the knees, the feet held under a bar: the body goes forward in one line
    and comes back up."""
    knee, turn = (146, 386), 24 if lowered else 88
    hip = at(knee, turn, THIGH)
    shoulder = at(hip, turn, TORSO)
    hand = at(shoulder, -56 if lowered else -40, 84 if lowered else 60)
    legs = kneeling(hip, knee)
    return draw(
        pose(hip, turn, hand, legs, elbow=-1),
        [line([(70, 340), (70, 398)], 10, SUPPORT)],
        front=[dot((70, 366), 14, SUPPORT)],
    ) + moving(swing(knee, 222, 40, 66), not lowered)


def cable_hip_adduction(lowered):
    """From the front: the leg with the cuff goes from the pulley across in front
    of the other one."""
    x, low = 170, 200
    ankle = at((x + 16, low), -62 if lowered else -104, THIGH + SHIN - 0.1)
    stand = [(x - 16, low), (x - 16, low + THIGH), (x - 18, low + THIGH + 89.878)]
    stand.append((x - 26.285, low + THIGH + 95.478))
    move = [(x + 16, low), at((x + 16, low), -62 if lowered else -104, THIGH), ankle]
    move.append((ankle[0] + 7.071, ankle[1] + 7.071))
    post = 376
    held = low_tower((ankle[0] + 8, ankle[1] - 14), 0 if lowered else 60, (330, 380), post)
    cable = held.behind[2]
    tower = [shape for shape in held.behind if shape is not cable]
    arms = front_arms(x, low - TORSO, (122, 66), -1)
    arms[0] = front_arms(x, low - TORSO, (44, 84), 1)[0]
    grip = [line([arms[1][-1], (post, arms[1][-1][1])], 8, SUPPORT)]
    turn = -62 if lowered else -104
    cuff = [at(at((x + 16, low), turn, THIGH + 72), turn + side, 11) for side in (90, -90)]
    return front(
        (x, low),
        arms,
        legs=[stand, move],
        behind=[*tower, *grip],
        near=[cable, line(cuff, 18, CARD), line(cuff, 11, WEIGHT)],
    ) + moving([(276, 262), (336, 262)], lowered)


# Leg machines


def smith_machine_leg_press(lowered):
    """Lying under the bar, the middle of the feet pushes it straight up; the knees
    come over the belly."""
    hip = (222, 379)
    ankle = (226, 276) if lowered else (226, 200)
    toes = at(ankle, 172, FOOT)
    middle = (ankle[0] - 12, ankle[1] - 21)
    held = smith(middle)
    return draw(
        pose(
            hip,
            180,
            at(at(hip, 180, TORSO), -4, ARM),
            Leg(joint(hip, ankle, THIGH, SHIN, 1), ankle, toes),
            elbow=-1,
            neck=176,
        ),
        held.behind,
        front=held.front,
    ) + up_down(370, lowered, 230)


def lying_machine_squat(lowered):
    """Lying on a sled with pads at the shoulders: the feet stay on the plate and
    push the body away from it."""
    ankle = (366, 268)
    hip = (276, 296) if lowered else (192, 296)
    shoulder = at(hip, 180, TORSO)
    under = hip[1] + 32
    return draw(
        pose(hip, 180, (shoulder[0] + 30, shoulder[1] - 42), leg(hip, ankle, 84), elbow=-1),
        [
            line([(44, 352), (404, 352)], 10, SUPPORT),
            line([(hip[0], 336), (424, 336)], 5, WEIGHT),
            line([(424, 190), (424, 398)], 10, SUPPORT),
            *(bar(400, 382 - 17 * i - (0 if lowered else 60), 48, 14, 3, WEIGHT) for i in range(4)),
            line([(60, 352), (60, 398)], 10, SUPPORT),
            line([(404, 352), (404, 398)], 10, SUPPORT),
            line([(388, 214), (388, 352)], 14, SUPPORT),
            line([(shoulder[0] - 60, under), (hip[0] + 8, under)], 20, WEIGHT),
            line([(shoulder[0] - 14, under), (shoulder[0] - 14, under + 18)], 10, WEIGHT),
            line([(hip[0] - 10, under), (hip[0] - 10, under + 18)], 10, WEIGHT),
        ],
        front=[
            line([(shoulder[0] - 22, 254), (shoulder[0] - 22, 280)], 22, CARD),
            line([(shoulder[0] - 22, 254), (shoulder[0] - 22, 280)], 13, WEIGHT),
        ],
    ) + moving([(240, 180), (306, 180)], lowered)


# Calves


def barbell_seated_calf_raise(lowered, load=lambda at: barbell(at, 40)):
    """Sitting, the bar on the thighs just above the knees."""
    ball, foot = (262, 366), 20 if lowered else -42
    ankle = at(ball, foot + 180, FOOT)
    hip = (150, 292)
    knee = joint(hip, ankle, THIGH, SHIN, 1)
    hand = (knee[0] - 22, knee[1] - 24)
    held = load(hand)
    return draw(
        pose(hip, 80, hand, Leg(knee, ankle, ball), elbow=-1),
        [
            *bench((112, 323), (186, 323), 124, 174),
            bar(248, 379, 66, 25, 4, SUPPORT),
            line([ball, (280, 366)], 22, FIGURE),
            *held.behind,
        ],
        held.near,
        held.front,
    ) + moving([(200, 392), (200, 352)], not lowered)


def dumbbell_seated_one_leg_calf_raise(lowered):
    return barbell_seated_calf_raise(lowered, lambda at: disc(at, 22))


def rocking_standing_calf_raise(lowered):
    """On the flat floor: back on the heels with the toes up, then onto the toes."""
    toes = at((200, 388), 32, FOOT) if lowered else (229, 391)
    ankle = (200, 388) if lowered else at(toes, 136, FOOT)
    hip = (ankle[0] - 2, ankle[1] - 182.9)
    hand = on_back(hip, 88)
    body = pose(hip, 88, hand, leg(hip, ankle)._replace(toes=toes))
    way = swing((200, 391), 74, -2, 38) if lowered else [(130, 392), (130, 342)]
    return draw(body, *barbell(hand)) + moving(way, True)


def smith_machine_reverse_calf_raises(lowered):
    """The heels on a block: only the front of the feet goes up."""
    ankle = (196, 350)
    hip = (194, 350 - 182.9)
    hand = on_back(hip, 88)
    toes = at(ankle, -38 if lowered else 24, FOOT)
    held = smith(hand, top=-40)
    shapes = draw(
        pose(hip, 88, hand, leg(hip, ankle)._replace(toes=toes)),
        [*held.behind, bar(150, 366, 58, 38, 4, SUPPORT)],
        front=held.front,
    )
    return smaller(shapes, 0.88) + moving(swing((200, 344), 78, -30, 26), not lowered)


def calf_press(lowered):
    """Sitting with almost straight legs: only the balls of the feet push the
    plate."""
    hip, lean = (138, 296), 108
    ankle = at(hip, -7, 181)
    ball = at(ankle, 104 if lowered else 52, FOOT)
    plate = ball[0] + 15
    lifted = 0 if lowered else 36
    low = at(hip, lean + 90, 33)
    return draw(
        pose(hip, lean, (140, 308), leg(hip, ankle)._replace(toes=ball), elbow=-1, neck=98),
        [
            *bench((104, 330), (206, 330), 126, 190),
            line([at(low, lean, -8), at(low, lean, 108)], 20, SUPPORT),
            line([(80, 399), (430, 399)], 10, SUPPORT),
            line([(408, 160), (408, 398)], 10, SUPPORT),
            *(bar(382, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
            line([(plate, 250), (plate, 334)], 12, WEIGHT),
            line([(plate, 292), (408, 292)], 8, WEIGHT),
        ],
    ) + moving([(300, 210), (356, 210)], not lowered)


# Lifts from the floor to the shoulders or over the head


def from_floor(hip=(139, 299), lean=42, turn=-91):
    lowered = True
    hand = hang(hip, lean, turn)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    return draw(body, *barbell(hand)) + up_down(360, lowered, 230)


def caught(hip, lean):
    """The bar lies on the front of the shoulders, the elbows point forward."""
    lowered = False
    hand, elbow = on_chest(hip, lean)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), hollow=True)._replace(elbow=elbow)
    return draw(body, *barbell(hand)) + up_down(360, lowered, 230)


def clean(lowered):
    """From the floor in one pull; at the end one stands upright
    with the bar on the front of the shoulders."""
    return from_floor() if lowered else caught(STANDING, 88)


def power_clean(lowered):
    """The same pull, caught with the knees less bent; one ends upright as well."""
    return from_floor() if lowered else caught(STANDING, 88)


def hang_clean(lowered):
    """The bar starts at the thighs instead of on the floor and ends as in the clean."""
    return from_floor((160, 219), 48, -94) if lowered else caught(STANDING, 88)


def snatch(lowered):
    """From the floor in one pull over the head; at the end one stands upright."""
    if lowered:
        return smaller(from_floor()[:-2], 0.8) + up_down(360, lowered, 230)
    return overhead_squat(False)[:-2] + up_down(360, lowered, 230)


def kettlebell_dead_clean(lowered):
    """From between the feet to the shoulder; the elbow stays close."""
    hip, lean = ((139, 299), 42) if lowered else (STANDING, 88)
    hand, elbow = (hang(hip, lean, -100), -1) if lowered else racked(hip, lean)
    held = kettlebell((hand[0] - 8, hand[1] - 4)) if lowered else bells_at_shoulders()(hand)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=elbow, hollow=True)
    return draw(body, *held) + up_down(360, lowered, 230)


def kettlebell_thruster(lowered):
    """A front squat that ends with both kettlebells over the head."""
    if lowered:
        shapes = front_squats_with_two_kettlebells(True)[:-2]
    else:
        hand = overhead(at(STANDING, 88, TORSO), 212)
        body = pose(STANDING, 88, hand, leg(STANDING, (200, 386)), elbow=-1, hollow=True)
        # The ball rests on the back of the forearm.
        far = bell((hand[0] - 24, hand[1] - 16), hand[0])
        shapes = draw(body, far, front=bell(hand, hand[0] + 1))
    return smaller(shapes, 0.8) + up_down(360, lowered, 220)


MOVEMENTS = drawn(
    dumbbell_squat_to_a_bench,
    front_barbell_squat_to_a_bench,
    zercher_squats,
    overhead_squat,
    chair_squat,
    barbell_hack_squat,
    kneeling_squat,
    freehand_jump_squat,
    kettlebell_pistol_squat,
    front_squats_with_two_kettlebells,
    smith_single_leg_split_squat,
    elevated_back_lunge,
    step_up_with_knee_raise,
    barbell_side_split_squat,
    deficit_deadlift,
    romanian_deadlift_from_deficit,
    rack_pulls,
    clean_deadlift,
    smith_machine_stiff_legged_deadlift,
    stiff_leg_barbell_good_morning,
    seated_good_mornings,
    kettlebell_one_legged_deadlift,
    farmers_walk,
    physioball_hip_bridge,
    ball_leg_curl,
    glute_ham_raise,
    floor_glute_ham_raise,
    cable_hip_adduction,
    smith_machine_leg_press,
    lying_machine_squat,
    barbell_seated_calf_raise,
    dumbbell_seated_one_leg_calf_raise,
    rocking_standing_calf_raise,
    smith_machine_reverse_calf_raises,
    calf_press,
    clean,
    power_clean,
    hang_clean,
    snatch,
    kettlebell_dead_clean,
    kettlebell_thruster,
)
