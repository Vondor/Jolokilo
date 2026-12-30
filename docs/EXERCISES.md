# Exercise list

741 exercises: the 30 basic movements with our own names, and the other strength exercises of [free-exercise-db](https://github.com/yuhonas/free-exercise-db) (version and licence: [`THIRD_PARTY.md`](THIRD_PARTY.md)). The source gives names, equipment and muscles. **Most of its muscles have not been compared with studies**, and every exercise carries that mark.

## How it is made

| File | Holds |
|---|---|
| `tools/exercises/source.json` | The entries of the source without stretching (121) and cardio (35), and without instruction texts and pictures; otherwise unchanged |
| `tools/exercises/rules.py` | The rules below |
| `tools/exercises/basics.py` | The basic movements: names, the source entry each comes from, checked muscles, variations |
| `assets/exercises/exercises.json` | The result, which the app ships |

After a change to the rules or the basic movements: `python3 tools/convert_exercises.py`. For a newer source, put its commit and the SHA-256 of `dist/exercises.json` into `SOURCE`, then add `--take <file>`. The script refuses anything it does not know, and it refuses to drop a key or to change what is logged for one.

Plyometrics (63, such as box jumps) are in the list, since only stretching and cardio were to be left out.

## One entry

- **Key:** permanent, the id in the database. Ours for the basic movements, otherwise made from the id of the source.
- **Names:** the basic movements in English, German and Polish. **All others are in English only**; `isNamedIn` tells a screen so.
- **Kind** (what is logged): the source does not say it. Barbell, dumbbell, cable, machine, kettlebell, curl bar and medicine ball: kilos and repetitions. Body only, bands and exercise ball: repetitions. Exercises where one only holds: seconds. "Other" equipment: kilos and repetitions, apart from a list of those that move only the body, sorted by hand and compared with the source's descriptions. Loaded carries are logged in seconds, without the weight.
- **Equipment:** `barbell`, `dumbbell`, `cable`, `machine`, `kettlebell`, `ez_bar`, `medicine_ball`, `bodyweight`, `bands`, `exercise_ball`, `foam_roll` (none at the moment) or `other`.
- **Check state:** *checked* (compared with studies in [`RESEARCH.md`](RESEARCH.md)): 30 of the 31 entries for the basic movements, all but the leg raise. *Guess*: their 179 variations, which take over their muscles. *Not checked yet*: all others.

## How muscles are converted

The source's primary muscle becomes a main muscle, its secondary muscles become helping ones. It has no third level, so "light" exists only where we checked. If two of its muscles are the same area here, the stronger role counts.

| Source | Our area |
|---|---|
| chest, biceps, triceps, forearms, lats, lower back, glutes, calves | the same |
| quadriceps, hamstrings, adductors | front, back, inner thighs |
| middle back, traps | upper back |
| neck, abductors | neck, outer hips. The body picture does not have them: **stored, but not counted** |
| shoulders | front, side or rear, see below |
| abdominals | abs or side abs, see below |

**Shoulders.** The source has one area, the picture three. The first line that fits decides:

1. Shoulders are the primary muscle and the name says rear, reverse fly, back fly, face pull, pull apart or bent-over low-pulley: rear.
2. The same, and the name says lateral or scaption, or any upright row: side.
3. The same, and the name says front: front.
4. The source calls the exercise a pull: rear. Otherwise: front.

**Abdominals.** They are the primary muscle and the name says oblique, side bend, side bridge, side jackknife, twist, wood chop, windmill, heel toucher or 180: side abs. Otherwise: abs.

These rules sort by name and direction. They are not findings. The rotator cuff, for example, has no area on the picture, so exercises for it end up under front or rear shoulders.

## The basic movements

All but the leg raise were compared with studies; how, and what the studies do not show, is in [`RESEARCH.md`](RESEARCH.md#which-muscles-an-exercise-trains).

| Key | English | German | Polish | From the source entry | Main | Helping | Light | Variations |
|---|---|---|---|---|---|---|---|---|
| `squat` | Squat | Kniebeuge | Przysiad | Barbell Squat | front thighs, glutes, inner thighs | lower back | back thighs | 22 |
| `leg_press` | Leg press | Beinpresse | Wyciskanie na suwnicy | Leg Press | front thighs, glutes | inner thighs | back thighs, calves | 2 |
| `lunge` | Lunge | Ausfallschritt | Wykroki | Dumbbell Lunges | front thighs, glutes | - | back thighs, inner thighs, lower back | 4 |
| `deadlift` | Deadlift | Kreuzheben | Martwy ciąg | Barbell Deadlift | back thighs, front thighs, glutes | lower back, upper back | calves, forearms, inner thighs, lats | 5 |
| `romanian_deadlift` | Romanian deadlift | Rumänisches Kreuzheben | Rumuński martwy ciąg | Romanian Deadlift | back thighs | glutes, lower back | forearms | 1 |
| `hip_thrust` | Hip thrust | Hip Thrust | Hip thrust | Barbell Hip Thrust | glutes | - | back thighs, front thighs | 0 |
| `leg_curl` | Leg curl | Beinbeuger | Uginanie nóg | Lying Leg Curls | back thighs | - | inner thighs | 2 |
| `leg_extension` | Leg extension | Beinstrecker | Prostowanie nóg | Leg Extensions | front thighs | - | - | 1 |
| `calf_raise` | Calf raise | Wadenheben | Wspięcia na palce | Standing Calf Raises | calves | - | - | 10 |
| `bench_press` | Bench press | Bankdrücken | Wyciskanie na ławce | Barbell Bench Press - Medium Grip | chest | front shoulders, triceps | - | 10 |
| `incline_press` | Incline press | Schrägbankdrücken | Wyciskanie na skosie | Barbell Incline Bench Press - Medium Grip | chest | front shoulders, triceps | - | 6 |
| `dips` | Dips | Dips | Dipy | Dips - Chest Version | chest, triceps | front shoulders | - | 4 |
| `fly` | Fly | Fliegende | Rozpiętki | Dumbbell Flyes | chest | front shoulders | biceps | 6 |
| `pull_up` | Pull-up | Klimmzüge | Podciąganie na drążku | Pullups | lats | biceps, rear shoulders, upper back | forearms, lower back | 4 |
| `lat_pulldown` | Lat pulldown | Latzug | Ściąganie drążka | Wide-Grip Lat Pulldown | lats | biceps, rear shoulders, upper back | forearms, side shoulders | 6 |
| `row` | Row | Rudern | Wiosłowanie | Bent Over Barbell Row | lats, upper back | biceps, lower back, rear shoulders, side shoulders | forearms | 15 |
| `back_extension` | Back extension | Rückenstrecker | Prostowanie grzbietu | Hyperextensions (Back Extensions) | back thighs, lower back | glutes | - | 2 |
| `shrug` | Shrug | Shrugs | Szrugsy | Barbell Shrug | upper back | - | forearms | 6 |
| `pullover` | Pullover | Überzüge | Przenoszenie hantla za głowę | Straight-Arm Dumbbell Pullover | chest | triceps | front shoulders, lats, rear shoulders | 3 |
| `overhead_press` | Overhead press | Schulterdrücken | Wyciskanie nad głowę | Standing Military Press | front shoulders, side shoulders | triceps | chest, rear shoulders, upper back | 12 |
| `side_raise` | Side raise | Seitheben | Wznosy bokiem | Side Lateral Raise | side shoulders | front shoulders, rear shoulders | - | 4 |
| `reverse_fly` | Reverse fly | Reverse Fly | Odwrotne rozpiętki | Reverse Flyes | rear shoulders, side shoulders | upper back | - | 5 |
| `upright_row` | Upright row | Aufrechtes Rudern | Podciąganie sztangi wzdłuż tułowia | Upright Barbell Row | side shoulders | front shoulders, rear shoulders, upper back | biceps | 6 |
| `biceps_curl` | Biceps curl | Bizepscurls | Uginanie na biceps | Dumbbell Bicep Curl | biceps | forearms | - | 12 |
| `hammer_curl` | Hammer curl | Hammercurls | Uginanie młotkowe | Hammer Curls | biceps | forearms | - | 5 |
| `triceps_pushdown` | Triceps pushdown | Trizepsdrücken | Prostowanie ramion na wyciągu | Triceps Pushdown | triceps | - | - | 3 |
| `overhead_triceps_extension` | Overhead triceps extension | Trizepsstrecken über Kopf | Prostowanie ramion nad głową | Triceps Overhead Extension with Rope | triceps | - | - | 5 |
| `wrist_curl` | Wrist curl | Unterarmcurls | Uginanie nadgarstków | Seated Palm-Up Barbell Wrist Curl | forearms | - | - | 7 |
| `crunch` | Crunch | Crunches | Brzuszki | Crunches | abs | side abs | - | 11 |
| `leg_raise` | Leg raise | Beinheben | Unoszenie nóg | Flat Bench Lying Leg Raise | abs | - | - | 1 |
| `plank` | Plank | Plank | Deska | Plank | abs | side abs | front thighs | 0 |

**Variations** are entries whose name leaves no doubt that they are the same movement with other equipment, grip or bench. Doubtful ones are left out (close-grip bench press, sumo deadlift, chin-up, butterfly, lunges with a jump). Once a movement is checked, its variations take over its muscles as a guess; until then they keep their own entry. Two rows with the chest on a bench leave out the lower back (`without` in `basics.py`).

## How the search finds them

`lib/domain/exercises/exercise_search.dart` looks at the names in all languages, at the names of the basic movement a variation belongs to, at equipment and main muscles, and at `search_words.dart`: a list of our own with other words people type, in German, Polish and English, because most names exist only in English. Capitals, accents, "ue" for "ü", endings, hyphens and joined words ("Kurzhantelrudern") make no difference. Typing mistakes (one from 4 letters, two from 8) only count if nothing else is found. A word that is missing is one line in `search_words.dart`; a test refuses a line that belongs to no name. If only a general word is typed ("chest", "Brust", "wyciskanie"), the exercises most people mean come first: `firstForGeneralWords` in the same file, our own choice.

## What the source is missing

The basic movements and their variations follow studies (M4.4). These gaps are left:

- **Side abs:** no basic movement trains them as its main muscle, so the starter plans use the Russian twist for them (M2.8). Crunch and plank help. The source has a single belly area; 22 other exercises get side abs by their name, for example Oblique Crunches and Side Bridge.
- **Hip flexors:** neither the source nor the body picture has them, though leg raises probably train them most.
- **Everything else** in the list, 531 exercises, still counts calves, back thighs and shoulders as the source says. For the basic movements that was often too much: calves were a helping muscle of five leg exercises, and only for the leg press a study was found, an unclear one.

## Updates of the app

At the start the app compares the version of its list with the one it stored last. Only if they differ, it adds new exercises and corrects equipment, check state and muscles, all at once or not at all. The user's own exercises, plans and workouts stay as they are; a past workout keeps its copy of the muscles. An exercise that is no longer in the list stays in the database.
