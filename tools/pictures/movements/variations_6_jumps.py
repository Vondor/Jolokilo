# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sixth round, jumps, hops and running drills that go forward or straight up, seen
from the side. In the air the feet are clearly above the floor line."""

from ..extras import ARM, behind_all, limb, moved
from ..parts import (
    CARD,
    FIGURE,
    FOREARM,
    SUPPORT,
    THIGH,
    TORSO,
    UPPER_ARM,
    Leg,
    at,
    bar,
    bench,
    dot,
    draw,
    drawn,
    dumbbell,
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
from .variations_4_legs import crouched

# What stands on the floor. A cone is about 30 cm high, a hurdle 45, a box 45.


def cone(x, high=62, half=24):
    return [
        (
            "polygon",
            SUPPORT,
            [(x - 13, 402), (x - 4, 404 - high), (x + 4, 404 - high), (x + 13, 402)],
            0,
        ),
        line([(x - half, 400), (x + half, 400)], 7, SUPPORT),
    ]


def hurdle(x, high=88):
    """Seen a little from the front, so that its bar can be told from a post."""
    near, far = (x - 20, 400), (x + 20, 390)
    tops = [(px, py - high) for px, py in (near, far)]
    return [
        line([far, tops[1]], 6, SUPPORT),
        line([near, tops[0]], 6, SUPPORT),
        line(tops, 12, SUPPORT),
        *(line([(px - 14, py), (px + 14, py)], 6, SUPPORT) for px, py in (near, far)),
    ]


def box(x, high=92, wide=120):
    """`x` is its left edge."""
    return [bar(x, 404 - high, wide, high, 4, SUPPORT)]


def arm(shoulder, upper, lower):
    elbow = at(shoulder, upper, UPPER_ARM)
    return elbow, at(elbow, lower, FOREARM)


def body(hip, lean, legs, near, far=None, behind=(), neck=None, hollow=True, held=lambda hand: ()):
    """The figure by the angles of its arms; `legs` holds the far leg first."""
    shoulder = at(hip, lean, TORSO)
    elbow, hand = arm(shoulder, *near)
    figure = pose(hip, lean, hand, *legs, elbow=-1, neck=neck, hollow=hollow)
    other = [line([shoulder, *arm(shoulder, *far)], 20, FIGURE)] if far else []
    return draw(figure._replace(elbow=elbow), [*behind, *other], front=held(hand))


def over(centre, radius, start=130, end=50):
    """The way of a jump over something."""
    return moving(swing(centre, radius, start, end), True)


def tucked(hip, lean=66):
    """Both feet high in front of the body, the arms forward."""
    return body(hip, lean, [limb(hip, 10, -72, 76)], (-6, 22))


# Both feet


def hopping(lowered, things, height, share=0.78):
    """From a short squat over the first obstacle to the next one."""
    if lowered:
        shapes = moved(crouched(), -96)
        way = over((208, 262), 92, 128, 52)
    else:
        shapes = tucked((170, height))
        way = moving([(40, 150), (100, 150)], True)
    return smaller(behind_all(shapes, things), share) + way


def hurdle_hops(lowered):
    """With both feet over one hurdle after the other."""
    return hopping(lowered, [*hurdle(222), *hurdle(400)], 186)


def front_cone_hops_or_hurdle_hops(lowered):
    return hopping(lowered, [*cone(222), *cone(400)], 208)


def bench_jump(lowered):
    """With both feet over a bench to its other side."""
    seat = bench((180, 330), (284, 330), 194, 270)
    if lowered:
        shapes = moved(crouched(), -110)
        way = over((226, 250), 100, 134, 46)
    else:
        shapes = tucked((196, 190))
        way = moving([(338, 236), (366, 272), (382, 316), (388, 362)], True)
    return smaller(behind_all(shapes, seat), 0.78) + way


def frog_hops(lowered):
    """Hands behind the head, the trunk upright: from the deep squat low and far
    forward."""
    hip, lean = ((126, 334), 76) if lowered else ((214, 242), 76)
    head = at(at(hip, lean, TORSO), lean, 46)
    hand = (head[0] - 20, head[1] + 6)
    legs = leg(hip, (170, 386)) if lowered else limb(hip, -8, -84, 66)
    figure = pose(hip, lean, hand, legs, elbow=1, hollow=True)
    figure = figure._replace(elbow=fold(at(hip, lean, TORSO), hand, 1))
    way = [(212, 262), (244, 234), (282, 226), (318, 240)] if lowered else [(80, 250), (142, 250)]
    return smaller(draw(figure), 0.94) + moving(way, True)


def double_leg_butt_kick(lowered):
    """Straight up from a short squat; in the air the heels touch the buttocks."""
    if lowered:
        shapes = crouched((166, 254), 66, -120)
    else:
        hip = (196, 210)
        shapes = body(hip, 86, [limb(hip, -76, -206, 60)], (-50, 24))
    return smaller(shapes, 0.84) + up_down(370, lowered, 210)


def linear_depth_jump(lowered, high=92, share=0.66):
    """Down from one box to the floor between them and at once up onto the other."""
    boxes = [*box(-30, 92, 116), *box(306, high, 130)]
    if lowered:
        shapes = moved(crouched((158, 292), 56), 6)
        ways = moving([(136, 214), (164, 206), (186, 216), (194, 238)], True)
    else:
        hip = (330, 404 - high - 18 - 118)
        shapes = body(hip, 64, [leg(hip, (372, 404 - high - 18))], (-20, 24))
        ways = moving([(196, 320), (202, 268), (218, 226), (244, 200)], True)
    return smaller(behind_all(shapes, boxes), share) + ways


def depth_jump_leap(lowered):
    """From a low box down to the floor and at once up onto a much higher one."""
    boxes = [*box(-30, 74, 116), *box(306, 138, 130)]
    if lowered:
        shapes = moved(crouched((158, 292), 56), 6)
        way = moving([(136, 226), (164, 216), (186, 224), (194, 242)], True)
    else:
        hip = (330, 404 - 138 - 18 - 118)
        shapes = body(hip, 64, [leg(hip, (372, 404 - 138 - 18))], (-20, 24))
        way = moving([(196, 320), (200, 262), (214, 214), (240, 184)], True)
    return smaller(behind_all(shapes, boxes), 0.66) + way


def quick_leap(lowered):
    """Onto the box with bent legs, then at once high off it again."""
    case = box(120, 92, 130)
    if lowered:
        hip = (146, 168)
        shapes = body(hip, 56, [leg(hip, (190, 294))], (-120, -96))
        way = moving([(56, 322), (56, 266), (66, 218), (88, 184)], True)
    else:
        hip = (322, 142)
        shapes = body(hip, 80, [limb(hip, -76, -104, 50)], (76, 84))
        way = moving([(206, 236), (218, 206), (236, 184), (258, 172)], True)
    return smaller(behind_all(shapes, case), 0.72) + way


def dumbbell_seated_box_jump(lowered):
    """From sitting on a bench with a dumbbell at the chest onto the box."""
    seat = bench((40, 322), (136, 322), 54, 122)
    things = [*seat, *box(280, 92, 130)]
    if lowered:
        hip, lean, foot = (104, 292), 58, (190, 386)
        way = moving([(236, 226), (252, 196), (278, 180), (310, 182)], True)
    else:
        hip, lean, foot = (286, 194), 62, (334, 294)
        way = moving([(136, 250), (152, 214), (178, 194), (208, 190)], True)
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -44, 50)
    held = dumbbell(hand, 90, 1.25)
    shapes = draw(pose(hip, lean, hand, leg(hip, foot), elbow=-1, hollow=True), *held)
    return smaller(behind_all(shapes, things), 0.76) + way


# One foot


def single_leg_butt_kick(lowered):
    """The other knee stays raised in front; the heel of the jumping leg goes to the
    buttocks."""
    hip = (184, 218) if lowered else (184, 196)
    raised = limb(hip, 0, -92, 84)
    jumping = leg(hip, (196, 386)) if lowered else limb(hip, -84, -212, 60)
    shapes = body(hip, 82, [raised, jumping], (-108, -20), (-60, 30))
    return smaller(shapes, 0.84) + up_down(370, lowered, 210)


def single_leg_hop_progression(lowered):
    """On the same leg over one cone after the other."""
    cones = [*cone(216), *cone(396)]
    if lowered:
        hip = (92, 216)
        legs = limb(hip, -8, -104, 84), leg(hip, (104, 386))
        way = over((224, 214), 76, 122, 50)
        arms = (-128, -60), (-60, 20)
    else:
        hip = (196, 162)
        legs = limb(hip, 6, -110, 84), limb(hip, -58, -98, 70)
        way = moving([(50, 160), (110, 160)], True)
        arms = (-30, 30), (-120, -40)
    shapes = body(hip, 80, legs, *arms)
    return smaller(behind_all(shapes, cones), 0.8) + way


def on_box_edge(lowered, near_up, arms):
    """One foot on the box, the other one on the floor behind it."""
    step, floor = (258, 294), (140, 386)
    hip = (174, 216)
    legs = [leg(hip, floor), leg(hip, step)]
    return body(hip, 74, legs if near_up else legs[::-1], *arms)


def bench_sprint(lowered):
    """One foot on the box, the other on the floor: with a push up they change
    places in the air."""
    case = box(218, 92, 130)
    if lowered:
        shapes = on_box_edge(True, True, ((-120, -30), (-40, 40)))
    else:
        hip = (196, 158)
        # The near leg goes back to the floor, the far one comes up to the box.
        shapes = body(
            hip, 80, [limb(hip, -2, -92, 84), limb(hip, -112, -128, 60)], (-30, 50), (-130, -40)
        )
    return smaller(behind_all(shapes, case), 0.8) + up_down(400, lowered, 190)


def single_leg_push_off(lowered):
    """One foot stays above the box: it pushes the body straight up and lands there
    again."""
    case = box(218, 92, 130)
    if lowered:
        shapes = on_box_edge(True, True, ((-112, -70), (-70, -20)))
    else:
        hip = (246, 84)
        shapes = body(
            hip, 88, [limb(hip, -106, -112, 56), limb(hip, -84, -88, 40)], (70, 84), (56, 74)
        )
    return smaller(behind_all(shapes, case), 0.72) + up_down(400, lowered, 190)


def box_skip(lowered):
    """Off the first box with one knee high, down to the ground between the boxes, and
    from there up to the next box."""
    boxes = [*box(-70, 92, 112), *box(388, 92, 112)]
    if lowered:
        hip = (60, 112)
        legs = leg(hip, (16, 284), -46), limb(hip, 8, -92, 84)
        way = moving([(186, 166), (206, 186), (218, 216), (222, 250)], True)
        arms = (-126, -40), (-34, 46)
    else:
        hip = (182, 244)
        legs = leg(hip, (166, 384)), leg(hip, (222, 386))
        way = moving([(306, 270), (322, 234), (346, 220), (370, 236), (382, 276)], True)
        arms = (-40, 40), (-128, -40)
    shapes = body(hip, 80 if lowered else 66, legs, *arms)
    return smaller(behind_all(shapes, boxes), 0.7) + way


# Running


def fast_skipping(lowered):
    """A low hop on one foot with the other knee up, then the step onto the next
    foot; close to the floor."""
    if lowered:
        hip = (190, 190)
        legs = limb(hip, -12, -104, 84), limb(hip, -90, -98, 60)
        arms = (-40, 48), (-128, -50)
    else:
        hip = (190, 210)
        legs = leg(hip, (130, 372), -44), leg(hip, (246, 383), 8)
        arms = (-118, -34), (-62, 30)
    return smaller(body(hip, 84, legs, *arms), 0.88) + moving([(330, 200), (394, 200)], True)


def moving_claw_series(lowered):
    """Running: the heel goes to the buttocks, then the leg reaches forward and the
    foot strikes the ground from above."""
    hip = (190, 200)
    if lowered:
        legs = leg(hip, (204, 382)), limb(hip, -96, -214, 70)
        arms = (-40, 50), (-132, -46)
        way = moving(swing((150, 250), 70, 250, 160), True)
    else:
        legs = limb(hip, -112, -146, 66), limb(hip, -22, -66, 74)
        arms = (-132, -46), (-40, 50)
        way = moving([(372, 236), (374, 276), (362, 312)], True)
    return smaller(body(hip, 80, legs, *arms), 0.92) + way


def linear_3_part_start_technique(lowered):
    """Low over the front foot with one hand on the line and the other arm up behind;
    then the first long push."""
    if lowered:
        hip, lean = (150, 262), -4
        shoulder = at(hip, lean, TORSO)
        legs = leg(hip, (128, 374), -34), leg(hip, (206, 386))
        shapes = draw(
            pose(hip, lean, (shoulder[0] + 14, 388), *legs, elbow=-1, neck=-22, hollow=True),
            [line([shoulder, *arm(shoulder, 146, 158)], 20, FIGURE)],
        )
        return [
            shapes[0],
            line([(shoulder[0] + 2, 402), (shoulder[0] + 34, 402)], 6, SUPPORT),
            *shapes[1:],
        ] + moving([(330, 220), (394, 220)], True)
    hip, lean = (190, 236), 44
    legs = leg(hip, (74, 370), -48), limb(hip, 6, -112, 84)
    shapes = body(hip, lean, legs, (-150, -70), (-20, 60))
    return shapes + moving([(330, 300), (394, 300)], True)


def linear_acceleration_wall_drill(lowered):
    """Leaning against a wall with straight arms: one knee comes up fast and goes
    straight down again."""
    foot, lean = (92, 377), 58
    hip = at(foot, lean, 182.9)
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, -4, ARM)
    down = leg(hip, foot, -32)
    knee = at(hip, -6, THIGH)
    ankle = at(knee, -116, 90)
    other = leg(hip, (foot[0] + 8, foot[1] - 1), -32)
    legs = [other if lowered else down, down if lowered else Leg(knee, ankle, at(ankle, -26, 30))]
    wall = bar(hand[0] + 8, 20, 18, 384, 2, SUPPORT)
    shapes = draw(pose(hip, lean, hand, *legs, elbow=-1), [wall])
    return smaller(shapes, 0.92) + up_down(322, lowered, 330)


def mirrored(shapes, middle=230):
    """Seen the other way round."""

    def place(point):
        return (2 * middle - point[0], point[1])

    result = [shapes[0]]
    for kind, ink, points, size in shapes[1:]:
        if kind == "bar":
            points = (2 * middle - points[0] - points[2], *points[1:])
        else:
            points = place(points) if kind == "dot" else [place(point) for point in points]
        result.append((kind, ink, points, size))
    return result


def single_cone_sprint_drill(lowered):
    """Quick short steps with high knees around one cone: here on one side of it, then
    on the other."""
    hip = (108, 204)
    legs = leg(hip, (112, 386)), limb(hip, -4, -96, 84)
    shapes = body(hip, 86, legs, (-128, -46), (-36, 50), hollow=False)
    ring = [(230 + 100 * x, 352 + 34 * y) for x, y in swing((0, 0), 1, 196, 320)]
    if not lowered:
        shapes = mirrored(shapes)
        ring = [(460 - x, 704 - y) for x, y in ring]
    small = smaller([shapes[0], *cone(230), *shapes[1:]], 0.8)
    return [small[0], *small[1:3], *moving(ring, True), *small[3:]]


def kneeling_arm_drill(lowered):
    """On one knee: only the arms work, as when one runs."""
    hip = (180, 294)
    back = kneeling(hip)
    legs = back, leg(hip, (270, 386))
    arms = (-134, -44), (-44, 52)
    first, second = arms if lowered else arms[::-1]
    shapes = body(hip, 88, legs, first, second)
    way = swing((196, 190), 160, -34, 8)
    return shapes + moving(way, not lowered)


def vertical_swing(lowered):
    """From between the legs up over the head, until the feet leave the floor."""
    if lowered:
        hip, lean = (134, 240), 26
        hand = hang(hip, lean, -118)
        legs = leg(hip, (192, 386))
        turn = -118
    else:
        hip, lean = (200, 152), 88
        hand = hang(hip, lean, 80)
        legs = limb(hip, -90, -94, 30)
        turn = 80
    held = dumbbell(at(hand, turn, 6), turn + 90 if lowered else 0, 1.3)
    held = held._replace(front=[dot(hand, 13, CARD), dot(hand, 10, FIGURE)])
    shapes = draw(pose(hip, lean, hand, legs, elbow=-1, hollow=True), *held)
    return smaller(shapes, 0.74) + moving(swing((190, 250), 160, -26, 26), not lowered)


MOVEMENTS = drawn(
    hurdle_hops,
    front_cone_hops_or_hurdle_hops,
    bench_jump,
    frog_hops,
    double_leg_butt_kick,
    linear_depth_jump,
    depth_jump_leap,
    quick_leap,
    dumbbell_seated_box_jump,
    single_leg_butt_kick,
    single_leg_hop_progression,
    bench_sprint,
    single_leg_push_off,
    box_skip,
    fast_skipping,
    moving_claw_series,
    linear_3_part_start_technique,
    linear_acceleration_wall_drill,
    single_cone_sprint_drill,
    kneeling_arm_drill,
    vertical_swing,
)
