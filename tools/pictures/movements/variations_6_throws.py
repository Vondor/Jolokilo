# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sixth round, throws with a medicine ball and other quick work of the arms: push-ups
that leave the floor, a heavy bag, a sledgehammer."""

import math

from ..extras import ARM, ball, behind_all, limb, moved
from ..parts import (
    CARD,
    FIGURE,
    SUPPORT,
    THIGH,
    TORSO,
    WEIGHT,
    at,
    dot,
    draw,
    drawn,
    fold,
    hang,
    kneeling,
    leg,
    line,
    moving,
    pose,
    smaller,
    swing,
    up_down,
)
from ..space import Trunk, add, figure, on_floor
from .variations_2_push import push_up
from .variations_5_legs import grey
from .variations_6_jumps import arm, body, mirrored
from .variations_6_sideways import cuboid, seen


def flying(middle):
    return ball(middle)


# On the back


def supine_overhead_throw(lowered, one_arm):
    """The straight arms lie behind the head; sitting up, one throws the ball far
    forward over the bent knees."""
    if lowered:
        hip, lean = (268, 379), 180
        hand = at(at(hip, lean, TORSO), 176, ARM)
        middle = (hand[0] - 12, hand[1] - 6)
        way = moving(swing((200, 380), 170, 116, 152), True)
    else:
        hip, lean = (206, 379), 104
        hand = at(at(hip, lean, TORSO), 14, ARM)
        middle = (hand[0] + 64, hand[1] - 34)
        way = moving([(210, 150), (290, 132)], True)
    legs = leg(hip, (hip[0] + 98, 386))
    shoulder = at(hip, lean, TORSO)
    free = []
    if one_arm:
        rest = at(shoulder, -4, ARM) if lowered else (shoulder[0] - 44, 386)
        free = [line([shoulder, fold(shoulder, rest, -1), rest], 20, FIGURE)]
    shapes = draw(pose(hip, lean, hand, legs, elbow=-1, neck=lean - 4), free, front=flying(middle))
    return moved(shapes, 40 if lowered else 0) + way


def supine_two_arm_overhead_throw(lowered):
    return supine_overhead_throw(lowered, False)


def supine_one_arm_overhead_throw(lowered):
    return supine_overhead_throw(lowered, True)


# From the knees and from a low start


def chest_push_single_response(lowered):
    """On the knees: the hips push forward, the ball flies from the chest, and one
    falls forward after it."""
    if lowered:
        hip, lean = (150, 296), 82
        shoulder = at(hip, lean, TORSO)
        hand = (shoulder[0] + 38, shoulder[1] + 30)
        middle = (hand[0] + 20, hand[1] - 2)
        legs = kneeling(hip)
        way = moving([(268, 190), (330, 190)], True)
    else:
        hip, lean = (188, 306), 48
        shoulder = at(hip, lean, TORSO)
        hand = at(shoulder, -2, ARM)
        middle = (hand[0] + 34, hand[1] - 6)
        legs = kneeling(hip, (188 - math.sqrt(THIGH**2 - 80**2), 386))
        way = moving([(300, 150), (380, 150)], True)
    return draw(pose(hip, lean, hand, legs, elbow=-1), front=flying(middle)) + way


def pushing(share=0.86):
    """The second step: the ball leaves the straight arms."""
    hip, lean = (168, 236), 48
    hand = at(at(hip, lean, TORSO), 0, ARM)
    legs = leg(hip, (52, 372), -46), leg(hip, (232, 386))
    shapes = draw(
        pose(hip, lean, hand, *legs, elbow=-1, hollow=True),
        front=flying((hand[0] + 40, hand[1] - 4)),
    )
    return smaller(shapes, share)


def three_point():
    """Low, one hand on the floor."""
    hip, lean = (128, 268), -2
    shoulder = at(hip, lean, TORSO)
    legs = leg(hip, (96, 372), -36), leg(hip, (184, 386))
    other = [line([shoulder, *arm(shoulder, 200, 172)], 20, FIGURE)]
    return draw(
        pose(hip, lean, (shoulder[0] + 14, 388), *legs, elbow=-1, neck=14, hollow=True), other
    )


def chest_push_from_3_point_stance(lowered):
    """From the low start with one hand on the floor: pick up the ball, and with the
    second step push it away."""
    if lowered:
        shapes = behind_all(three_point(), [])
        return smaller(shapes + flying((306, 376)), 0.86) + moving([(300, 220), (370, 220)], True)
    return pushing() + moving([(110, 130), (180, 130)], True)


def chest_push_with_run_release(lowered):
    """The ball starts low in front of the bent knees; with the second step one pushes
    it away and runs after it."""
    if lowered:
        hip, lean = (148, 254), 40
        hand = hang(hip, lean, -84)
        shapes = draw(
            pose(hip, lean, hand, leg(hip, (184, 386)), elbow=-1, hollow=True),
            front=flying((hand[0] + 12, hand[1] + 14)),
        )
        return smaller(shapes, 0.86) + moving([(300, 220), (370, 220)], True)
    return pushing() + moving([(110, 130), (180, 130)], True)


def return_push_from_stance(lowered):
    """From the low start up into the throw of a partner: catch the ball and push it
    straight back."""
    partner_hip = (150, 214)
    if lowered:
        throws = body(
            partner_hip,
            82,
            [leg(partner_hip, (112, 384)), leg(partner_hip, (184, 386))],
            (-4, 2),
            hollow=False,
        )
        me, middle = three_point(), (262, 150)
        way = moving([(214, 128), (276, 128)], False)
    else:
        throws = body(
            partner_hip,
            82,
            [leg(partner_hip, (112, 384)), leg(partner_hip, (184, 386))],
            (-50, 30),
            hollow=False,
        )
        hip, lean = (150, 214), 74
        me = draw(
            pose(
                hip,
                lean,
                at(at(hip, lean, TORSO), 2, ARM),
                leg(hip, (92, 376), -30),
                leg(hip, (196, 386)),
                elbow=-1,
                hollow=True,
            ),
        )
        middle = (252, 140)
        way = moving([(202, 116), (264, 116)], True)
    partner = grey(mirrored(moved(throws, -140 + 40), 230))[1:]
    shapes = moved(me, -112)
    return smaller([shapes[0], *partner, *shapes[1:], *flying(middle)], 0.7) + way


# Over the head


def standing_two_arm_overhead_throw(lowered):
    """The ball far behind the head, the body leans back a little; then it flies
    forward."""
    if lowered:
        hip, lean = (204, 214), 100
        shoulder = at(hip, lean, TORSO)
        hand = (shoulder[0] - 46, shoulder[1] - 74)
        middle = (hand[0] - 20, hand[1] + 10)
        legs = leg(hip, (196, 386))
        way = moving(swing((200, 170), 130, 74, 112), True)
    else:
        hip, lean = (176, 206), 72
        hand = at(at(hip, lean, TORSO), 22, ARM)
        middle = (hand[0] + 62, hand[1] - 20)
        legs = leg(hip, (186, 386))
        way = moving([(266, 56), (340, 48)], True)
    shapes = draw(pose(hip, lean, hand, legs, elbow=-1), front=flying(middle))
    return smaller(shapes, 0.84) + way


def thrown_back(lowered, jump):
    """From between the legs with straight arms up over the head: the ball flies
    behind the body."""
    if lowered:
        hip, lean = (206, 284), 44
        hand = hang(hip, lean, -100)
        middle = (hand[0] + 4, hand[1] + 14)
        legs = leg(hip, (256, 386))
        way = moving(swing((270, 260), 130, -36, 14), True)
    else:
        hip, lean = ((262, 150) if jump else (262, 204)), 98
        hand = at(at(hip, lean, TORSO), 112, ARM)
        middle = (hand[0] - 62, hand[1] + 6)
        legs = limb(hip, -84, -92, 30) if jump else leg(hip, (256, 386))
        way = []
    return draw(pose(hip, lean, hand, legs, elbow=-1, hollow=True), front=flying(middle)), way


def medicine_ball_scoop_throw(lowered):
    """With a jump, as far behind the body as possible."""
    shapes, way = thrown_back(lowered, True)
    if not lowered:
        way = moving([(146, 74), (120, 88), (98, 112)], True)
    return smaller(moved(shapes, 20), 0.72) + way


def backward_medicine_ball_throw(lowered):
    """To a partner who stands behind, both look the same way."""
    shapes, way = thrown_back(lowered, False)
    hip = (90, 206)
    ready = grey(body(hip, 86, [leg(hip, (88, 386))], (-20, 34), hollow=False))[1:]
    shapes = moved(shapes, 70)
    if not lowered:
        way = moving([(188, 78), (160, 76), (132, 88)], True)
    return smaller([shapes[0], *moved([0, *ready], -30)[1:], *shapes[1:]], 0.72) + way


def medicine_ball_full_twist(lowered):
    """Back to back with a partner: both turn to the same side of the picture and the
    ball goes from hand to hand."""
    view = seen(230, 384, 0, 22)
    twist = 0 if lowered else -58
    me = Trunk((52, 0, 200), 90, 0, 0, twist)
    other = Trunk((-52, 0, 200), 90, 0, 0, 58 if not lowered else 0, 180)
    ball_at = (112, 0, 252) if lowered else (0, -92, 262)
    hands = [add(ball_at, (0, s * 16, 0)) for s in (-1, 1)]
    if not lowered:
        hands = [add(ball_at, (14, -14, 0)), add(ball_at, (16, 14, 0))]
    down = ((-0.2, -0.6, -1), (-0.2, 0.6, -1))
    first = figure(view, me, hands, [(52, -20, 14), (52, 20, 14)], down)
    if lowered:
        others = [(-100, 30, 250), (-100, -30, 250)]
    else:
        others = [add(ball_at, (-14, 14, 0)), add(ball_at, (-16, -14, 0))]
    turned = ((0.2, 0.6, -1), (0.2, -0.6, -1))
    second = grey(
        figure(
            view,
            other,
            others,
            [(-52, 20, 14), (-52, -20, 14)],
            turned,
            ((-1, 0.2, 0), (-1, -0.2, 0)),
            ((-1, 0.2, -0.3), (-1, -0.2, -0.3)),
        )
    )
    shapes = [first[0], *second[1:], *first[1:], *flying(view(ball_at))]
    way = moving(
        swing((230, -34), 100, -45, -135) if not lowered else swing((230, -34), 100, -135, -45),
        True,
    )
    return smaller(shapes, 0.84) + way


# Push-ups that leave the floor


def plyo_push_up(lowered):
    """So fast up from the floor that the hands leave it."""
    ankle, up = (62, 363), 25
    hand = (62 + 285 * 0.94 - 2, 387)
    if lowered:
        shapes = push_up(True, ankle, 3, 20, hand, -82)
    else:
        top = at(ankle, up, 285)
        shapes = push_up(False, ankle, 3, up, (top[0] + 14, top[1] + 106), -76)
    return shapes + up_down(434, lowered, 210)


def plank_between(lowered, view, feet, chest, reach, hand_up, things):
    """The body is one line from the feet to the shoulders."""
    length = 182.9 + TORSO
    turn = math.degrees(math.asin((chest - feet) / length))
    toes = (-250, 0, feet)
    forward = (math.cos(math.radians(turn)), 0, math.sin(math.radians(turn)))
    hip = tuple(a + 182.9 * b for a, b in zip(toes, forward))
    trunk = Trunk(hip, turn)
    top = trunk(TORSO)
    hands = [(top[0] + 4, s * reach, hand_up) for s in (-1, 1)]
    return figure(
        view,
        trunk,
        hands,
        [add(toes, (0, s * 16, 0)) for s in (-1, 1)],
        ((-0.5, -1, 0.3), (-0.5, 1, 0.3)),
        ((0, 0, -1), (0, 0, -1)),
        ((0.2, 0, -1), (0.2, 0, -1)),
        things=things,
    )


def drop_push(lowered):
    """From two low boxes with a push down to the floor between them."""
    view = seen(262, 330, 52, 26)
    places = [cuboid(view, (24, s * 104), 90, 74, 44) for s in (-1, 1)]
    things = [((24, -104, 20), places[0]), ((-60, 104, 0), places[1])]
    shapes = (
        plank_between(lowered, view, 14, 82, 46, 10, things)
        if lowered
        else plank_between(lowered, view, 14, 150, 92, 54, things)
    )
    shapes = on_floor(smaller(shapes, 0.88), view, (-272, 90), (-148, 148), 0.88)
    return shapes + up_down(440, lowered, 190)


def incline_push_up_depth_jump(lowered):
    """The feet on a box: from the floor the hands push up onto two steps beside
    them."""
    view = seen(262, 330, 52, 26)
    places = [cuboid(view, (24, s * 104), 90, 74, 30) for s in (-1, 1)]
    things = [
        ((24, -104, 20), places[0]),
        ((-60, 104, 0), places[1]),
        ((-330, 0, 0), cuboid(view, (-262, 0), 90, 110, 66)),
    ]
    shapes = (
        plank_between(lowered, view, 80, 86, 46, 10, things)
        if lowered
        else plank_between(lowered, view, 80, 140, 92, 40, things)
    )
    shapes = on_floor(smaller(shapes, 0.82), view, (-312, 90), (-145, 145), 0.82)
    return shapes + up_down(440, lowered, 190)


# A bag and a hammer


def heavy_bag_thrust(lowered):
    """Standing in a stride with the hand on the bag: a turn of the trunk and the push
    send it away."""
    hook = (330, 30)
    tilt = 0 if lowered else 20
    top, low = at(hook, -90 + tilt, 60), at(hook, -90 + tilt, 262)
    bag = [
        line([(hook[0] - 60, hook[1]), (hook[0] + 60, hook[1])], 10, SUPPORT),
        line([hook, top], 6, SUPPORT),
        line([at(top, -90 + tilt, 30), at(low, 90 + tilt, 30)], 72, WEIGHT),
    ]
    hip, lean = ((178, 224), 84) if lowered else ((204, 226), 68)
    shoulder = at(hip, lean, TORSO)
    hand = (290, 150) if lowered else at(shoulder, 2, ARM)
    legs = leg(hip, (100, 374), -36), leg(hip, (252, 386))
    other = [line([shoulder, *arm(shoulder, -128, 20)], 20, FIGURE)]
    shapes = draw(pose(hip, lean, hand, *legs, elbow=-1), [*bag, *other])
    return smaller(shapes, 0.92) + moving(swing((324, 60), 300, -92, -72), not lowered)


def sledgehammer_swings(lowered):
    """One foot in front: the hammer comes from behind the head down onto a tyre."""
    tyre = [
        line([(312, 368), (440, 368)], 68, SUPPORT),
        *(line([(x, 344), (x, 392)], 5, CARD) for x in (316, 346, 376, 406, 436)),
    ]
    if lowered:
        hip, lean = (160, 210), 90
        shoulder = at(hip, lean, TORSO)
        hand = at(shoulder, 66, 112)
        end = at(hand, 152, 110)
        legs = leg(hip, (110, 374), -34), leg(hip, (204, 386))
        turn = 152
    else:
        hip, lean = (138, 250), 40
        shoulder = at(hip, lean, TORSO)
        hand = at(shoulder, -52, 100)
        end = (352, 312)
        turn = 8
        legs = leg(hip, (92, 372), -36), leg(hip, (196, 386))
    head = [at(end, turn + s, 19) for s in (90, 270)]
    hammer = [
        line([hand, end], 17, CARD),
        line([hand, end], 8, WEIGHT),
        line(head, 34, CARD),
        line(head, 25, WEIGHT),
        dot(hand, 11, FIGURE),
    ]
    shapes = draw(pose(hip, lean, hand, *legs, elbow=-1, hollow=True), tyre, front=hammer)
    way = moving(swing((190, 230), 160, 20, 62), lowered)
    return smaller(shapes, 0.78) + way


MOVEMENTS = drawn(
    medicine_ball_full_twist,
    sledgehammer_swings,
    supine_one_arm_overhead_throw,
    supine_two_arm_overhead_throw,
    chest_push_single_response,
    chest_push_from_3_point_stance,
    chest_push_with_run_release,
    return_push_from_stance,
    standing_two_arm_overhead_throw,
    backward_medicine_ball_throw,
    medicine_ball_scoop_throw,
    drop_push,
    incline_push_up_depth_jump,
    plyo_push_up,
    heavy_bag_thrust,
)
