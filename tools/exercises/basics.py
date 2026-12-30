# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The 30 basic movements: our names, and which entries of the source belong to them.

`source` is the entry a movement gets its equipment, kind and muscles from; it
is not listed a second time. `variations` are entries that are the same
movement beyond doubt by their name alone. An entry left out of them loses
nothing: it stays in the list by itself.

A key never changes, because plans on people's phones point to it.

`checked` holds muscles compared with studies (docs/RESEARCH.md). They replace
those of the source, and the variations take them over as a guess. Without it
the converted muscles stay, marked "not checked yet". `without` names a muscle
that one variation does not use.
"""

MAIN, HELPING, LIGHT = "main", "helping", "light"


def movement(en, de, pl, source, variations="", checked=None, without=None):
    return {
        "names": {"en": en, "de": de, "pl": pl},
        "source": source,
        "variations": variations.split(),
        "checked": checked,
        "without": without or {},
    }


BASICS = {
    # Legs and glutes
    "squat": movement(
        "Squat", "Kniebeuge", "Przysiad", "Barbell_Squat",
        """Barbell_Full_Squat Barbell_Squat_To_A_Bench Bodyweight_Squat Box_Squat
        Box_Squat_with_Bands Box_Squat_with_Chains Dumbbell_Squat Dumbbell_Squat_To_A_Bench
        Front_Barbell_Squat Front_Barbell_Squat_To_A_Bench Front_Squat_Clean_Grip Goblet_Squat
        Narrow_Stance_Squats Olympic_Squat Smith_Machine_Squat Speed_Box_Squat Speed_Squats
        Squat_with_Bands Squat_with_Chains Squats_-_With_Bands Weighted_Squat
        Wide_Stance_Barbell_Squat""",
        checked={
            "front_thighs": MAIN,
            "inner_thighs": MAIN,
            "glutes": MAIN,
            "lower_back": HELPING,
            "back_thighs": LIGHT,
        },
    ),
    "leg_press": movement(
        "Leg press", "Beinpresse", "Wyciskanie na suwnicy", "Leg_Press",
        "Narrow_Stance_Leg_Press Smith_Machine_Leg_Press",
        checked={
            "front_thighs": MAIN,
            "glutes": MAIN,
            "inner_thighs": HELPING,
            "back_thighs": LIGHT,
            "calves": LIGHT,
        },
    ),
    "lunge": movement(
        "Lunge", "Ausfallschritt", "Wykroki", "Dumbbell_Lunges",
        """Barbell_Lunge Barbell_Walking_Lunge Bodyweight_Walking_Lunge
        Dumbbell_Rear_Lunge""",
        checked={
            "front_thighs": MAIN,
            "glutes": MAIN,
            "back_thighs": LIGHT,
            "inner_thighs": LIGHT,
            "lower_back": LIGHT,
        },
    ),
    "deadlift": movement(
        "Deadlift", "Kreuzheben", "Martwy ciąg", "Barbell_Deadlift",
        """Axle_Deadlift Deadlift_with_Bands Deadlift_with_Chains Deficit_Deadlift
        Reverse_Band_Deadlift""",
        checked={
            "back_thighs": MAIN,
            "front_thighs": MAIN,
            "glutes": MAIN,
            "lower_back": HELPING,
            "upper_back": HELPING,
            "forearms": LIGHT,
            "calves": LIGHT,
            "inner_thighs": LIGHT,
            "lats": LIGHT,
        },
    ),
    "romanian_deadlift": movement(
        "Romanian deadlift", "Rumänisches Kreuzheben", "Rumuński martwy ciąg",
        "Romanian_Deadlift", "Romanian_Deadlift_from_Deficit",
        checked={
            "back_thighs": MAIN,
            "glutes": HELPING,
            "lower_back": HELPING,
            "forearms": LIGHT,
        },
    ),
    "hip_thrust": movement(
        "Hip thrust", "Hip Thrust", "Hip thrust", "Barbell_Hip_Thrust",
        checked={
            "glutes": MAIN,
            "back_thighs": LIGHT,
            "front_thighs": LIGHT,
        },
    ),
    "leg_curl": movement(
        "Leg curl", "Beinbeuger", "Uginanie nóg", "Lying_Leg_Curls",
        "Seated_Leg_Curl Standing_Leg_Curl",
        checked={
            "back_thighs": MAIN,
            "inner_thighs": LIGHT,
        },
    ),
    "leg_extension": movement(
        "Leg extension", "Beinstrecker", "Prostowanie nóg", "Leg_Extensions",
        "Single-Leg_Leg_Extension",
        checked={
            "front_thighs": MAIN,
        },
    ),
    "calf_raise": movement(
        "Calf raise", "Wadenheben", "Wspięcia na palce", "Standing_Calf_Raises",
        """Barbell_Seated_Calf_Raise Calf_Raise_On_A_Dumbbell Calf_Raises_-_With_Bands
        Donkey_Calf_Raises Dumbbell_Seated_One-Leg_Calf_Raise Rocking_Standing_Calf_Raise
        Seated_Calf_Raise Smith_Machine_Calf_Raise Standing_Barbell_Calf_Raise
        Standing_Dumbbell_Calf_Raise""",
        checked={
            "calves": MAIN,
        },
    ),
    # Chest
    "bench_press": movement(
        "Bench press", "Bankdrücken", "Wyciskanie na ławce",
        "Barbell_Bench_Press_-_Medium_Grip",
        """Bench_Press_-_Powerlifting Bench_Press_-_With_Bands Bench_Press_with_Chains
        Dumbbell_Bench_Press Dumbbell_Bench_Press_with_Neutral_Grip Machine_Bench_Press
        One_Arm_Dumbbell_Bench_Press Reverse_Band_Bench_Press Smith_Machine_Bench_Press
        Wide-Grip_Barbell_Bench_Press""",
        checked={
            "chest": MAIN,
            "front_shoulders": HELPING,
            "triceps": HELPING,
        },
    ),
    "incline_press": movement(
        "Incline press", "Schrägbankdrücken", "Wyciskanie na skosie",
        "Barbell_Incline_Bench_Press_-_Medium_Grip",
        """Hammer_Grip_Incline_DB_Bench_Press Incline_Cable_Chest_Press
        Incline_Dumbbell_Bench_With_Palms_Facing_In Incline_Dumbbell_Press
        Leverage_Incline_Chest_Press Smith_Machine_Incline_Bench_Press""",
        checked={
            "chest": MAIN,
            "front_shoulders": HELPING,
            "triceps": HELPING,
        },
    ),
    "dips": movement(
        "Dips", "Dips", "Dipy", "Dips_-_Chest_Version",
        "Dip_Machine Dips_-_Triceps_Version Parallel_Bar_Dip Ring_Dips",
        checked={
            "chest": MAIN,
            "triceps": MAIN,
            "front_shoulders": HELPING,
        },
    ),
    "fly": movement(
        "Fly", "Fliegende", "Rozpiętki", "Dumbbell_Flyes",
        """Decline_Dumbbell_Flyes Flat_Bench_Cable_Flyes Incline_Cable_Flye
        Incline_Dumbbell_Flyes Incline_Dumbbell_Flyes_-_With_A_Twist
        One-Arm_Flat_Bench_Dumbbell_Flye""",
        checked={
            "chest": MAIN,
            "front_shoulders": HELPING,
            "biceps": LIGHT,
        },
    ),
    # Back. Pull-up and lat pulldown are one movement, but one is logged in
    # repetitions and the other in kilos, so each has an entry of its own.
    "pull_up": movement(
        "Pull-up", "Klimmzüge", "Podciąganie na drążku", "Pullups",
        "Band_Assisted_Pull-Up V-Bar_Pullup Weighted_Pull_Ups Wide-Grip_Rear_Pull-Up",
        checked={
            "lats": MAIN,
            "biceps": HELPING,
            "rear_shoulders": HELPING,
            "upper_back": HELPING,
            "forearms": LIGHT,
            "lower_back": LIGHT,
        },
    ),
    "lat_pulldown": movement(
        "Lat pulldown", "Latzug", "Ściąganie drążka", "Wide-Grip_Lat_Pulldown",
        """Close-Grip_Front_Lat_Pulldown Full_Range-Of-Motion_Lat_Pulldown One_Arm_Lat_Pulldown
        Underhand_Cable_Pulldowns V-Bar_Pulldown Wide-Grip_Pulldown_Behind_The_Neck""",
        checked={
            "lats": MAIN,
            "biceps": HELPING,
            "rear_shoulders": HELPING,
            "upper_back": HELPING,
            "forearms": LIGHT,
            "side_shoulders": LIGHT,
        },
    ),
    "row": movement(
        "Row", "Rudern", "Wiosłowanie", "Bent_Over_Barbell_Row",
        """Bent_Over_One-Arm_Long_Bar_Row Bent_Over_Two-Arm_Long_Bar_Row
        Bent_Over_Two-Dumbbell_Row Bent_Over_Two-Dumbbell_Row_With_Palms_In Dumbbell_Incline_Row
        Lying_T-Bar_Row One-Arm_Dumbbell_Row One-Arm_Kettlebell_Row One-Arm_Long_Bar_Row
        Reverse_Grip_Bent-Over_Rows Seated_Cable_Rows Seated_One-arm_Cable_Pulley_Rows
        Smith_Machine_Bent_Over_Row T-Bar_Row_with_Handle Two-Arm_Kettlebell_Row""",
        checked={
            "lats": MAIN,
            "upper_back": MAIN,
            "biceps": HELPING,
            "lower_back": HELPING,
            "rear_shoulders": HELPING,
            "side_shoulders": HELPING,
            "forearms": LIGHT,
        },
        # The bench holds the chest, so the lower back has nothing to hold.
        without={"Lying_T-Bar_Row": "lower_back", "Dumbbell_Incline_Row": "lower_back"},
    ),
    "back_extension": movement(
        "Back extension", "Rückenstrecker", "Prostowanie grzbietu",
        "Hyperextensions_Back_Extensions",
        "Hyperextensions_With_No_Hyperextension_Bench Weighted_Ball_Hyperextension",
        checked={
            "back_thighs": MAIN,
            "lower_back": MAIN,
            "glutes": HELPING,
        },
    ),
    "shrug": movement(
        "Shrug", "Shrugs", "Szrugsy", "Barbell_Shrug",
        """Barbell_Shrug_Behind_The_Back Cable_Shrugs Calf-Machine_Shoulder_Shrug
        Dumbbell_Shrug Leverage_Shrug Smith_Machine_Behind_the_Back_Shrug""",
        checked={
            "upper_back": MAIN,
            "forearms": LIGHT,
        },
    ),
    "pullover": movement(
        "Pullover", "Überzüge", "Przenoszenie hantla za głowę",
        "Straight-Arm_Dumbbell_Pullover",
        "Bent-Arm_Barbell_Pullover Bent-Arm_Dumbbell_Pullover Wide-Grip_Decline_Barbell_Pullover",
        checked={
            "chest": MAIN,
            "triceps": HELPING,
            "front_shoulders": LIGHT,
            "lats": LIGHT,
            "rear_shoulders": LIGHT,
        },
    ),
    # Shoulders
    "overhead_press": movement(
        "Overhead press", "Schulterdrücken", "Wyciskanie nad głowę",
        "Standing_Military_Press",
        """Alternating_Cable_Shoulder_Press Barbell_Shoulder_Press Cable_Shoulder_Press
        Dumbbell_One-Arm_Shoulder_Press Dumbbell_Shoulder_Press Leverage_Shoulder_Press
        Machine_Shoulder_Military_Press Seated_Barbell_Military_Press
        Seated_Cable_Shoulder_Press Shoulder_Press_-_With_Bands
        Smith_Machine_Overhead_Shoulder_Press Two-Arm_Kettlebell_Military_Press""",
        checked={
            "front_shoulders": MAIN,
            "side_shoulders": MAIN,
            "triceps": HELPING,
            "chest": LIGHT,
            "rear_shoulders": LIGHT,
            "upper_back": LIGHT,
        },
    ),
    "side_raise": movement(
        "Side raise", "Seitheben", "Wznosy bokiem", "Side_Lateral_Raise",
        """Cable_Seated_Lateral_Raise Lateral_Raise_-_With_Bands One-Arm_Side_Laterals
        Seated_Side_Lateral_Raise""",
        checked={
            "side_shoulders": MAIN,
            "front_shoulders": HELPING,
            "rear_shoulders": HELPING,
        },
    ),
    "reverse_fly": movement(
        "Reverse fly", "Reverse Fly", "Odwrotne rozpiętki", "Reverse_Flyes",
        """Back_Flyes_-_With_Bands Cable_Rear_Delt_Fly Reverse_Flyes_With_External_Rotation
        Reverse_Machine_Flyes Sled_Reverse_Flye""",
        checked={
            "rear_shoulders": MAIN,
            "side_shoulders": MAIN,
            "upper_back": HELPING,
        },
    ),
    "upright_row": movement(
        "Upright row", "Aufrechtes Rudern", "Podciąganie sztangi wzdłuż tułowia", "Upright_Barbell_Row",
        """Dumbbell_One-Arm_Upright_Row Smith_Machine_One-Arm_Upright_Row
        Smith_Machine_Upright_Row Standing_Dumbbell_Upright_Row Upright_Cable_Row
        Upright_Row_-_With_Bands""",
        checked={
            "side_shoulders": MAIN,
            "front_shoulders": HELPING,
            "rear_shoulders": HELPING,
            "upper_back": HELPING,
            "biceps": LIGHT,
        },
    ),
    # Arms
    "biceps_curl": movement(
        "Biceps curl", "Bizepscurls", "Uginanie na biceps", "Dumbbell_Bicep_Curl",
        """Alternate_Incline_Dumbbell_Curl Barbell_Curl Close-Grip_EZ_Bar_Curl
        Close-Grip_Standing_Barbell_Curl Dumbbell_Alternate_Bicep_Curl EZ-Bar_Curl
        Incline_Dumbbell_Curl Machine_Bicep_Curl Seated_Dumbbell_Curl Standing_Biceps_Cable_Curl
        Standing_One-Arm_Cable_Curl Wide-Grip_Standing_Barbell_Curl""",
        checked={
            "biceps": MAIN,
            "forearms": HELPING,
        },
    ),
    "hammer_curl": movement(
        "Hammer curl", "Hammercurls", "Uginanie młotkowe", "Hammer_Curls",
        """Alternate_Hammer_Curl Cable_Hammer_Curls_-_Rope_Attachment Cross_Body_Hammer_Curl
        Incline_Hammer_Curls Preacher_Hammer_Dumbbell_Curl""",
        checked={
            "biceps": MAIN,
            "forearms": HELPING,
        },
    ),
    "triceps_pushdown": movement(
        "Triceps pushdown", "Trizepsdrücken", "Prostowanie ramion na wyciągu",
        "Triceps_Pushdown",
        """Reverse_Grip_Triceps_Pushdown Triceps_Pushdown_-_Rope_Attachment
        Triceps_Pushdown_-_V-Bar_Attachment""",
        checked={
            "triceps": MAIN,
        },
    ),
    "overhead_triceps_extension": movement(
        "Overhead triceps extension", "Trizepsstrecken über Kopf", "Prostowanie ramion nad głową",
        "Triceps_Overhead_Extension_with_Rope",
        """Cable_Rope_Overhead_Triceps_Extension Kettlebell_Overhead_Triceps_Extension
        Sled_Overhead_Triceps_Extension Speed_Band_Overhead_Triceps
        Standing_Overhead_Barbell_Triceps_Extension""",
        checked={
            "triceps": MAIN,
        },
    ),
    "wrist_curl": movement(
        "Wrist curl", "Unterarmcurls", "Uginanie nadgarstków", "Seated_Palm-Up_Barbell_Wrist_Curl",
        """Cable_Wrist_Curl Palms-Up_Barbell_Wrist_Curl_Over_A_Bench
        Palms-Up_Dumbbell_Wrist_Curl_Over_A_Bench Seated_Dumbbell_Palms-Up_Wrist_Curl
        Seated_One-Arm_Dumbbell_Palms-Up_Wrist_Curl
        Seated_Two-Arm_Palms-Up_Low-Pulley_Wrist_Curl
        Standing_Palms-Up_Barbell_Behind_The_Back_Wrist_Curl""",
        checked={
            "forearms": MAIN,
        },
    ),
    # Belly
    "crunch": movement(
        "Crunch", "Crunches", "Brzuszki", "Crunches",
        """Ab_Crunch_Machine Cable_Crunch Cable_Seated_Crunch Crunch_-_Hands_Overhead
        Crunch_-_Legs_On_Exercise_Ball Decline_Crunch Exercise_Ball_Crunch Rope_Crunch
        Standing_Rope_Crunch Tuck_Crunch Weighted_Crunches""",
        checked={
            "abs": MAIN,
            "side_abs": HELPING,
        },
    ),
    # Not `checked`: the only study found shows less work for the abs than a curl-up
    # (docs/RESEARCH.md).
    "leg_raise": movement(
        "Leg raise", "Beinheben", "Unoszenie nóg", "Flat_Bench_Lying_Leg_Raise",
        "Hanging_Leg_Raise",
    ),
    "plank": movement(
        "Plank", "Plank", "Deska", "Plank",
        checked={
            "abs": MAIN,
            "side_abs": HELPING,
            "front_thighs": LIGHT,
        },
    ),
}
