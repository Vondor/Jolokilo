# Roadmap

| Milestone | Goal | Stage | Status |
|---|---|---|---|
| M0 | Project setup: rules, docs, CI, repository settings | Alpha | in progress |
| M1 | Product description approved, open questions answered, two sample pictures | Alpha | in progress |
| M2 | Train: plan, train, log and rest with the app in the gym; save everything as a file | Alpha | all steps done; some screens wait for the maintainer's judgement |
| M3 | Safe: automatic backup, restore, bin | Alpha | in progress |
| M4 | Muscles: how well plans and training cover them; pictures of the basic movements | Alpha | in progress |
| M5 | Progress: charts, trends, body data | Alpha | in progress |
| M6 | Any AI, only if the user turns it on | Alpha | in progress |

The steps and criteria of M2 to M9 are in [`BUILD_PLAN.md`](BUILD_PLAN.md).

## M0: project setup

- M0.1 Rules and docs filled from the template (`AGENTS.md`, `docs/`). Status: done. PR: #1

- M0.2 CI runs the product's formatter, linter and tests; the first source file also brings `LICENSES/GPL-3.0-or-later.txt` (REUSE rejects an unused licence text). Status: done with M2.1. PR: #27

- M0.3 Repository settings, labels and the `Protect main` ruleset applied (maintainer). Status: open. PR: -

## M1: what we build

- M1.1 Product description ([`SCOPE.md`](SCOPE.md)) approved by the maintainer. Status: open. PR: #1 (draft), #3

- M1.2 Open questions Q-001 to Q-008 answered. Status: open. PR: -

- M1.3 Pictures of two sample exercises (bench press and squat) in the pictogram style. Status: drawn, waits for approval. PR: -

- M1.4 Prototype pictures of every screen, showing all features, approved by the maintainer before any code (D-013). Status: done, 56 pictures approved on 2026-12-29; details may still change. PR: #11

## M2: train

- M2.1 App skeleton, CI, first test on an emulator. Status: done. PR: #27

- M2.2 Database, migrations, copy before each one. Status: done. PR: #30

- M2.3 Theme, shared parts, four tabs, languages, settings page. Status: done. PR: #29

- M2.4 Body picture and movement pictures as reusable parts. Status: done. PR: #28

- M2.5 Exercise list as data, with muscles and three languages. Status: done. PR: #31

- M2.6 Pick, add and explain exercises. Status: done. PR: #35

- M2.7 Folders, plan list, archive, plan menu. Status: done; the screens N1 to N8 wait for the maintainer's judgement. PR: #33

- M2.8 Make, show and change a plan; starter plans. Status: done. PR: #38

- M2.9 Workout rules without screens ([`WORKOUT_RULES.md`](WORKOUT_RULES.md)). Status: done. PR: #32

- M2.10 Workout screens. Status: done; the screens N9 to N14 wait for the maintainer's judgement. PR: #39

- M2.11 Rest timer and notification. Status: done; the screens N15 and N16 wait for the maintainer's judgement. PR: #42

- M2.12 First start, home, cardio, past workouts. Status: done; the screens N17 to N20 wait for the maintainer's judgement. PR: #41

- M2.13 Save everything as a file. Status: done. PR: #34

- M2.14 Test build for a phone, tester round 1 ([`TEST_BUILD.md`](TEST_BUILD.md)). Status: done; tester round 1 is done, its findings are fixed in #44. PR: #43

- M2.15a Goals per set (D-059): storage and model, see [`BUILD_PLAN.md`](BUILD_PLAN.md#m215-goals-per-set). Status: done; the maintainer agreed to the new data layout on 2026-12-31. PR: #116

- M2.15b Goals per set on the plan page. Status: done; the page waits for the maintainer's judgement. PR: #122

- M2.15c Goals per set in the workout, and its rules. Status: done; the pages wait for the maintainer's judgement. PR: #123

## M3: safe

- M3.1 The bin. Status: done; "Removed sets", the question before emptying and "Move to the bin" of an own exercise have no approved picture and wait for the maintainer's judgement. PR: #47

- M3.2a Backup file: make, check, keep ten, restore. Status: done. PR: #56

- M3.2b A folder on the phone as a place for backups. Status: done. PR: #53

- M3.2c Pages for backup and restore. Status: done; most states have no approved picture and wait for the maintainer's judgement. PR: #76

- M3.3 A password for the backup. Status: done; the states without an approved picture wait for the maintainer's judgement. PR: #143

- M3.4a Nextcloud, part 1: the connection (D-064). Status: done. PR: #145

- M3.4b Nextcloud, part 2. Status: both halves in review: the backup can go there and the app password is kept (D-065), PR: #147; pages, internet permission and privacy page (D-066), PR: #PRNR. The maintainer still has to see the privacy page and answer Q-014

- M3.6 "No backup for a week" on the first page and under "More". Status: done. PR: #100

## M4: muscles

- M4.1 Counting rules for muscles ([`MUSCLE_RULES.md`](MUSCLE_RULES.md)). Status: done. PR: #54

- M4.2 Planned balance of the current folder. Status: done. PR: #68

- M4.3 Really trained, one muscle, limits. Status: done. PR: #81

- M4.4 Muscles of the 30 basic movements, checked against studies ([`RESEARCH.md`](RESEARCH.md)). Status: done. PR: #63

- M4.5 Movement pictures, first batch. Status: done. PR: #62

- M4.6 Movement pictures, second batch. Status: done. PR: #72

- M4.7 Movement pictures, third batch. Status: done. PR: #78

- Movement pictures for variations of the basic movements (D-043), first batch: 80 more exercises. Status: done. PR: #95, #103

- M4.8 A drawing for each of the 741 exercises, the common ones in a gym first, after M2.15 (the maintainer's decision, 2026-12-30). Exercises with the same movement may share a drawing if it is wrong for neither. Status: open

## M5: progress

- M5.1 Trend rules and test result. Status: done. PR: #69

- M5.2 True-timeline chart, exercise overview and detail. Status: done; some states have no approved picture and wait for the maintainer's judgement. PR: #82

- M5.3 Body data. Status: done. PR: #67, #101

- M5.5 "Getting weaker", reasons, pain. Status: done; some states have no approved picture and wait for the maintainer's judgement. PR: #136

- M5.6 "Maybe too much", muscles of a plan over time. Status: done; the lighter week and the muscles over time have no approved picture and wait for the maintainer's judgement. PR: #138

## M6: any AI

- M6.1 AI switches, questions, hidden while off. Status: done. PR: #85

## M7: ready for other people

- M7.0 Google Play's internal test, filled by itself after every merge that changes the app ([`GOOGLE_PLAY.md`](GOOGLE_PLAY.md)). Status: done. PR: #91

- M7.4a Before the first tester from outside: other testers get only versions the maintainer releases by hand; the automatic uploads stay in the internal test (D-058). Status: open

<!-- One line per step with a blank line between items, so parallel steps setting their own status never touch neighbouring lines. -->
