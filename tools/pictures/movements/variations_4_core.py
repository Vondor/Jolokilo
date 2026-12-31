# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fourth round for the belly: bending and turning, half from the front or from the
front, and more ways to roll up."""

import math

from ..extras import (
    ARM,
    View,
    bare_bar_along,
    bending,
    cord,
    limb,
    reaching,
    space_joint,
    standing_in_space,
    tower_beside,
)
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
    barbell,
    bench,
    between,
    curve,
    dot,
    draw,
    drawn,
    dumbbell,
    fold,
    front,
    front_limbs,
    joint,
    leg,
    line,
    low_tower,
    moving,
    pose,
    smaller,
    smith,
    swing,
    up_down,
)
from ..space import on_floor
from .batch_3 import plank
from .variations_2_core import LYING, behind_head
from .variations_3_push import bell

# Lying on the back


def janda_sit_up(lowered):
    """The whole back comes up, the arms are crossed on the chest."""
    lean = 180 if lowered else 118
    shoulder = at(LYING, lean, TORSO)
    hand = at(shoulder, lean - 128, 60 if lowered else 46)
    return draw(pose(LYING, lean, hand, leg(LYING, (344, 386)), elbow=-1, neck=lean - 4)) + moving(
        swing(LYING, 186, 160, 130), not lowered
    )


def otis_up(lowered):
    """A sit-up with a plate at the chest that is pressed over the head on the way."""
    lean = 180 if lowered else 104
    shoulder = at(LYING, lean, TORSO)
    hand = at(shoulder, 62, 50) if lowered else at(shoulder, 88, ARM)
    plate = [at((hand[0], hand[1] - 10), side, 32) for side in (0, 180)]
    return draw(
        pose(LYING, lean, hand, leg(LYING, (344, 386)), elbow=-1, neck=lean - 4),
        near=[line(plate, 25, CARD), line(plate, 15, WEIGHT)],
    ) + moving(swing(LYING, 226, 158, 130), not lowered)


def raised_hand(hip, lean=146):
    """The hand behind the head when the shoulders are off the floor."""
    waist = at(hip, 180, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    return behind_head(shoulder, lean - 8)


def air_bike(lowered):
    """With raised shoulders: one knee comes to the chest while the other leg
    stretches out, in turn."""
    hand = raised_hand(LYING)
    legs = (
        (limb(LYING, 62, -16), limb(LYING, 62, -16))
        if lowered
        else (limb(LYING, 112, -6), limb(LYING, 14, 10))
    )
    return draw(pose(LYING, 146, hand, *legs, elbow=-1, neck=138, low=180)) + moving(
        [(300, 200), (232, 200)], not lowered
    )


def cross_body_crunch(lowered):
    """Shoulders and one knee come up at the same time, the elbow goes to the knee of
    the other side."""
    lean, neck = (180, 176) if lowered else (138, 128)
    waist = at(LYING, 180, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    stays = leg(LYING, (344, 386))
    legs = [stays, stays] if lowered else [limb(LYING, 106, -10), stays]
    hand = behind_head(shoulder, neck)
    ways = moving(swing(waist, 160, 164, 138), not lowered) + moving(
        [(330, 230), (280, 216)], not lowered
    )
    return draw(pose(LYING, lean, hand, *legs, elbow=-1, neck=neck, low=180)) + ways


def cocoons(lowered):
    """From lying stretched out into a ball: knees and arms come together."""
    hip = (250, 379)
    if lowered:
        return (
            draw(
                pose(
                    hip,
                    180,
                    at(at(hip, 180, TORSO), 178, ARM - 0.2),
                    limb(hip, 0, 0),
                    elbow=-1,
                    neck=176,
                    low=180,
                )
            )
            + moving([(120, 300), (176, 270)], False)
            + moving([(350, 300), (294, 270)], False)
        )
    lean, low = 132, 164
    waist = at(hip, low, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    return (
        draw(
            pose(hip, lean, at(shoulder, 14, 116), limb(hip, 104, -14), elbow=-1, neck=122, low=low)
        )
        + moving([(96, 236), (152, 206)], True)
        + moving([(380, 280), (324, 250)], True)
    )


def bottoms_up(lowered):
    """From stretched legs over bent knees until legs and hips point straight up."""
    shoulder = (132, 379)
    lean = 180 if lowered else 214
    hip = at(shoulder, lean - 180, TORSO)
    legs = limb(hip, 0, 0) if lowered else limb(hip, 88, 90, 30)
    shapes = draw(pose(hip, lean, at(shoulder, -4, ARM), legs, elbow=-1, neck=176))
    return shapes + moving(swing((234, 379), 168, 20, 58), not lowered)


def cable_reverse_crunch(lowered):
    """The cable is at the ankles: the knees come to the chest and the hips up."""
    shoulder = (122, 379)
    lean = 180 if lowered else 198
    hip = at(shoulder, lean - 180, TORSO)
    legs = limb(hip, 84, -8) if lowered else limb(hip, 124, 14)
    held = low_tower(legs.ankle, 0 if lowered else 40, (374, 352), 412)
    return draw(
        pose(hip, lean, behind_head(shoulder, 176), legs, elbow=-1, neck=176),
        held.behind,
        front=held.front,
    ) + moving(swing((224, 379), 176, 34, 62), not lowered)


def decline_reverse_crunch(lowered):
    """On a sloping bench the hands hold on above the head; the knees come to the
    chest until the hips leave the bench."""
    slope, hip = -20, (238, 306)
    shoulder = at(hip, 180 + slope, TORSO)
    grip = at(shoulder, 180 + slope + 8, 98)
    lift = 0 if lowered else 18
    top = at(shoulder, slope + lift, TORSO)
    legs = limb(top, 74, -22) if lowered else limb(top, 128, 24)
    low = [at(at(hip, slope - 90, 33), slope + 180, along) for along in (194, -40)]
    return draw(
        pose(top, 180 + slope + lift, grip, legs, elbow=1, neck=180 + slope),
        [
            *bench(*low, 92, 250),
            line([grip, at(grip, slope - 90, 36)], 9, SUPPORT),
        ],
        front=[dot(grip, 13, CARD), dot(grip, 9, SUPPORT)],
    ) + moving(swing(top, 176, 20, 52), not lowered)


def on_decline(hip, slope=17):
    """A bench whose lower end is at the head; pads hold the legs."""
    legs = limb(hip, slope, -78, 74)
    under = [at(at(hip, slope - 90, 33), slope, along) for along in (-172, 80)]
    pads = [at(at(legs.knee, -78, along), side, 25) for along, side in ((62, 12), (14, 192))]
    held = [
        *bench(*under, under[0][0] + 38, under[1][0] - 20),
        line([(pads[0][0] - 44, 398), (pads[0][0] + 24, 398)], 10, SUPPORT),
        line([(pads[0][0] + 14, 398), pads[0]], 10, SUPPORT),
    ]
    return legs, held, dot(pads[0], 13, SUPPORT)


def press_sit_up(lowered):
    """A sit-up with the bar at the chest; at the top it is pressed over the head."""
    hip, slope = (262, 290), 17
    legs, under, pad = on_decline(hip, slope)
    lean = 180 + slope if lowered else 104
    shoulder = at(hip, lean, TORSO)
    hand = (shoulder[0] + 40, shoulder[1] - 34) if lowered else at(shoulder, 88, ARM)
    held = barbell(hand, 36)
    shapes = draw(
        pose(hip, lean, hand, legs, elbow=-1, neck=lean - 4),
        [*under, *held.behind],
        front=[*held.front, pad],
    )
    return smaller(shapes, 0.84) + moving(swing((256, 300), 150, 164, 128), not lowered)


# With a cable


def cable_seated_crunch(lowered):
    """Sitting with the back to a high pulley, the rope over the shoulders: the back
    rounds and the elbows go down."""
    hip = (196, 292)
    low, lean = (96, 98) if lowered else (72, 22)
    waist = at(hip, low, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    neck = 92 if lowered else 0
    hand = at(at(shoulder, neck, 30), neck - 92, 24)
    return rope_behind(
        lowered,
        hand,
        pose(hip, lean, hand, leg(hip, (286, 386)), elbow=-1, neck=neck, low=low),
        bench((156, 323), (246, 323), 172, 230),
    )


def rope_behind(lowered, hand, body, under=()):
    post, pulley, lifted = 74, (112, 48), 0 if lowered else 60
    tower = [
        line([(post, 72), (post, 400)], 10, SUPPORT),
        line([(post, 72), (pulley[0], 72)], 10, SUPPORT),
        *(bar(post - 26, 380 - 17 * i - lifted, 52, 14, 3, WEIGHT) for i in range(4)),
        line([hand, (pulley[0], 72)], 5, WEIGHT),
        dot((pulley[0], 72), 12, SUPPORT),
        dot((pulley[0], 72), 5, CARD),
    ]
    return draw(
        body, [*tower, *under], front=[dot(hand, 14, CARD), dot(hand, 10, WEIGHT)]
    ) + up_down(400, not lowered, 190)


def standing_rope_crunch(lowered):
    """Standing with the back to the tower: only the back rounds."""
    hip = (206, 206)
    low, lean = (88, 90) if lowered else (64, 18)
    waist = at(hip, low, TORSO / 2)
    shoulder = at(waist, lean, TORSO / 2)
    neck = 86 if lowered else -6
    hand = at(at(shoulder, neck, 30), neck - 92, 24)
    return rope_behind(
        lowered,
        hand,
        pose(hip, lean, hand, leg(hip, (212, 386)), elbow=-1, neck=neck, low=low),
    )


# Hanging, on the hands, on the knees


def gorilla_chin_crunch(lowered):
    """A chin-up in which the knees come up to the chest."""
    grip = (232, 6)
    shoulder = (218, 127) if lowered else (204, 28)
    hip = at(shoulder, 266, TORSO)
    legs = limb(hip, 272, 188, 40) if lowered else limb(hip, 24, -88, 60)
    post = 330
    return smaller(
        draw(
            pose(hip, 86, grip, legs, elbow=-1, neck=80),
            [line([(post, 6), (post, 398)], 10, SUPPORT), line([grip, (post, 6)], 10, SUPPORT)],
            front=[dot(grip, 14, CARD), dot(grip, 10, SUPPORT)],
        ),
        0.88,
    ) + up_down(400, lowered, 200)


def wind_sprints(lowered):
    """Hanging: one knee comes up while the other leg stays down, in turn."""
    grip = (170, -36)
    shoulder = at(grip, -90, ARM)
    hip = at(shoulder, 272, TORSO)
    stays = limb(hip, -88, -92, 60)
    legs = [stays, stays] if lowered else [stays, limb(hip, 34, -84, 70)]
    post = 84
    return smaller(
        draw(
            pose(hip, 92, grip, *legs, elbow=-1, neck=80),
            [line([(post, -36), (post, 398)], 10, SUPPORT), line([grip, (post, -36)], 10, SUPPORT)],
            front=[dot(grip, 14, CARD), dot(grip, 10, SUPPORT)],
        ),
        0.76,
    ) + moving(swing((190, 246), 150, -44, 0), not lowered)


def butt_ups(lowered):
    """On the forearms: from a straight body the hips go up high, the legs stay
    straight."""
    if lowered:
        return plank(True)[:-4] + up_down(410, lowered, 200)
    shoulder = (322, 328)
    hand = (shoulder[0] + FOREARM, shoulder[1] + UPPER_ARM)
    lean = -44
    hip = at(shoulder, 180 + lean, TORSO)
    ankle = (hip[0] - math.sqrt(182.9**2 - (362 - hip[1]) ** 2), 362)
    return draw(pose(hip, lean, hand, leg(hip, ankle, -70), elbow=-1, neck=-28)) + up_down(
        410, lowered, 200
    )


def barbell_ab_rollout(lowered):
    """From the push-up position on the bar: the hips go up and the bar rolls towards
    the feet, the arms stay straight."""
    high = 354
    if lowered:
        ankle, slope = (44, 361), 16
        knee = at(ankle, slope, SHIN)
        hip = at(knee, slope, THIGH)
        lean, legs = slope, Leg(knee, ankle, at(ankle, -82, FOOT))
        shoulder = at(hip, slope, TORSO)
        hand = (shoulder[0] + math.sqrt(ARM**2 - (high - shoulder[1]) ** 2), high)
    else:
        ankle, lean = (62, 361), -30
        hip = (146, 200)
        shoulder = at(hip, lean, TORSO)
        hand = (shoulder[0] + math.sqrt(ARM**2 - (high - shoulder[1]) ** 2), high)
        legs = leg(hip, ankle, -70)
    held = barbell(hand, 46)
    shapes = draw(
        pose(hip, lean, hand, legs, elbow=-1, neck=lean + 6), held.behind, front=held.front
    )
    return smaller(shapes, 0.86) + moving([(330, 150), (264, 150)], not lowered)


def barbell_rollout_from_bench(lowered):
    """Kneeling on a bench, the bar on the floor in front of it rolls far out and
    back."""
    knee, high = (150, 320), 358
    hip = at(knee, 48 if lowered else 84, THIGH)
    lean = -8 if lowered else -34
    shoulder = at(hip, lean, TORSO)
    hand = (shoulder[0] + math.sqrt(max(0, ARM**2 - (high - shoulder[1]) ** 2)), high)
    ankle = at(knee, 180, SHIN)
    held = barbell(hand, 42)
    shapes = draw(
        pose(hip, lean, hand, Leg(knee, ankle, at(ankle, 190, 28)), elbow=-1, neck=lean + 8),
        [*bench((36, 342), (172, 342), 56, 150), *held.behind],
        front=held.front,
    )
    return shapes + moving([(330, 160), (396, 160)], lowered)


def strap(hand, hook):
    x, y = hand
    return [line([hook, (x - 13, y)], 5, SUPPORT), line([hook, (x + 13, y)], 5, SUPPORT)]


def suspended_fallout(lowered):
    """Leaning into two straps with straight arms: the body falls forward in one
    line until the arms are over the head, and comes back."""
    ankle = (92, 372)
    slope = 26 if lowered else 46
    knee = at(ankle, slope, SHIN)
    hip = at(knee, slope, THIGH)
    shoulder = at(hip, slope, TORSO)
    hand = at(shoulder, 4 if lowered else -52, ARM - 0.2)
    hook = (330, 16)
    shapes = draw(
        pose(hip, slope, hand, Leg(knee, ankle, at(ankle, -36, FOOT)), elbow=-1, neck=slope + 8),
        [line([(300, 16), (356, 16)], 10, SUPPORT), *strap(hand, hook)],
        front=[
            line([(hand[0] - 14, hand[1]), (hand[0] + 14, hand[1])], w, ink)
            for w, ink in ((18, CARD), (9, SUPPORT))
        ],
    )
    return smaller(shapes, 0.84) + moving(swing((116, 384), 250, 58, 78), not lowered)


def suspended_reverse_crunch(lowered):
    """Hands on the floor, the feet in straps: the knees come to the chest."""
    shoulder, hand = (344, 268), (350, 388)
    if lowered:
        hip = at(shoulder, 184, TORSO)
        legs = Leg(at(hip, 184, THIGH), at(at(hip, 184, THIGH), 184, SHIN), (0, 0))
        lean = 4
    else:
        hip = at(shoulder, 158, TORSO)
        knee = at(hip, -52, THIGH)
        legs = Leg(knee, at(knee, 172, SHIN), (0, 0))
        lean = -22
    ankle = legs.ankle
    legs = legs._replace(toes=at(ankle, 264, 28))
    hook = (118, 74)
    return draw(
        pose(hip, lean, hand, legs, elbow=-1, neck=6),
        [
            line([(86, 74), (150, 74)], 10, SUPPORT),
            line([hook, (ankle[0] - 8, ankle[1] + 16)], 5, SUPPORT),
            line([hook, (ankle[0] + 10, ankle[1] + 14)], 5, SUPPORT),
        ],
        front=[line([(ankle[0] - 10, ankle[1] + 15), (ankle[0] + 12, ankle[1] + 14)], 8, SUPPORT)],
    ) + moving([(210, 190), (276, 190)], not lowered)


def smith_machine_hip_raise(lowered):
    """On the back on a bench, the hands at its end behind the head, the soles below
    the bar: the hips push it straight up."""
    shoulder = (112, 288)
    lean = 180 if lowered else 206
    hip = at(shoulder, lean - 180, TORSO)
    rail = 222
    ankle = (rail + 12, hip[1] - 180)
    hand = (32, 316)
    held = smith((rail, ankle[1] - 21), 40, top=-70, post=60)
    body = pose(hip, lean, hand, leg(hip, ankle, 180), elbow=-1, neck=180, hollow=True)
    shapes = draw(
        body,
        [*held.behind, *bench((40, 322), (236, 322), 76, 206)],
        # The arm goes past the head on the far side.
        front=[*held.front, dot(body.head, 29, CARD), dot(body.head, 24, FIGURE)],
    )
    return smaller(shapes, 0.8) + up_down(380, lowered, 200)


# To the side, from the front


def barbell_side_bend(lowered):
    """The bare bar lies on the shoulders and tilts with the trunk."""
    x, low, tilt = 236, 200, 48 if lowered else 0
    middle = at((x, low - 18), 90 + tilt, TORSO - 14)
    held = bare_bar_along(middle, tilt)
    hands = [at(middle, tilt + turn, 84) for turn in (180, 0)]
    arms = [reaching(hands[0], 1), reaching(hands[1], -1)]
    shapes = bending(x, low, tilt, arms, behind=held)
    way = [(2 * x - px, py) for px, py in swing((x, low), 206, 34, 56)]
    return smaller([*shapes, *moving(way, not lowered)], 0.94)


def one_arm_high_pulley_cable_side_bends(lowered):
    """Beside a high pulley, the handle stays at the shoulder: the trunk bends to
    the side of the cable, the other hand is on the hip."""
    x, low = 190, 200
    tilt = 0 if lowered else -24
    held = []

    def hold(shoulder):
        hand = at(shoulder, 84 + tilt, 40)
        elbow = fold(shoulder, hand, 1)
        held.append(hand)
        return elbow, hand

    rest = (x - 32, low - 4)
    tower, pulley = tower_beside(394, 46, 0 if lowered else 50, 1, 46)
    shapes = bending(
        x,
        low,
        tilt,
        [reaching(rest, -1), hold],
        over=lambda _, hand: [dot(hand, 14, CARD), dot(hand, 10, WEIGHT)],
    )
    cable = line([held[0], pulley], 5, WEIGHT)
    return [shapes[0], *tower[:2], *tower[4:], cable, *tower[2:4], *shapes[1:]] + moving(
        swing((x, low), 160, 34, 8), not lowered
    )


def kettlebell_windmill(lowered):
    """Feet apart, one weight stays straight above the shoulder: the trunk bends to
    the side until the lower hand is at the foot."""
    x, low = 224, 207
    feet = []
    for side, ankle in ((-1, (150, 380)), (1, (290, 380))):
        hip = (x + side * 16, low)
        knee = at(hip, -math.degrees(math.atan2(ankle[1] - low, ankle[0] - hip[0])), THIGH)
        far = at(hip, -math.degrees(math.atan2(ankle[1] - low, ankle[0] - hip[0])), THIGH + SHIN)
        feet.append([hip, knee, far, (far[0] + side * 12, far[1] + 5)])
    tilt = 72 if lowered else 0
    ends = {}

    def up(shoulder):
        ends["up"] = at(shoulder, 90, ARM)
        return at(shoulder, 90, UPPER_ARM), ends["up"]

    def down(shoulder):
        turn = -112 if lowered else -96
        ends["down"] = at(shoulder, turn, ARM)
        return at(shoulder, turn, UPPER_ARM), ends["down"]

    def held(low_hand, high_hand):
        return bell(high_hand, x)

    shapes = bending(x, low, tilt, [down, up], legs=feet, over=held)
    return smaller(shapes, 0.78) + moving(
        [(2 * x - px, py) for px, py in swing((x, 262), 180, 14, 46)], not lowered
    )


def on_the_side(trunk, legs_up, arms, hip=(226, 359)):
    """Lying on the side, seen from the front: `trunk` is how far the upper body is
    raised, `legs_up` the angle of the upper leg."""

    def lying(along, up):
        return at(at(hip, trunk, along), trunk + 90, up)

    top = TORSO
    half = [(top + 19, 13), (top + 10, 36), (top - 8, 45), (40, 31)]
    low = [(hip[0] - 8, hip[1] - 31), (hip[0] - 20, hip[1] - 16)]
    under = [(hip[0] - 20, hip[1] + 16), (hip[0] - 8, hip[1] + 28)]
    body = [lying(a, u) for a, u in half] + low + under + [lying(a, -u) for a, u in half[::-1]]
    legs = []
    for side, turn in ((1, 180), (-1, 180 - legs_up)):
        start = (hip[0], hip[1] + side * 14)
        knee, ankle = at(start, turn, THIGH), at(start, turn, THIGH + SHIN)
        legs.append([start, knee, ankle, at(ankle, turn - 40, 14)])
    low_shoulder, high_shoulder = lying(top, -SHOULDERS), lying(top, SHOULDERS)
    head = lying(top + NECK, 0)
    near, far = arms(low_shoulder, high_shoulder, head)
    return [
        FLOOR,
        *front_limbs(legs, 24),
        line([*body, body[0]], 10, CARD),
        curve(body, FIGURE),
        line([low_shoulder, high_shoulder], 22, FIGURE),
        dot(head, 29, CARD),
        *front_limbs([far, near], 20),
        dot(head, 24, FIGURE),
    ]


def side_jackknife(lowered):
    """On the side: the elbow and the straight upper leg come towards each other."""
    trunk, up = (4, 4) if lowered else (24, 38)

    def arms(low, high, head):
        hand = (head[0] - 4, head[1] - 22)
        at(low, 180 if lowered else 214, 14)
        elbow = (low[0] - 4, min(low[1] + 40, 380))
        return [high, fold(high, hand, -1), hand], [low, elbow, (elbow[0] + 52, elbow[1] - 2)]

    ways = moving([(310, 200), (262, 178)], not lowered) + moving(
        [(128, 200), (172, 170)], not lowered
    )
    return on_the_side(trunk, up, arms) + ways


# Turning the trunk


def tower_lines(view, tower, pulley, hand):
    return [*tower, line([pulley, view(hand)], 5, WEIGHT)]


def pallof_press(lowered):
    """Beside the tower, half from the front: the hands go from the chest straight
    forward, to the viewer, and nothing else moves. The cable pulls to the side."""
    return beside_tower(lowered, 24 if lowered else 112) + moving(
        [(222, 196), (262, 229)], not lowered
    )


def beside_tower(lowered, ahead):
    """Half from the front beside a tower: both hands hold one handle in front of the
    chest. The tower is at the side of the left hand, so the cable stays clear of the
    body."""
    view = View(150, 374, 62, 26)
    height = 18 + SHIN + THIGH + TORSO - 26
    hand = (ahead, 0, height)
    post_x, foot = view((0, 270, 0))
    tower, pulley = tower_beside(post_x, foot - 210, 0 if lowered else 44, 1, foot - 290, foot)
    middle = view(hand)
    shapes = standing_in_space(
        view,
        [hand, hand],
        stance=30,
        behind=tower,
        elbows=((0, -1, -0.8), (0, 1, -0.8)),
        over=[*cord([pulley, middle]), dot(middle, 14, CARD), dot(middle, 10, WEIGHT)],
    )
    return on_floor(shapes, view, (-70, 90), (-70, 296))


def pallof_press_with_rotation(lowered):
    """Almost from the side: the cable comes from the front, the hands go from the
    chest straight forward."""
    view = View(150, 386, 24, 12)
    height = 18 + SHIN + THIGH + TORSO - 26
    hand = (36 if lowered else 108, 0, height)
    middle = view(hand)
    tower, pulley = tower_beside(406, middle[1], 44 if lowered else 20, 1, 84)
    shapes = standing_in_space(
        view,
        [hand, hand],
        stance=30,
        behind=tower,
        elbows=((-0.6, -0.4, -1), (0, 1, -0.8)),
        over=[*cord([pulley, middle]), dot(middle, 14, CARD), dot(middle, 10, WEIGHT)],
    )
    return on_floor(shapes, view, (-70, 296), (-70, 70)) + moving(
        [(250, 200), (312, 206)], not lowered
    )


def diagonal(lowered, low_start):
    """Beside a tower, from the front: straight arms go diagonally across the
    body, the trunk turns with them."""
    x, low = 184, 202
    tower, pulley = tower_beside(404, 380 if low_start else 52, 0 if lowered else 60, 1, 52)
    down = lowered == low_start
    side = 1 if lowered else -1
    centre = low - TORSO
    if down:
        return low_end(x, side, [*tower, line([pulley, (0, 0)], 5, WEIGHT)], lowered)
    hand = (x + side * 72, centre - 78)
    arms = []
    for end in (-1, 1):
        start = (x + end * 30 + side * 6, centre)
        # Straight; the arm that is seen shorter also points at the viewer.
        arms.append([start, between(start, hand, 0.51), hand])
    held = [dot(hand, 14, CARD), dot(hand, 10, WEIGHT)]
    cable = [line([pulley, hand], 5, WEIGHT)]
    shapes = front(
        (x, low),
        arms,
        feet=44,
        behind=[*tower, *(cable if lowered else [])],
        near=[] if lowered else cord([pulley, hand]),
        over=held,
    )
    return shapes


def low_end(x, side, tower, waiting):
    """In a small squat, bent and turned to one side: both hands are at that knee."""
    low = 252 if waiting else 230
    hand = x + side * 60, low - 6
    *posts, (kind, ink, (pulley, _), width) = tower
    cable = (kind, ink, (pulley, hand), width)

    def straight_to(shoulder):
        return between(shoulder, hand, 0.51), hand

    return bending(
        x,
        low,
        -side * 20,
        [straight_to, straight_to],
        legs=front_squat_legs(x, low, 56),
        behind=posts,
        over=[
            *([cable] if waiting else cord([pulley, hand])),
            dot(hand, 14, CARD),
            dot(hand, 10, WEIGHT),
        ],
    )


def front_squat_legs(x, low, feet):
    legs = []
    for side in (-1, 1):
        start, ankle = (x + side * 16, low), (x + side * feet, 383)
        legs.append(
            [start, joint(start, ankle, THIGH, SHIN, side), ankle, (ankle[0] + side * 7, 388)]
        )
    return legs


def standing_cable_wood_chop(lowered):
    """From the high pulley diagonally down to the other side."""
    return diagonal(lowered, False) + moving([(330, 178), (284, 238)], not lowered)


def standing_cable_lift(lowered):
    """From the low pulley diagonally up to the other side."""
    return diagonal(lowered, True) + moving([(338, 226), (288, 154)], not lowered)


def russian_twist(lowered):
    """Sitting on the floor, half from the front: the trunk leans back by 45 degrees,
    the knees are bent and the clasped hands go from side to side."""
    view = View(190, 370, 48, 14)
    side = 1 if lowered else -1
    slope, twist = math.radians(45), math.radians(16 if lowered else 38)
    seat = 24

    def lying(along, aside, out=0, share=1.0):
        """A point of the trunk; `out` is the way to the chest."""
        turn = side * share * twist
        aside, out = (
            aside * math.cos(turn) + out * math.sin(turn),
            out * math.cos(turn) - aside * math.sin(turn),
        )
        return (
            out * math.sin(slope) - along * math.cos(slope),
            aside,
            seat + along * math.sin(slope) + out * math.cos(slope),
        )

    half = [(119, 13, 1), (112, 36, 1), (94, 45, 1), (40, 31, 0.5), (-6, 31, 0), (-16, 16, 0)]
    body = [view(lying(along, aside, 0, share)) for along, aside, share in half]
    body += [view(lying(along, -aside, 0, share)) for along, aside, share in half[::-1]]
    legs = []
    for end in (1, -1):
        hip = (0, end * 16, seat)
        ankle = (124, end * 22, 16)
        knee = space_joint(hip, ankle, THIGH, SHIN, (0, end * 0.5, 1))
        legs.append([hip, knee, ankle, (ankle[0] + 24, ankle[1] + end * 3, ankle[2] - 2)])
    hand = (-2, 56, 84) if lowered else (-6, -50, 54)
    shoulders = [lying(TORSO, end * SHOULDERS) for end in (1, -1)]
    arms = [
        [shoulder, space_joint(shoulder, hand, UPPER_ARM, FOREARM, (-0.2, end, 0.2)), hand]
        for end, shoulder in zip((1, -1), shoulders)
    ]
    head = view(lying(TORSO + NECK, 0, 6))
    reach = [*view.limb(arms[0], 20), *view.limb(arms[1], 20), dot(view(hand), 13, FIGURE)]
    trunk = [line([*body, body[0]], 10, CARD), curve(body, FIGURE)]
    thighs = [*view.limb(legs[0], 24), *view.limb(legs[1], 24)]
    top = [
        line([view(shoulder) for shoulder in shoulders], 22, FIGURE),
        dot(head, 29, CARD),
        dot(head, 24, FIGURE),
    ]
    # On the far side the hands are behind the legs, on the near side in front of them.
    front = [*top, *reach, *thighs] if lowered else [*thighs, *top, *reach]
    way = [(300, 178), (268, 160), (228, 160), (196, 178)]
    shapes = on_floor([FLOOR, *trunk, *front], view, (-120, 180), (-75, 75))
    return shapes + moving(way, not lowered)


def spell_caster(lowered):
    """From the front: straight arms swing two dumbbells from one hip to the other
    one."""
    x, low = 220, 203
    side = 1 if lowered else -1
    y = low - TORSO
    arms = []
    for end in (-1, 1):
        start = (x + end * 32 + side * 6, y)
        hand = (x + side * 66 + end * 16, y + 98 + end * side * -10)
        if math.dist(start, hand) > ARM:
            turn = -math.degrees(math.atan2(hand[1] - start[1], hand[0] - start[0]))
            hand = at(start, turn, ARM)
        arms.append([start, fold(start, hand, side), hand])
    over = [s for arm in arms for s in dumbbell(arm[-1], 0, 0.9).near]
    return front((x, low), arms, feet=54, over=over) + moving(
        swing((x, 200), 170, 58, 122), lowered is False
    )


def landmine_180s(lowered):
    """The bar turns around a point on the floor in front: straight arms swing its
    end from one hip over the head height to the other hip; trunk and hips turn."""
    x, low = 224, 216
    side = 1 if lowered else -1
    hand = (x + side * 55, low - 9)

    def straight_to(shoulder):
        return between(shoulder, hand, 0.51), hand

    foot = (x, 398)
    end = at(hand, -math.degrees(math.atan2(hand[1] - foot[1], hand[0] - foot[0])), 34)
    turn = -math.degrees(math.atan2(hand[1] - foot[1], hand[0] - foot[0]))
    pole = [
        line([foot, end], 15, CARD),
        line([foot, end], 8, WEIGHT),
        line([at(end, turn + 90, 34), at(end, turn - 90, 34)], 25, CARD),
        line([at(end, turn + 90, 34), at(end, turn - 90, 34)], 15, WEIGHT),
        dot((foot[0], 392), 11, SUPPORT),
    ]
    shapes = bending(
        x,
        low,
        -side * 16,
        [straight_to, straight_to],
        legs=front_squat_legs(x, low, 74),
        over=[*pole, dot(hand, 11, FIGURE)],
    )
    return shapes + moving(swing((x, 196), 174, 32, 148), lowered is False)


MOVEMENTS = drawn(
    janda_sit_up,
    otis_up,
    press_sit_up,
    air_bike,
    cross_body_crunch,
    cocoons,
    bottoms_up,
    cable_reverse_crunch,
    decline_reverse_crunch,
    cable_seated_crunch,
    standing_rope_crunch,
    gorilla_chin_crunch,
    wind_sprints,
    butt_ups,
    barbell_ab_rollout,
    barbell_rollout_from_bench,
    suspended_fallout,
    suspended_reverse_crunch,
    smith_machine_hip_raise,
    side_jackknife,
    barbell_side_bend,
    one_arm_high_pulley_cable_side_bends,
    kettlebell_windmill,
    pallof_press,
    pallof_press_with_rotation,
    standing_cable_wood_chop,
    standing_cable_lift,
    russian_twist,
    spell_caster,
    landmine_180s,
)
