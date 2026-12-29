# Roadmap

| Milestone | Goal | Stage | Status |
|---|---|---|---|
| M0 | Project setup: rules, docs, CI, repository settings | Alpha | in progress |
| M1 | Product description approved, open questions answered, two sample pictures | Alpha | in progress |
| M2 | Train: plan, train, log and rest with the app in the gym; save everything as a file | Alpha | in progress |
| M3 | Safe: automatic backup, restore, bin | Alpha | in progress |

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

- M2.1 App skeleton, CI, first test on an emulator. Status: in review. PR: #27

- M2.2 Database, migrations, copy before each one. Status: in review. PR: #30

- M2.3 Theme, shared parts, four tabs, languages, settings page. Status: in review. PR: #29

- M2.4 Body picture and movement pictures as reusable parts. Status: in review. PR: #28

- M2.5 Exercise list as data, with muscles and three languages. Status: in review. PR: #31

- M2.6 Pick, add and explain exercises. Status: in review. PR: #35

- M2.7 Folders, plan list, archive, plan menu. Status: in review; the screens N1 to N8 wait for the maintainer's judgement. PR: #33

- M2.8 Make, show and change a plan; starter plans. Status: in review. PR: #38

- M2.9 Workout rules without screens ([`WORKOUT_RULES.md`](WORKOUT_RULES.md)). Status: in review. PR: #32

- M2.10 Workout screens. Status: in review; the screens N9 to N14 wait for the maintainer's judgement. PR: #39

- M2.11 Rest timer and notification. Status: in review; the screens N15 and N16 wait for the maintainer's judgement. PR: #42

- M2.12 First start, home, cardio, past workouts. Status: in review; the screens N17 to N20 wait for the maintainer's judgement. PR: #41

- M2.13 Save everything as a file. Status: done. PR: #34

- M2.14 Test build for a phone, tester round 1 ([`TEST_BUILD.md`](TEST_BUILD.md)). Status: in review; tester round 1 is done, its findings are fixed in #44. PR: #43

## M3: safe

- M3.1 The bin. Status: done; "Removed sets", the question before emptying and "Move to the bin" of an own exercise have no approved picture and wait for the maintainer's judgement. PR: #47

- M3.2a Backup file: make, check, keep ten, restore. Status: open

- M3.2b A folder on the phone as a place for backups. Status: open

- M3.2c Pages for backup and restore. Status: open

- M4.1 Counting rules for muscles (runs beside M3). Status: open

<!-- One line per step with a blank line between items, so parallel steps setting their own status never touch neighbouring lines. -->
