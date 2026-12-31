# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fifth round for the legs and for lifts from the floor to the shoulders or over
the head."""

import math

from ..extras import ARM, STANDING, View, bell_at_shoulder, cord, limb, moved, racked_arm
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
    bar,
    barbell,
    barbell_front,
    between,
    clock,
    dot,
    draw,
    drawn,
    fold,
    front,
    front_arms,
    front_wide,
    hang,
    joint,
    kettlebell,
    kneeling,
    leg,
    line,
    moving,
    on_back,
    pose,
    smaller,
    smith,
    two_towers,
    up_down,
)
from ..space import Trunk, figure, leg_of, on_floor
from .variations_2_legs import bell as hanging_bell
from .variations_3_push import bell
from .variations_4_legs import (
    ARROW_X,
    FLOOR_START,
    HUNG,
    SPLIT,
    SWUNG,
    bells_high,
    dipped,
    held_high,
    kettlebell_from,
    split_legs,
    start,
)
from .variations_legs import on_chest

# Olympic and power lifts


def clean_and_jerk(lowered):
    """From the floor over the shoulders until one stands upright below the bar."""
    shapes = start(FLOOR_START) if lowered else held_high(STANDING, 88)
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 230)


def jerk_balance(lowered):
    """The feet stand a little apart; the front foot goes far forward while the bar
    goes up."""
    if lowered:
        hip = (184, 210)
        shoulder = at(hip, 88, TORSO)
        hand = (shoulder[0] + 38, shoulder[1] + 4)
        legs = leg(hip, (142, 381), -24), leg(hip, (222, 386))
        shapes = draw(pose(hip, 88, hand, *legs, elbow=-1, neck=80, hollow=True), *barbell(hand))
    else:
        shapes = held_high(SPLIT, 88, 200, *split_legs(SPLIT))
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 220)


def squat_jerk(lowered):
    """From the shoulders: a short dip and push; one drops under the bar into a squat
    and stands up with it."""
    shapes = dipped(barbell) if lowered else held_high(STANDING, 88)
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 220)


def rack_delivery(lowered):
    """From the front: the elbows are high and the forearms hang; then the elbows go
    round the bar to the front and the bar lies on the shoulders."""
    x, y = 232, 98
    if lowered:
        way = (SHOULDERS, 0), (SHOULDERS + 60, -6), (SHOULDERS + 62, 52)
    else:  # the upper arms point at the viewer
        way = (SHOULDERS, 0), (SHOULDERS + 10, 24), (SHOULDERS + 14, -12)
    arms = [[(x + side * dx, y + dy) for dx, dy in way] for side in (-1, 1)]
    held = barbell_front(x, y + way[-1][1], 132, 36)
    return front((x, 200), arms, behind=() if lowered else held, near=held if lowered else ()) + (
        up_down(430, lowered, 250)
    )


def kneeling_jump_squat(lowered):
    """From the knees, sitting on the heels, with one jump onto both feet and
    then up."""
    if lowered:
        knee = (246, 386)
        hip, lean = at(knee, 146, THIGH), 66
        legs = kneeling(hip, knee)
        way = moving([(370, 340), (370, 274)], True)
    else:
        hip, lean = STANDING, 88
        legs = leg(hip, (200, 386))
        way = up_down(370, False, 250)
    hand = on_back(hip, lean)
    return draw(pose(hip, lean, hand, legs, hollow=True), *barbell(hand)) + way


def weighted_jump_squat(lowered):
    """The bar stays on the shoulders: half down, then off the floor."""
    hip, lean = ((160, 296), 64) if lowered else ((204, 156), 88)
    legs = leg(hip, (200, 386)) if lowered else limb(hip, -86, -92, 32)
    hand = on_back(hip, lean)
    shapes = draw(pose(hip, lean, hand, legs, hollow=True), *barbell(hand))
    return smaller(shapes, 0.86) + up_down(360, lowered, 230)


def band_good_morning_pull_through(lowered):
    """The band runs from a post in front to the back of the neck."""
    hip, lean = ((150, 213), 10) if lowered else (STANDING, 88)
    shoulder = at(hip, lean, TORSO)
    head = at(shoulder, 18 if lowered else lean, NECK)
    hand = at(head, (18 if lowered else lean) - 100, 20)
    neck = at(at(hip, lean, TORSO + 14), lean + 90, 12)
    post = 414
    body = pose(
        hip, lean, hand, leg(hip, (200, 386)), elbow=-1, neck=18 if lowered else None, hollow=True
    )
    return draw(
        body,
        [
            line([(post, 90), (post, 398)], 10, SUPPORT),
            line([(post - 28, 399), (post + 28, 399)], 10, SUPPORT),
            line([(post, 352), neck], 6, WEIGHT),
            dot((post, 352), 9, WEIGHT),
        ],
        near=cord([neck, at(neck, lean - 80, 34)], 6),
    ) + hips(66 if lowered else 98, hip[1], lowered)


def hips(x, y, back):
    return moving([(x + 33, y), (x - 33, y)], back)


def smith_machine_hang_power_clean(lowered):
    """The bar runs on its rail: from the knees to the shoulders."""
    if lowered:
        hip, lean = (156, 226), 42
        hand = hang(hip, lean, -92)
        body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    else:
        rail = hang((156, 226), 42, -92)[0]
        hip, lean = STANDING, 88
        shift = rail - on_chest(hip, lean)[0][0]
        hip = (hip[0] + shift, hip[1])
        hand, elbow = on_chest(hip, lean)
        legs = leg(hip, (200 + shift, 386))
        body = pose(hip, lean, hand, legs, hollow=True)._replace(elbow=elbow)
    return draw(body, *smith(hand)) + up_down(370, lowered, 230)


# Squats and deadlifts


def cable_deadlifts(lowered):
    """From the front between two low pulleys, a handle in each hand."""
    x, low, torso, feet = (230, 292, 74, 44) if lowered else (230, 203, 102, 40)
    y = low - torso
    arms = front_arms(x, y, (74, 114) if lowered else (54, 120), -1)
    hands = [arm[-1] for arm in arms]
    held = two_towers(hands, 0 if lowered else 60, high=False)
    shapes = front_wide((x, low), torso, arms, feet, over=held.front)
    cables = [shape for shape in held.behind if shape[0] == "line" and shape[3] == 5]
    return [shapes[0], *held.behind, *shapes[1:], *cables, *held.front] + up_down(438, lowered, 220)


def leverage_deadlift(lowered):
    """Standing inside a machine, the back to it: its handles are beside the body and
    turn around a point behind it."""
    hip, lean = ((139, 296), 46) if lowered else ((198, 203.05), 88)
    hand = hang(hip, lean, -90)
    pivot = (-36, 300)
    if not lowered:
        hand = hang(hip, lean, -88)
    turn = -math.degrees(math.atan2(hand[1] - pivot[1], hand[0] - pivot[0]))
    plate = at(pivot, turn, 84)
    body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
    shapes = draw(
        body,
        [
            line([pivot, (pivot[0], 398)], 10, SUPPORT),
            line([(-54, 399), (160, 399)], 10, SUPPORT),
            line([pivot, hand], 9, WEIGHT),
            dot(plate, 32, WEIGHT),
            dot(plate, 7, CARD),
            dot(pivot, 12, SUPPORT),
            dot(pivot, 5, CARD),
        ],
        front=[
            line([(hand[0] - 14, hand[1]), (hand[0] + 14, hand[1])], w, ink)
            for w, ink in ((20, CARD), (11, WEIGHT))
        ],
    )
    return moved(shapes, 100) + up_down(410, lowered, 200)


def jefferson_squats(lowered):
    """The bar is between the legs, one hand in front of the body and one behind it:
    seen from the side, the bar shows its whole length."""
    hip, lean = ((176, 306), 82) if lowered else ((198, 203.05), 90)
    shoulder = at(hip, lean, TORSO)
    y = shoulder[1] + 112
    middle = 206
    ahead, back = (
        (shoulder[0] + side * math.sqrt(ARM**2 - 112**2) * (0.98), y) for side in (1, -1)
    )
    rod = [
        line([(middle - 142, y), (middle + 142, y)], 17, CARD),
        line([(middle - 142, y), (middle + 142, y)], 8, WEIGHT),
        *(
            line([(end, y - 42), (end, y + 42)], width, ink)
            for end in (middle - 116, middle + 116)
            for width, ink in ((26, CARD), (16, WEIGHT))
        ),
    ]
    legs = leg(hip, (178, 383), -6), leg(hip, (222, 384))
    other = [shoulder, fold(shoulder, back, 1), back]
    shapes = draw(pose(hip, lean, ahead, *legs, elbow=-1), [])
    near = next(i for i, shape in enumerate(shapes) if shape[0] == "line" and shape[3] == 34)
    far_leg, near_leg = shapes[near : near + 3], shapes[near + 3 : near + 6]
    rest = [shape for shape in shapes[near + 6 :]]
    arm = [line(other, 30, CARD), line(other, 20, FIGURE), dot(back, 11, FIGURE)]
    return [*shapes[:near], *far_leg, *rod, *near_leg, *arm, *rest] + up_down(408, lowered, 180)


def squat_with_plate_movers(lowered):
    """The bar on the shoulders, seen from the front: a wide squat with one foot on a
    plate. Then a step to its other side, where the inner foot pushes the plate over the
    floor to where one stood before."""
    x, low, torso, feet = (190, 292, 84, 96) if lowered else (286, 204, 102, 30)
    y = low - torso
    way = (SHOULDERS, 0), (84, 26), (74, -16)
    arms = [[(x + side * dx, y + dy) for dx, dy in way] for side in (-1, 1)]
    rod = barbell_front(x, y - 16, 118, 38)
    if lowered:
        shapes = front_wide((x, low), torso, arms, feet)
        plate = [bar(246, 393, 88, 9, 4, WEIGHT)]
        way = up_down(400, True, 190)
    else:
        inner, outer = (x - 62, 379), (x + 22, 383)
        legs = [
            [(x + side * 16, low), joint((x + side * 16, low), ankle, THIGH, SHIN, side), ankle,
             (ankle[0] + side * 14, ankle[1] + 4)]
            for side, ankle in ((-1, inner), (1, outer))
        ]
        shapes = front((x, low), arms, legs=legs)
        plate = [bar(156, 393, 88, 9, 4, WEIGHT)]
        way = moving([(156, 370), (92, 370)], True)
    return [shapes[0], *rod, *plate, *shapes[1:]] + way


def weighted_squat(lowered):
    """From the front: each foot on a bench, the weight hangs from a belt between
    them, so it can go lower than the feet."""
    x, low, torso, feet = (230, 246, 90, 74) if lowered else (230, 149, 102, 66)
    y = low - torso
    top = 344
    legs = []
    for side in (-1, 1):
        start_, ankle = (x + side * 16, low), (x + side * feet, top - 20)
        far = math.dist(start_, ankle) > 182.9
        knee = between(start_, ankle, 0.51) if far else joint(start_, ankle, THIGH, SHIN, side)
        legs.append([start_, knee, ankle, (ankle[0] + side * 14, ankle[1] + 4)])
    arms = front_arms(x, y, (112, 48), -1)
    plate_y = low + 78
    held = [
        *cord([(x - 24, low + 4), (x, low + 44), (x + 24, low + 4)], 5),
        *cord([(x, low + 44), (x, plate_y)], 5),
        line([(x, plate_y - 24), (x, plate_y + 24)], 27, CARD),
        line([(x, plate_y - 24), (x, plate_y + 24)], 17, WEIGHT),
        line([(x - 30, low + 2), (x + 30, low + 2)], 9, WEIGHT),
    ]
    benches = [
        shape
        for side in (-1, 1)
        for shape in (
            line([(x + side * 56, top), (x + side * 112, top)], 16, SUPPORT),
            line([(x + side * 84, top), (x + side * 84, 398)], 10, SUPPORT),
        )
    ]
    shapes = front((x, low), arms, legs=legs, behind=benches, near=held)
    return smaller(shapes, 0.9) + up_down(424, lowered, 200)


def lunge_sprint(lowered):
    """The bar runs on its rail: from a low lunge a jump, in which the legs change
    places."""
    hip = (186, 300) if lowered else (186, 180)
    hand = on_back(hip, 88)
    if lowered:
        legs = leg(hip, (62, 364), -65), leg(hip, (283, 386))
    else:
        legs = limb(hip, -106, -122, 60), limb(hip, -66, -88, 50)
    shapes = draw(pose(hip, 88, hand, *legs), *smith(hand))
    return smaller(shapes, 0.94) + up_down(400, lowered, 220)


def monster_walk(lowered):
    """Half from the front: a band around the knees and one around the ankles, short
    steps forward."""
    view = View(214, 366, 74, 16)
    low = 206
    body = Trunk((20, 0, low), 82)
    ahead, back = 74, -26
    feet = [(ahead, -40, 22), (back, 40, 22)] if lowered else [(back, -40, 22), (ahead, 40, 22)]
    hands = [body(4, s * 44, 22) for s in (-1, 1)]
    poles = ((1, -0.2, 0), (1, 0.2, 0))
    toes = ((1, -0.2, -0.3), (1, 0.2, -0.3))
    legs = [leg_of(body, s, f, p, t) for s, f, p, t in zip((-1, 1), feet, poles, toes)]
    rings = []
    for joint_no, share in ((1, 0.9), (2, 0.86)):
        ends = [
            tuple(a + (b - a) * share for a, b in zip(one[joint_no - 1], one[joint_no]))
            for one in legs
        ]
        rings.append([view(point) for point in ends])
    shapes = figure(
        view, body, hands, feet, ((-0.6, -1, 0), (-0.6, 1, 0)), poles, toes,
    )
    bands = []
    for one, other in rings:
        bands += cord([one, other], 7)
        for end in (one, other):
            bands += [
                line([(end[0] - 12, end[1]), (end[0] + 12, end[1])], w, ink)
                for w, ink in ((17, CARD), (9, WEIGHT))
            ]
    shapes = on_floor([*shapes, *bands], view, (-90, 130), (-110, 110))
    return shapes + moving([(330, 330), (386, 362)], True)


def balance_board(_):
    """Held: standing on a board that lies on a roller."""
    x = 230
    arms = front_arms(x, 200 - TORSO - 30, (112, 48), -1)
    shapes = front((x, 170), arms, feet=36)
    board = [
        dot((x, 382), 18, SUPPORT),
        line([(x - 86, 362), (x + 86, 358)], 12, WEIGHT),
    ]
    return smaller([shapes[0], *board, *shapes[1:]], 0.88) + clock((400, 270))


def downward_facing_balance(lowered):
    """The belly on a big ball, the hands on the floor: the legs come up until the
    body is one line."""
    hip = (234, 306)
    lean = -10
    shoulder = at(hip, lean, TORSO)
    legs = leg(hip, (94, 366), -60) if lowered else limb(hip, 176, 176, 80)
    hand = (shoulder[0] + math.sqrt(121.8**2 - (388 - shoulder[1]) ** 2), 388)
    return draw(
        pose(hip, lean, hand, legs, elbow=-1, neck=4),
        [dot((252, 356), 44, SUPPORT)],
    ) + up_down(110, lowered, 190)


# Kettlebells


def alternating_hang_clean(lowered):
    """From the front: one weight is at the shoulder while the other one hangs; they
    change places."""
    x, y = 220, 98
    low = front_arms(x, y, (58, 120), -1)
    arms = [low[0], racked_arm(x, y, 1)] if lowered else [racked_arm(x, y, -1), low[1]]
    hands = [arm[-1] for arm in arms]
    up_hand, low_hand = (hands[1], hands[0]) if lowered else (hands[0], hands[1])
    hangs = hanging_bell(low_hand, -90)[2]
    side = 1 if lowered else -1
    return (
        front((x, 200), arms, over=[*bell_at_shoulder(up_hand, side), *hangs])
        + up_down(x + side * 146, False, 160)
        + up_down(x - side * 146, True, 200)
    )


def on_the_palm(hand):
    """The ball lies in the hand, its handle hangs down in front."""
    x, y = hand[0] + 6, hand[1] - 26
    handle = [(x + 14, y - 12), (x + 36, y - 11), (x + 36, y + 15), (x + 14, y + 14)]
    return [
        line(handle, 17, CARD),
        dot((x, y), 28, CARD),
        line(handle, 7, WEIGHT),
        dot((x, y), 23, WEIGHT),
    ]


def open_palm(lowered, arms):
    low = (139, 296), 42, -98
    if lowered:
        hip, lean, turn = low
        hand = hang(hip, lean, turn)
        body = pose(hip, lean, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
        shoulder = at(hip, lean, TORSO)
        front_ = kettlebell((hand[0] - 8, hand[1] - 4)).front
    else:
        hip = STANDING
        hand = at(at(hip, 88, TORSO), -8, 58)
        body = pose(hip, 88, hand, leg(hip, (200, 386)), elbow=-1, hollow=True)
        shoulder = at(hip, 88, TORSO)
        front_ = on_the_palm(hand)
    other = []
    if arms == 1:
        turn = -128 if lowered else -112
        elbow = at(shoulder, turn, UPPER_ARM)
        other = [line([shoulder, elbow, at(elbow, turn + 22, FOREARM)], 20, FIGURE)]
    else:
        goal = (hand[0] + 14, hand[1] + (0 if lowered else -4))
        goal = goal if math.dist(shoulder, goal) < ARM else hand
        other = [line([shoulder, fold(shoulder, goal, -1), goal], 20, FIGURE)]
    return draw(body, other, front=front_) + up_down(ARROW_X, lowered, 230)


def open_palm_kettlebell_clean(lowered):
    """With both hands: on the way up the weight turns over, and the ball lands in
    the palms."""
    return open_palm(lowered, 2)


def one_arm_open_palm_kettlebell_clean(lowered):
    return open_palm(lowered, 1)


def one_arm_kettlebell_clean_and_jerk(lowered):
    """From between the legs over the shoulder until one stands upright with
    a straight arm."""
    shapes = kettlebell_from(lowered, 1, HUNG, bells_high(STANDING, 88, 1))
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 230)


def bottoms_up_clean_from_the_hang_position(lowered):
    """Swung back between the legs, then up to the shoulder: the ball stands above
    the hand."""
    if lowered:
        shapes = kettlebell_from(True, 1, SWUNG, None)
    else:
        hip = STANDING
        hand = at(at(hip, 88, TORSO), 6, 58)
        x, y = hand[0], hand[1] - 38
        handle = [(x - 12, y + 14), (x - 13, y + 38), (x + 13, y + 38), (x + 12, y + 14)]
        ball = [
            line(handle, 17, CARD),
            dot((x, y), 28, CARD),
            line(handle, 7, WEIGHT),
            dot((x, y), 23, WEIGHT),
        ]
        shapes = draw(
            pose(hip, 88, hand, leg(hip, (200, 386)), elbow=-1, hollow=True), front=ball
        )
    return smaller(shapes, 0.9) + up_down(ARROW_X, lowered, 230)


def lying_down(arm_up=90):
    """On the back, the arm with the weight points straight up."""
    hip = (250, 379)
    shoulder = at(hip, 180, TORSO)
    hand = at(shoulder, arm_up, ARM)
    legs = limb(hip, 0, 0), leg(hip, (330, 386))
    return draw(
        pose(hip, 180, hand, *legs, elbow=-1, neck=176), front=bell(hand, hand[0] - 1)
    )


def kettlebell_turkish_get_up_lunge_style(lowered):
    """From lying on the back over half kneeling to standing upright; the arm stays
    straight up all the time."""
    shapes = lying_down() if lowered else up_from_the_floor()
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 220)


def up_from_the_floor():
    """The eyes follow the weight, so the head is tilted back."""
    return with_free_arm(STANDING, 88, [leg(STANDING, (200, 386))], 98)


def with_free_arm(hip, lean, legs, neck):
    shoulder = at(hip, lean, TORSO)
    hand = at(shoulder, 90, ARM)
    free = at(shoulder, -128, UPPER_ARM)
    other = [shoulder, free, at(free, -70, FOREARM)]
    return draw(
        pose(hip, lean, hand, *legs, elbow=-1, neck=neck),
        [line(other, 20, FIGURE)],
        front=bell(hand, hand[0] - 1),
    )


def kettlebell_turkish_get_up_squat_style(lowered):
    """The same start and end; on the way both feet stand on the floor in a squat."""
    shapes = lying_down() if lowered else up_from_the_floor()
    return smaller(shapes, 0.8) + up_down(ARROW_X, lowered, 220)


# With a partner


def grey(shapes):
    """The partner: the same figure in the light colour of things."""
    return [
        (kind, SUPPORT if ink == FIGURE else ink, points, size)
        for kind, ink, points, size in shapes
    ]


def prone_manual_hamstring(lowered):
    """Face down on the floor: the heels come up against the hand of a partner."""
    hip = (196, 379)
    turn = 16 if lowered else 92
    knee = at(hip, 0, THIGH)
    ankle = at(knee, turn, SHIN)
    toes = at(ankle, turn - 76, FOOT)
    shoulder = at(hip, 180, TORSO)
    partner_hip = (410, 296)
    grip = at(ankle, turn + 90, -18) if not lowered else at(ankle, 100, 18)
    lean = 130 if lowered else 112
    top = at(partner_hip, lean, TORSO)
    reach = math.dist(top, grip)
    if reach > ARM:
        raise ValueError(f"partner {reach}")
    knees = Leg((412, 386), (456, 388), (456, 388))
    partner = grey(
        draw(pose(partner_hip, lean, grip, knees, elbow=1, neck=lean + 6))[1:]
    )
    shapes = draw(
        pose(hip, 180, (shoulder[0] - 74, 388), Leg(knee, ankle, toes), elbow=-1, neck=176),
        partner,
    )
    return smaller(shapes, 0.85) + moving([(206, 306), (256, 268)], not lowered)


MOVEMENTS = drawn(
    clean_and_jerk,
    jerk_balance,
    squat_jerk,
    rack_delivery,
    kneeling_jump_squat,
    weighted_jump_squat,
    band_good_morning_pull_through,
    smith_machine_hang_power_clean,
    cable_deadlifts,
    leverage_deadlift,
    jefferson_squats,
    squat_with_plate_movers,
    weighted_squat,
    lunge_sprint,
    monster_walk,
    balance_board,
    downward_facing_balance,
    alternating_hang_clean,
    open_palm_kettlebell_clean,
    one_arm_open_palm_kettlebell_clean,
    one_arm_kettlebell_clean_and_jerk,
    bottoms_up_clean_from_the_hang_position,
    kettlebell_turkish_get_up_lunge_style,
    kettlebell_turkish_get_up_squat_style,
    prone_manual_hamstring,
)
