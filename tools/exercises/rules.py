# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""How an entry of free-exercise-db becomes one of ours.

docs/EXERCISES.md explains these rules; change both together. They only sort
what the source says into our areas. None of it was compared with studies.
"""

LEFT_OUT = {"stretching", "cardio"}

EQUIPMENT = {
    "barbell": "barbell",
    "dumbbell": "dumbbell",
    "cable": "cable",
    "machine": "machine",
    "kettlebells": "kettlebell",
    "e-z curl bar": "ez_bar",
    "medicine ball": "medicine_ball",
    "body only": "bodyweight",
    "bands": "bands",
    "exercise ball": "exercise_ball",
    "foam roll": "foam_roll",
    "other": "other",
}

# Areas the source and the body picture share. "shoulders" and "abdominals"
# need the name of the exercise, see below.
AREAS = {
    "abductors": "outer_hips",
    "adductors": "inner_thighs",
    "biceps": "biceps",
    "calves": "calves",
    "chest": "chest",
    "forearms": "forearms",
    "glutes": "glutes",
    "hamstrings": "back_thighs",
    "lats": "lats",
    "lower back": "lower_back",
    "middle back": "upper_back",
    "neck": "neck",
    "quadriceps": "front_thighs",
    "traps": "upper_back",
    "triceps": "triceps",
}

# The first line with a word of the exercise's name wins.
SHOULDER_WORDS = [
    ("rear_shoulders", ["rear", "reverse fly", "back fly", "face pull", "pull apart", "bent over low"]),
    ("side_shoulders", ["lateral", "upright", "scaption"]),
    ("front_shoulders", ["front"]),
]
SIDE_ABS_WORDS = [
    "oblique", "side bend", "side bridge", "side jackknife", "twist", "wood chop",
    "windmill", "heel toucher", "180",
]


def words(name):
    return " ".join(name.lower().replace("-", " ").split())


def shoulder_area(entry):
    name = words(entry["name"])
    # As a helper the shoulder follows the movement; only an upright row says
    # by its name what the shoulder does there.
    if "shoulders" in entry["primaryMuscles"] or "upright" in name:
        for area, hints in SHOULDER_WORDS:
            if any(hint in name for hint in hints):
                return area
    return "rear_shoulders" if entry["force"] == "pull" else "front_shoulders"


def belly_area(entry):
    name = words(entry["name"])
    is_side = "abdominals" in entry["primaryMuscles"] and any(w in name for w in SIDE_ABS_WORDS)
    return "side_abs" if is_side else "abs"


def area(muscle, entry):
    if muscle == "shoulders":
        return shoulder_area(entry)
    if muscle == "abdominals":
        return belly_area(entry)
    return AREAS[muscle]


def muscles(entry):
    """Our areas with their role. An area named twice keeps the stronger one."""
    found = {area(m, entry): "helping" for m in entry["secondaryMuscles"]}
    found |= {area(m, entry): "main" for m in entry["primaryMuscles"]}
    return found


# What is logged. The source does not say it.
WITH_KILOS = {"barbell", "dumbbell", "cable", "machine", "kettlebells", "e-z curl bar", "medicine ball"}
# "other" can be anything from a sled to rings; these move only the
# body. Compared with the source's descriptions, which the names can hide.
OTHER_WITHOUT_KILOS = set(
    """Ab_Roller Band_Assisted_Pull-Up Bodyweight_Mid_Row Dips_-_Chest_Version
    Gironda_Sternum_Chins Hyperextensions_Back_Extensions Inverted_Row Inverted_Row_with_Straps
    Kipping_Muscle_Up Knee_Hip_Raise_On_Parallel_Bars London_Bridges Mixed_Grip_Chin Muscle_Up
    One_Arm_Chin-Up Parallel_Bar_Dip Platform_Hamstring_Slides Ring_Dips Rocky_Pull-Ups_Pulldowns
    Rope_Climb Seated_Band_Hamstring_Curl Side_To_Side_Chins Single-Leg_High_Box_Squat
    Suspended_Fallout Suspended_Push-Up Suspended_Reverse_Crunch Suspended_Row
    Suspended_Split_Squat Weighted_Sit-Ups_-_With_Bands""".split()
)
KIND_BY_HAND = {
    "Battling_Ropes": "seconds",
    "Bodyweight_Flyes": "reps",
    "Weighted_Ball_Hyperextension": "weight_reps",
    "Weighted_Ball_Side_Bend": "weight_reps",
}


def kind(entry):
    if entry["id"] in KIND_BY_HAND:
        return KIND_BY_HAND[entry["id"]]
    if entry["force"] == "static":
        return "seconds"
    if entry["equipment"] in WITH_KILOS:
        return "weight_reps"
    if entry["equipment"] == "other" and entry["category"] != "plyometrics":
        return "reps" if entry["id"] in OTHER_WITHOUT_KILOS else "weight_reps"
    return "reps"
