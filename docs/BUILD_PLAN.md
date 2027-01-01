# Build plan

Made by: Claude (claude-opus-5-6), planning agent, 2026-12-29. What is built: [`SCOPE.md`](SCOPE.md). Order: D-022. Screen numbers (1.1 to 8.4) are those of the 56 approved prototype pictures.

Separate agents build and test. The first milestone is planned in detail; each later one is detailed when it starts, from what the earlier ones taught.

## 1. Milestones

| Milestone | Goal | Steps |
|---|---|---|
| M2 Train | Plan, train, log and rest with the app in the gym; save everything as a file; a goal for each set | 17 |
| M3 Safe | Automatic backup, restore, bin | 9 |
| M4 Muscles | Planned and really trained muscles; the 30 basic movements with pictures; later a drawing for every exercise | 8 |
| M5 Progress | Charts, body data, progress check | 6 |
| M6 Ask an AI | Hand over question and data, paste the answer | 3 |
| M7 First release | Google Play and GitHub | 5 |
| M8 Experts and watches | AI program over the home network, Pebble, Bangle.js | 5 |
| M9 Calorie app link | Exchange with the calorie app, once that app exists | 2 |

55 steps in total. M0 and M1 are the setup and product description already in [`ROADMAP.md`](ROADMAP.md). All milestones are Alpha work until the maintainer moves the stage. M8 may be built while the closed store test of M7 is waiting; the store release itself does not wait for it.

## 2. Rules for every step

1. **One step, one pull request, one agent's context.** A step that grows beyond that is split, and this file is updated.
2. **Screens stay easy to change.** Colours, sizes and text styles live only in the theme; texts only in the language files; calculations and rules only in `lib/domain/`, never in a screen. A screen is built from the shared parts. Moving or renaming something on a screen must not touch the database or the rules.
3. **The approved picture is the target.** The coder attaches screenshots in the size of the picture (390 × 844), light and dark, made from synthetic data. A deliberate difference is named in the pull request.
4. **Dark mode from the start, on every screen (D-023).** Each step builds and tests its screens in light and dark together; a screen that works in only one of them is not done. The pictures show four dark examples (8.1 to 8.4); every other screen follows from the same theme colours. This also covers the body and movement pictures, charts, dialogs, notifications and the start screen Android shows while the app opens. No colour is written directly into a screen; CI checks that.
5. **A screen or state without an approved picture** waits for one (D-013); section 9 lists them.
6. **Every text exists in German, English and Polish** from the first commit; the CI fails on a missing one.
7. **Definition of done:** `AGENTS.md` §7.10. Nothing unfinished is visible: a row in "More" or "Settings" appears only when its function works. One exception: in the test builds the tabs Muscles and Progress stay and say "still being built", so that the bar at the bottom keeps its places until M4 and M5 fill them (D-038).
8. **Testers are never the coder** and check only against the criteria. A failed criterion goes back; a new wish becomes an issue.
9. **Later Apple version:** everything that needs Android itself sits in `android/` behind a small Dart interface in `lib/platform/`. No Android type leaks into a screen or rule.

## 3. All steps

**Tier and effort:** strong for stored data, wrong-number risks, encryption and untrusted input; standard for screens over tested logic. Effort is high unless stated.

**Gate** letters: **D** new dependency, **C** code or data from another project, **M** data-format change, **S** credentials, cryptography or outside connection, **R** release, signing or publishing. "-" means none. A step with a gate waits for the maintainer's consent to that gate, given once for a listed set of packages or before the step starts.

| Step | What | Screens | Needs | Tier, reason | Gate |
|---|---|---|---|---|---|
| **M2.1** | App skeleton, CI, first test on an emulator | - | - | standard | D |
| **M2.2** | Database, migrations, copy before each one | - | M2.1 | strong, data layout | D, M |
| **M2.3** | Theme, shared parts, four tabs, languages, settings page | 7.1 (frame), 7.2 (frame), 7.3, dark theme | M2.1 | standard | D |
| **M2.4** | Body picture and movement pictures as reusable parts | - (used in 1.1, 1.5, 1.10, 2.1, 2.6, 2.7, 3.x) | M2.1 | standard | - |
| **M2.5** | Exercise list as data, with muscles and three languages | - | M2.2 | strong, muscle values reach every count | C |
| **M2.6** | Pick, add and explain exercises | 1.9, 1.10, 2.6 | M2.3, M2.4, M2.5 | standard | - |
| **M2.7** | Folders, plan list, archive, plan menu | 1.4, 1.6 | M2.2, M2.3 | standard | - |
| **M2.8** | Make, show and change a plan; starter plans | 1.2, 1.5, 1.7, 1.8 | M2.6, M2.7 | standard | - |
| **M2.9** | Workout rules without screens | - | M2.2 | strong, the training record | - |
| **M2.10** | Workout screens | 2.1, 2.2, 2.5, 2.7, 8.2 | M2.4, M2.6, M2.9 | standard | - |
| **M2.11** | Rest timer and notification | 2.3, 2.4 | M2.10 | strong, must work with the screen off | D |
| **M2.12** | First start, home, cardio, past workouts | 1.1, 1.3, 2.8, 8.1 | M2.7, M2.10 | standard | - |
| **M2.13** | Save everything as a file | 6.7 | M2.2, M2.3 | standard | - |
| **M2.14** | Test build for a phone, tester round 1 | - | all of M2 | standard | S, R |
| **M2.15a** | Goals per set (D-059): storage and model, nothing to see yet | - | M2.8, M2.9, M2.13, M3.2a | strong, data layout | M |
| **M2.15b** | Goals per set on the plan page | needs a picture | M2.15c, M5.4 | standard | - |
| **M2.15c** | Goals per set in the workout: goal, today and last time for each set; the rules | needs a picture | M2.15a | strong, the training record | - |
| **M3.1** | The bin | 6.6 | M2 | strong, deletes data for good | - |
| **M3.2a** | Backup file: make it, check it, keep the last ten, restore it | - | M3.1 | strong, all the user's data | - |
| **M3.2b** | A folder on the phone as a place for backups | - | M2 | strong, Android's file access | - |
| **M3.2c** | Pages: choose the place, backup after each workout, restore | 6.1, 6.2, 6.4 | M3.2a, M3.2b | strong | - |
| **M3.3** | Backup password | 6.3 | M3.2c | strong, encryption | D, S |
| **M3.4a** | Nextcloud, part 1: the connection, signing in and out, the folder there (D-064); nothing to see yet, and the app still can't go online | - | M3.2b | strong, credentials | S |
| **M3.4b** | Nextcloud, part 2, in two halves. First the backup itself: it goes to the folder or to the Nextcloud, the app password lies in the phone's secret storage (D-065). Then pages, internet permission, privacy page, and a folder of the user's around the one of the app (D-066) | 6.1, 6.2 (adds a place) | M3.2c, M3.4a | strong, credentials | D, S |
| **M3.5** | Google Drive | 6.1, 6.2 (adds a place) | M3.2c | strong, sign-in | D, S |
| **M3.6** | "No backup for a week", backup line on the home screen | 6.5 | M3.2c | standard, medium | - |
| **M4.1** | Counting rules for muscles | - | M2 | strong, wrong-number risk | - |
| **M4.2** | Planned balance of the current folder | 3.1, 3.2, 8.3 | M4.1 | standard | - |
| **M4.3** | Really trained, one muscle, limits | 3.3, 3.4, 3.5 | M4.1 | standard | - |
| **M4.4** | Muscles of the 30 basic movements, checked against studies | (data in 2.6) | M2.5 | strong, sources | - |
| **M4.5** to **M4.7** | Movement pictures, three batches | (pictures in 2.1, 2.5, 2.6) | M2.4, M4.4 | standard | - |
| **M4.8** | A drawing for each of the 741 exercises, in batches | - | M2.15 | standard | - |
| **M5.1** | Trend rules and test result | - | M2.9 | strong, extra high: statistics that name a person's progress | - |
| **M5.2** | True-timeline chart, exercise overview and detail | 4.1, 4.2, 8.4 | M5.1 | standard | - |
| **M5.3** | Body data | 4.7, 4.8 | M5.2 | standard | - |
| **M5.4** | "No change" and the 8-week test | 4.3, 4.4 | M5.2 | standard | - |
| **M5.5** (done) | "Getting weaker", reasons, pain | 4.5, 4.6 | M5.4 | strong, health hints | - |
| **M5.6** (done) | "Maybe too much"; muscles of a plan over time | 3.6 | M4.3, M5.5 | standard | - |
| **M6.1** | AI switches, questions, hidden while off | 5.1, 5.2 | M2 | standard | - |
| **M6.2** | Build the file and hand it to the phone's share panel | 5.3 | M6.1 | strong, what leaves the phone | D, S |
| **M6.3** | Read a pasted answer, yes or no per change | 5.4, 5.5 | M6.2 | strong, untrusted input | - |
| **M7.1** | About, licences, privacy text, studies | 7.1, 7.2, 7.8 (complete) | M3 to M6 | standard | - |
| **M7.2** | Accessibility, large text, language check | all | M7.1 | standard | - |
| **M7.3** | Icon, store texts and pictures, drafts of the store forms | - | M7.1 | standard | - |
| **M7.4** | Signed release build, GitHub download; a release for outside testers that the maintainer starts by hand (D-058) | - | M7.2 | strong, signing | S, R |
| **M7.5** | Closed test, fixes, store release | - | M7.3, M7.4 | standard | R |
| **M8.1** | MCP server inside the app | - | M6.3 | strong, opens a network port | D, S |
| **M8.2** | Screen and safety for the expert connection | 7.4 | M8.1 | strong | S |
| **M8.3** | Shared watch link | 7.5 | M2.11 | strong, logs sets from outside | - |
| **M8.4** | Pebble app | 7.6 | M8.3 | standard | D, S |
| **M8.5** | Bangle.js app | 7.6 | M8.3 | standard | S |
| **M9.1** | Agree what is shared and the file format, together with the calorie app | - | calorie app | strong, planning | M, S |
| **M9.2** | Connect and exchange | 7.7 | M9.1 | standard | S |

## 4. Side by side and conflict map (M2)

| Wave | Steps side by side | Why they don't collide |
|---|---|---|
| 1 | M2.1 | Everything builds on it |
| 2 | M2.2, M2.3, M2.4 | `lib/data` / `lib/app`, `lib/widgets`, `lib/l10n` / `lib/pictures`, `tools` |
| 3 | M2.5, M2.7, M2.9, M2.13 | `assets/exercises` / `lib/features/plans` (list) / `lib/domain/workout` / `lib/features/data`, `lib/platform/files` |
| 4 | M2.6 | Starts as soon as M2.5 is in; steps left over from wave 3 continue |
| 5 | M2.8, M2.10 | `lib/features/plans` (editor) / `lib/features/workout` |
| 6 | M2.11, M2.12 | `lib/platform/rest`, `lib/features/workout/rest` / `lib/features/home`, `cardio`, `history` |
| 7 | M2.14 | Closes the milestone |

**Critical path:** M2.1 → M2.2 → M2.5 → M2.6 → M2.10 → M2.11 (or M2.12) → M2.14, seven steps. To shorten it: M2.6 can start on a hand-made list of ten exercises before M2.5 merges; M2.10 can start on M2.9 alone with a synthetic plan.

| Shared file | Who may change it |
|---|---|
| `pubspec.yaml`, lock file | Only a step with gate D; never two open at once. M2.2 and M2.3 both add packages: M2.2 merges first |
| Database layout, migrations | M2.2 only. M2.2 creates the tables for everything up to M5. A later step that needs a change is alone in that wave |
| Language files | M2.3 creates one marked block per area in each language. A step adds only inside its own block |
| Routes and tabs | M2.3 creates every route with an empty page per area; a step fills only its own page file |
| Theme, shared parts | M2.3 owns them. Another step may add a part in a new file, not change an existing one without saying so |
| Android manifest, Gradle files | M2.1, then M2.11, then M2.14. M2.13 needs no manifest entry |
| `.github/workflows/` | M2.1, then M2.14 |
| `DECISIONS.md`, `ROADMAP.md` | Own reserved row and own item only. M2.1 writes the rows |

**From M3 on: small pull requests side by side.** Steps that touch different files are open at the same time; steps that touch the same files follow each other. Each one is tested and merged as soon as it is green, without waiting for the others.

| Wave | Side by side | Why they don't collide |
|---|---|---|
| 8 | M3.2a, M3.2b, M4.1, small fixes of the bin | `lib/data/backup` / `lib/platform/backup`, Android code / `lib/domain/muscles` / `lib/data/bin`, `lib/features/bin` |
| 9 | M3.2c, M4.2, M5.1, M4.4 | `lib/features/backup` / `lib/features/muscles` / `lib/domain/progress` / `assets/exercises`, `docs/RESEARCH.md` |

A step writes its decision into its own reserved row. Git sees two changed lines next to each other as a conflict, so steps that are open together get rows that are not neighbours, and the items in `ROADMAP.md` have an empty line between them.

**Later milestones.** M3: M3.3, M3.4 and M3.5 follow M3.2c; M3.6 can run beside any of them. M4: M4.2 and M4.3 side by side; M4.4 beside M4.1; the picture batches beside everything. M5: M5.1 → M5.2, then M5.3 beside M5.4; M5.5 and M5.6 in line. M6 in line. M7.3 beside M7.2. M8: M8.1, M8.2 beside M8.3 to M8.5. M5.1 and M6.1 need nothing from M4 and may start early.

## 5. Tester rounds

| Round | When | What |
|---|---|---|
| Per step | before every merge | The step's own criteria, on the real build or test run |
| 1 | M2.14 | Three whole workouts from an empty app: make a plan, train, rest, stop halfway, finish, change the plan, save as a file. All three languages, light and dark |
| 2 | end of M3 | Kill the app and the phone at every bad moment; restore every kind of backup on a second phone or emulator, with and without password; update from the M2 build with data |
| 3 | end of M4 | Recount the body picture by hand for one plan folder and one week |
| 4 | end of M5 | Synthetic histories: rising, flat, falling, too short, with gaps, with a break |
| 5 | end of M6 | Broken, hostile and oversized answers; what the file contains for every switch setting |
| 6 | before M7.4 | All of `SCOPE.md` for the release, screen reader, largest text, 1,000 workouts; then the maintainer's own test |
| 7 | end of M8 | The connection with a real AI program; both watches |

## 6. The first milestone in detail

"Test" means an automatic test unless a phone or emulator is named. Test data is synthetic.

### M2.1 App skeleton and CI

Files: `pubspec.yaml`, `lib/main.dart`, `android/`, `.github/workflows/`, `LICENSES/`, `REUSE.toml`, `docs/`.

- [ ] Flutter 3.50.4 (stable, 2026-12-21), pinned in CI and README; package versions pinned exactly and listed in `THIRD_PARTY.md`.
- [ ] Android 7.0 (API 24) is the lowest version, API 36 the target. The application id is the one the maintainer chose.
- [ ] The finished app asks only for the **listed permissions** (checked in CI on the built release manifest) and has no analytics. Since M3.4b the internet is one of them, only for the user's own Nextcloud (D-066); a test fails if any other part of the code opens a connection.
- [ ] Android's own backup is off, including phone-to-phone transfer (D-018).
- [ ] CI runs format, analysis with warnings as errors, tests, REUSE, and builds an APK; an emulator run starts the app and closes it again. The existing job names stay.
- [ ] Every direct and indirect package licence is compared with the allowlist by a small script; an unknown one fails the build.
- [ ] `AGENTS.md` §7.9 and the README name the exact commands. `ARCHITECTURE.md` no longer says that code waits for the pictures.
- [ ] Reserved rows for the numbers of this milestone are in `DECISIONS.md`; the M2 steps are in `ROADMAP.md`.

### M2.2 Database, migrations and the copy before each one

Files: `lib/data/`. Layout: section 7.

- [ ] All tables of section 7 exist in version 1; foreign keys are on; `docs/DATA_FORMAT.md` describes every table and unit.
- [ ] Weights are whole grams, times whole seconds, distances whole metres. A test proves 82.5 kg, 1.25 kg and 0.5 kg come back unchanged.
- [ ] Every write that belongs together is one transaction. After a killed process in the middle of a write, the database opens and holds either all or nothing of it.
- [ ] Before a migration the app closes the database, copies the file, opens the copy and checks it. If the copy fails, for example because the phone is full, **no migration runs** and the old file is untouched.
- [ ] If a migration fails, the old file is put back and the app says what happened and what to do.
- [ ] The last three copies are kept. A newer database opened by an older app is refused with a plain message, never changed.
- [ ] A made-up version 2 in the tests shows the whole path: copy, migrate, fail, put back.
- [ ] Two parts of the app writing at the same time (screen and notification) lose nothing; tested with two connections.

### M2.3 Theme, shared parts, tabs, languages, settings

Files: `lib/app/`, `lib/widgets/`, `lib/l10n/`, `lib/features/settings/`, `lib/features/more/`, `assets/fonts/`.

- [ ] Light and dark colours match the pictures; every colour is defined once, and a check in CI fails when a colour appears outside the theme (the drawing data of the pictures excepted). Text contrast is at least 4.5 to 1 in both, measured in a test.
- [ ] Every shared part and every page is tested in light and dark by one common helper, which later steps use for their screens. Switching the look, or the phone switching by itself, changes an open screen at once.
- [ ] The shared parts of the pictures exist once each: header, tab bar, list row, box, buttons, switch, chips, segmented choice, number with plus and minus, text field, icons. One gallery page in the test folder shows all of them.
- [ ] The number part repeats while held, can also be typed into, accepts a comma and a point, and never goes below zero.
- [ ] 7.3: same as the phone, Deutsch, English, Polski; the change is seen at once and survives a restart. Numbers and dates follow the language; Polish plural forms are right for 1, 2 and 5.
- [ ] 7.2: "Look" offers same as the phone, light and dark. Rows whose function does not exist yet are not shown.
- [ ] At the largest system text size nothing is cut off or unreachable. Every button is at least 48 × 48 and has a spoken name.

### M2.4 Body picture and movement pictures

Files: `lib/pictures/`, `tools/`, data generated from the project's own drawings.

- [ ] The body picture shows front and back with all 17 muscle areas: upper back, front, side and rear shoulders, chest, biceps, triceps, forearms, abs, side abs, lats, lower back, glutes, front, back and inner thighs, calves.
- [ ] It draws both keys of the pictures: main, helping, light; and not trained, a little, enough, a lot. Dashed and striped areas exist too, so colour is not the only sign.
- [ ] A tap returns the right muscle, tested for all 17 on both sides of the body. The screen reader gets a sentence with the muscles by name.
- [ ] Bench press and squat show their two steps on a light card in both themes. An exercise without a picture shows its muscles instead, never an empty box.
- [ ] The converter is in `tools/`, with its input, so a changed drawing can be converted again. The result looks like the approved picture.

### M2.5 Exercise list

Files: `assets/exercises/`, `lib/data/exercises/`, `tools/`, `docs/EXERCISES.md`.

- [ ] Strength exercises come from a fixed version of [free-exercise-db](https://github.com/yuhonas/free-exercise-db) (Unlicense): names, equipment and muscles only, **no pictures and no instruction texts**. Stretching and cardio entries are left out. Origin and version are in `THIRD_PARTY.md`.
- [ ] Every exercise has a permanent key that never changes, a kind (kilos and repetitions, repetitions, seconds), and a check state: checked, guess, not checked yet.
- [ ] The source knows one area "shoulders" and one "abdominals", but the body picture has three and two; and it names neck and outer hips, which the picture does not have. The conversion rule for each is written down, and every converted entry is marked "not checked yet". A muscle without an area is stored but not counted.
- [ ] The 30 basic movements have names in German, English and Polish; the rest may stay in English and says so.
- [ ] An app update adds and corrects exercises without touching the user's own ones, plans or past workouts; tested with a changed list.

### M2.6 Pick, add and explain exercises

Files: `lib/features/exercises/`.

- [ ] 1.9: search finds names in the app's language and in English, ignores capitals and accents, and shows results while typing with the full list. Filters cover every muscle area, not only the four in the picture.
- [ ] A new user sees the 30 basic movements first.
- [ ] Which muscles are checked is honest and calm (changed by the project coordination, D-029): in the list, only checked exercises have a small mark, and one line above the list says that the others are not checked yet. The page of an exercise explains it for that one.
- [ ] 1.10: tapping a muscle goes main, helping, light, off. Name and at least one main muscle are needed; the message says what is missing. A double name is allowed after a hint.
- [ ] 2.6: pictures, muscles, how sure we are in plain words, and the best and latest result. "My squat so far" links to the chart only once the chart exists.
- [ ] Own exercises can be changed. The kind can't be changed once sets were logged.

### M2.7 Folders, plan list, archive, plan menu

Files: `lib/features/plans/list/`.

- [ ] 1.4: folders can be made, renamed, sorted and deleted; exactly one or no folder is marked "Training now".
- [ ] Holding a plan moves it; the same is possible from the menu, so nobody depends on holding.
- [ ] 1.6: rename, copy, move, archive. "Move to the bin" stands apart, offers "Undo", and leaves past workouts alone.
- [ ] Deleting a folder says how many plans are in it and moves them to the bin together with it.
- [ ] The archive opens, shows plans with the date they were last used, and brings one back unchanged. Tested with a plan from 2019.
- [ ] Until M3.1, deleted plans are only hidden and never erased.

### M2.8 Make, show and change a plan

Files: `lib/features/plans/editor/`, `assets/plans/`.

- [ ] 1.2: the three starter choices create 1, 2 and 3 plans in a folder, in the app's language, and mark it "Training now". Their exercises come from the 30 basic movements, plus one exercise of the full list for the side abs, which no basic movement trains; like the others it stays marked "not checked yet". Together they train **every** muscle area, so the app never calls its own starter plan incomplete.
- [ ] Which exercises and set numbers they hold is recorded with sources or as our own choice (`AGENTS.md` §5).
- [ ] 1.5: the muscles are computed from the exercises, never stored by hand.
- [ ] 1.7: order by dragging and, for the screen reader, by "up" and "down".
- [ ] 1.8: the fields follow the kind of exercise (kilos and repetitions, repetitions, seconds). Removing an exercise can be undone.
- [ ] "Use this weight in all my plans" is **off** until the user turns it on. When on, a higher weight goes into every plan that holds the exercise; a lower one never does; archived plans don't change. The switch names the other plans.
- [ ] An empty plan can be saved but not started, and says why.

### M2.9 Workout rules without screens

Files: `lib/domain/workout/`, `lib/data/workouts/`.

- [ ] Starting a workout copies what section 7 lists. Afterwards changing, archiving or deleting the plan, folder or exercise changes **nothing** in the workout; a test compares every field before and after.
- [ ] Every set is stored before the screen moves on. After the app is killed, the workout continues with the same set, times and rest timer.
- [ ] "Last time" is the newest earlier workout with this exercise, whichever plan it was in, compared set by set without warm-ups.
- [ ] The number on "Same again" follows one written order: 1. today's previous set, if the user changed the weight today; 2. the plan's weight, if the user changed it after last time; 3. the same set last time; 4. the plan; 5. empty, so the user enters numbers. Each case has a test.
- [ ] Warm-ups: a set is a warm-up if it comes before the first heavy set of that exercise and is clearly lighter. "Heavy" starts at a share of the day's heaviest set that the maintainer decides. A test makes sure that raising the weight from 80 to 82.5 kg does **not** turn the first set into a warm-up. The user's own tap always wins.
- [ ] Logging the same set twice, for example by button and notification, stores it once.
- [ ] More or fewer sets than planned, a skipped exercise, an added one and another order are all possible.
- [ ] "Better than last time" has one written definition, used everywhere: more weight with at least as many repetitions, or more repetitions with at least the same weight.
- [ ] Set words are right at 1, 6, 7, 20 and 21 repetitions (D-010).
- [ ] The day of a workout is the day at the place where it started, also over midnight and across a clock change.

### M2.10 Workout screens

Files: `lib/features/workout/`.

- [ ] 2.1: one tap logs the set and starts the rest. The big button always shows the exact numbers it will store.
- [ ] Next to each set stands last time's set with its date. An exercise done for the first time shows no "last time" and opens the numbers directly.
- [ ] A wrong set can be corrected or removed by tapping it, during and after the workout.
- [ ] 2.2: the hint about the kind of set names neither side as wrong. A warm-up mark and a note are saved and shown again next time.
- [ ] 2.5: the warm-up box shows only what the user did last time. The app does not invent warm-up weights.
- [ ] After the last set the app offers the next exercise and "One more set". Every exercise of the plan can be reached in any order.
- [ ] 2.7: minutes, sets and "better than last time" are right for a hand-counted example, warm-ups left out. Closing early asks once and keeps the sets; a workout without sets is not saved.
- [ ] "Ask an AI" does not appear before M6.
- [ ] Tested with one hand in mind: everything needed during a set lies in the lower half of the screen.

### M2.11 Rest timer and notification

Files: `lib/platform/rest/`, `lib/features/workout/rest/`, `android/`.

Rules checked on 2026-12-29: exact alarms with the screen off need [a permission the user grants](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms) on Android 14 and later. The one granted by itself is [only for apps whose core is an alarm, timer or calendar](https://support.google.com/googleplay/android-developer/answer/16558241), so we don't use it. A foreground service is not needed: Android's own notification counts down by itself, and an alarm-clock alarm is [never delayed](https://developer.android.com/develop/background-work/services/alarms/schedule).

- [ ] 2.3: starts by itself (switch in 7.2), minus and plus 30 seconds, next set and weight. The end is stored as a point in time, so nothing drifts when the app sleeps.
- [ ] A quiet notification counts down during the rest. At the end a second one vibrates and names exercise, set, weight and repetitions (2.4).
- [ ] "Done, same again" logs the set from the lock screen without opening the app and starts the next rest; "+ 30 s" adds time. Both also work after Android has closed the app.
- [ ] The app asks for notifications and exact alarms only at the first rest, each with one plain sentence why. If the user says no, the timer works while the screen is on, and the app says once that it may be late otherwise. It never asks again by itself.
- [ ] On an emulator with the screen off and the phone forced into its deepest sleep, the end comes at most 2 seconds late, with 1, 3 and 10 minutes.
- [ ] Restarting the phone or changing the clock during a rest leaves no wrong or stuck notification.
- [ ] The lock screen shows no body data. Ending the workout removes both notifications.

### M2.12 First start, home, cardio, past workouts

Files: `lib/features/home/`, `lib/features/cardio/`, `lib/features/history/`.

- [ ] 1.1: from the first start to the first logged set in at most 8 taps with a starter plan. "I have a backup" appears with M3.2.
- [ ] 1.3: "Next" is the plan after the last one trained in the current folder; after the last plan it starts again. Without a current folder the newest plan is shown. A test covers skipped and repeated plans.
- [ ] A workout that was not finished is offered first: continue or finish.
- [ ] The duration on the home screen is computed from the user's own past workouts, otherwise from sets and rests; the rule is written down.
- [ ] 2.8: activity and time are needed, distance is optional; the last values are filled in. No calorie figure.
- [ ] Past workouts are listed by day with cardio in between; one can be opened, corrected and moved to the bin (needs a picture, section 9).

### M2.13 Save everything as a file

Files: `lib/features/data/`, `lib/platform/files/`, `android/`.

This comes before the backup so that nobody trains for weeks without a way to save the data.

- [ ] 6.7: one JSON file with plans, workouts, cardio, body data, own exercises and settings. The user picks the place in Android's own window; the app gets no access to other files.
- [ ] The format has a version and is described in `docs/EXPORT_FORMAT.md`, with units in the field names.
- [ ] Nothing is missing: a test fills every table, exports, and compares every value.
- [ ] The counts on the screen are the counts in the file. The screen says that the file has no password.
- [ ] A failed save leaves no half file and says why.

### M2.14 Test build and tester round 1

Files: `.github/workflows/`, `android/`, `README.md`.

- [ ] A test build is made by hand, only from `main` (D-037), and always signed with the **same** test key; otherwise Android refuses the update and the data on the phone would be lost. The key is not in the repository and not readable for pull requests from others.
- [ ] The test app has its own id `io.github.vondor.jolokilo.test` and its own name ("Jolokilo Test"), so it can stand beside the later release (D-037), and says "test" in its version. Moving over goes through the backup of M3.
- [ ] A newer test build installed over an older one keeps all data, checked on an emulator with a filled database.
- [ ] From the first build that a person really uses, **every** database change is a migration with a copy and a test, although the stage is still Alpha.
- [ ] Tester round 1 is passed and the open points are issues. The phone list of section 8 is handed over.

### M2.15 Goals per set

Each set of an exercise in a plan can have its own goal (D-059). Three pull requests, one after the other: a, then c, then b, so that no plan could have sets that the workout does not show yet.

**a. Storage and model.** Files: `lib/data/layout_v2.dart`, `lib/domain/plans/set_goals.dart`, `lib/data/plans/`, `lib/data/export/`, `lib/data/backup/`.

- [x] An update changes no row that is there. Tested with a filled database of version 1, also with an update that breaks off halfway.
- [x] Changing, copying, deleting and bringing back a plan, starting a workout, the file with all data, backup and restore keep every goal. A backup of version 1 can be restored.
- [x] Nothing on the screen changes.

**b. Plan page.** The same in every set stays one quick entry; a goal for each set is one step away.

- [x] First of all the 8-week test learns to write goals: `TestStore` (`test_store.dart`) writes sets and weight on its own. Until it uses `Writer.setGoals`, no page may make sets that differ.
- [x] The page of a plan and the time a workout takes ("about 50 minutes") know all goals.

**c. Workout and rules.** Every set shows its goal, what was done today and last time.

- [x] [`WORKOUT_RULES.md`](WORKOUT_RULES.md) says first what holds if the sets differ, then the code follows. A test for each case.

What took one number for all sets before, and what it does now if the sets differ:

| Where | Now |
|---|---|
| `workout_view.dart`, `own_goals.dart`: the proposal behind "Same again" | the numbers of this set: last time, or its goal if the plan was changed since |
| `warmups.dart`, `own_goals.dart` | planned sets are no warm-ups, however light |
| `pairs.dart` | the same set of the plan with the same goal goes first, then the closest weight |
| `workout_page.dart`, `sets_table.dart`, `change_set_page.dart`, `rest_page.dart` | show the goal of each set, and of the next one |
| `rest_texts.dart`, `running_rest.dart`, `workout_service.dart` (`log`) | nothing to change: they take the numbers of the next set, and those are its own |
| `duration.dart`, `home_queries.dart` | count the repetitions or seconds of each set |
| `plan_exercise_page.dart`, `plan_page.dart` | show and change every goal |
| `past_workout_page.dart`, `workout_done_page.dart` | no goals there: what was done counts (D-059) |

What still takes one number for all sets, on purpose:

| Where | What happens if the sets differ |
|---|---|
| `test_store.dart`, `plan_change.dart`, `open_test.dart`: the 8-week test | nothing is suggested, and the page says why. Sets made different during a test stay as they are when it ends ([`PROGRESS_RULES.md`](PROGRESS_RULES.md)) |
| `plan_editor.dart`: "Use this weight in all my plans" | such a plan neither gives nor takes a weight |
| Progress (`comparable.dart`, `exercise_progress.dart`) | works from the sets done and takes the heaviest one; a pyramid gives the same trend as its heaviest set alone (`pyramid_test.dart`) |

Muscle counts need nothing: they count sets, not weights.

### M4.8 A drawing for each exercise

The maintainer decided (2026-12-30) that all 741 exercises get a drawing, the common ones in a gym first, after M2.15. Exercises with the same movement may share a drawing if it is wrong for neither.

## 7. Data model

One SQLite database. All names below are concepts; `docs/DATA_FORMAT.md` gets the exact ones in M2.2.

**General.** Every row has a random id that never changes, so notification, watch, backup and export can name it. Numbers are whole numbers in the smallest unit. A moment is stored in UTC with the offset of the place, plus the local date. Nothing is counted in advance: sums, trends and maxima are always computed from the sets. Passwords and tokens are never in the database.

| Table | Holds |
|---|---|
| Exercise | permanent key or own, name if own, kind, equipment, check state |
| Exercise muscle | exercise, muscle area, main / helping / light |
| Folder | name, order, "training now" |
| Plan | folder, name, order, times per week, archived since |
| Plan exercise | plan, exercise, order, sets, weight, repetitions or seconds, rest, "in all plans", when its weight was last changed |
| Goal of a set | plan exercise, which set, weight, repetitions or seconds; only if the sets differ (D-059). A workout has a copy |
| Workout | plan and folder it came from, **copy of both names**, start, end, state, note |
| Workout exercise | exercise, **copy of its name, kind and muscles**, **copy of the planned sets, weight, repetitions and rest**, order, note |
| Logged set | place in the exercise, weight, repetitions or seconds, moment, warm-up as computed, warm-up as chosen by the user, note, where it was logged |
| Running rest | workout, set, end of the rest |
| Cardio entry | activity, day, time, distance if known, note |
| Body part, measurement | what is measured, own body parts; value, unit, day |
| Progress test | exercise, change tried, start, end, state before, result |
| Progress answer | exercise, question, answer, when the app may ask again |
| Careful with | body part, since, until |
| Setting | limits, switches, language, look, AI switches |
| Backup run | place, moment, success or reason of failure |

**Past workouts never change.** A workout keeps the copies marked above. The link to plan and exercise is only used to find "last time" and may become empty. If a muscle value is corrected later, new workouts use the new value and old ones keep theirs.

**Bin.** Folder, plan, own exercise, workout, set, cardio entry and measurement have "deleted since". Deleted rows vanish from every list and every count. Bringing something back restores what was deleted together with it. After 4 weeks, checked when the app starts, they are erased; an own exercise that a plan still uses is kept until it is removed from that plan. A phone clock set wrongly must not empty the bin at once: the time is counted as [`DATA_FORMAT.md`](DATA_FORMAT.md), "The bin", says (D-041).

**Migrations.** Numbered, each in one transaction, never changed after release. Before each one the copy described in M2.2. Tests upgrade from every version ever given to a person. Restoring an older backup runs the same migrations; a backup from a newer app is refused with a plain message.

**Backup and export are two things.** The backup is an exact copy of the database for restoring (M3); the export is a readable JSON file for other programs (M2.13). The backup is taken from a closed or consistent copy, never from the file in use.

## 8. What only a real phone can show

1. The end of a rest with the screen off, the phone in a pocket, after 3 and 10 minutes, on at least one phone whose maker closes apps aggressively.
2. Vibration through a pocket; sound off; "do not disturb"; music playing.
3. The notification on a watch that repeats phone messages, and whether its buttons appear there.
4. Logging with one hand, sweaty fingers, and in bright light, light and dark.
5. A whole workout: battery use, a phone call in between, the app closed by Android.
6. The real keyboard over the forms at the largest text size.
7. An update over a filled app.
8. Later: Google sign-in, a Nextcloud of one's own, restoring on a second phone, the share panel with real AI apps, the home network, both watches.

## 9. Screens and states that still need a picture

They are not among the 56 pictures. Each is drawn in the same style and approved before its step (D-013).

| Needed before | What |
|---|---|
| M2.7 | Making and renaming a folder, marking "Training now"; the open archive |
| M2.10 | First time with an exercise (no last time); correcting a logged set; reaching another exercise; one more set |
| M2.11 | The two questions for permissions |
| M2.12 | Past workouts: list and one workout; an unfinished workout on the home screen |
| M2.15 | A goal for each set on the plan page; goal, today and last time for each set in the workout |
| M3.4b | Signing in to Nextcloud |
| M5 | The question after a workout; a running test; "can't tell yet"; charts for exercises without kilos; choosing the date of a measurement; muscles of a plan over time |

## 10. Later milestones in short

Details and criteria are written when each one starts.

- **M3 Safe.** Losing the phone costs at most the last workout. The copy is checked before an older one is deleted; a failed backup never blocks training. Restoring first copies what is on the phone. A wrong password changes nothing. Nextcloud only over an encrypted connection. Google Drive only with the permission for the app's own files. No backup file is trusted before its content was checked.
- **M4 Muscles.** Main muscle counts 1, helping muscle one half, lightly used 0; warm-ups 0. 14 days are shown as an average per week. Exactly 20 sets are still "enough", more than 20 are "a lot". Planned balance starts with each plan once a week. Exercises "not checked yet" are counted and named as such.
- **M5 Progress.** The rules follow [`RESEARCH.md`](RESEARCH.md) and are run against synthetic histories; the rate of false "it worked" is written down. The estimated maximum uses one documented formula and only sets of up to 10 repetitions; other exercises compare weight, repetitions or seconds directly. One question at a time, after a workout.
- **M6 Ask an AI.** The user sees what is sent before it is sent. The answer has a small, documented form inside the text; anything else changes nothing. Limits for size, number and values; unknown exercises are offered as own ones, never silently added. A change is checked again when it is saved. Text inside notes is data.
- **M7 First release.** Includes the name search (Q-001), the privacy text, the store's health and data forms, and the check that people outside the store can install the GitHub download under Android's developer verification.
- **M8 Experts and watches.** The connection is off by default, stops when the Wi-Fi changes, needs the code, blocks guessing, refuses requests from web pages, and can only suggest changes. A watch can log a set but never change a plan; a lost connection never loses or doubles a set.
- **M9 Calorie app link.** Starts when the calorie app exists. Nothing is shared before the user connects.

## 11. Coverage check: screens

| Screen | Step | Screen | Step | Screen | Step | Screen | Step |
|---|---|---|---|---|---|---|---|
| 1.1 | M2.12 | 2.5 | M2.10 | 4.5 | M5.5 | 6.6 | M3.1 |
| 1.2 | M2.8 | 2.6 | M2.6 | 4.6 | M5.5 | 6.7 | M2.13 |
| 1.3 | M2.12 | 2.7 | M2.10 | 4.7 | M5.3 | 7.1 | M2.3, M7.1 |
| 1.4 | M2.7 | 2.8 | M2.12 | 4.8 | M5.3 | 7.2 | M2.3, M7.1 |
| 1.5 | M2.8 | 3.1 | M4.2 | 5.1 | M6.1 | 7.3 | M2.3 |
| 1.6 | M2.7 | 3.2 | M4.2 | 5.2 | M6.1 | 7.4 | M8.2 |
| 1.7 | M2.8 | 3.3 | M4.3 | 5.3 | M6.2 | 7.5 | M8.3 |
| 1.8 | M2.8 | 3.4 | M4.3 | 5.4 | M6.3 | 7.6 | M8.4, M8.5 |
| 1.9 | M2.6 | 3.5 | M4.3 | 5.5 | M6.3 | 7.7 | M9.2 |
| 1.10 | M2.6 | 3.6 | M5.6 | 6.1 | M3.2, M3.4, M3.5 | 7.8 | M7.1 |
| 2.1 | M2.10 | 4.1 | M5.2 | 6.2 | M3.2, M3.4, M3.5 | 8.1 | M2.12 |
| 2.2 | M2.10 | 4.2 | M5.2 | 6.3 | M3.3 | 8.2 | M2.10 |
| 2.3 | M2.11 | 4.3 | M5.4 | 6.4 | M3.2 | 8.3 | M4.2 |
| 2.4 | M2.11 | 4.4 | M5.4 | 6.5 | M3.6 | 8.4 | M5.2 |

## 12. Coverage check: product description

| Part of `SCOPE.md` | Point | Step |
|---|---|---|
| Plans | Plans in folders, archive | M2.7, M2.8 |
| | Higher weight into all plans | M2.8 |
| | Which muscles, how often | M2.8 (which), M4.2 (how often) |
| | Deleting apart, bin for 4 weeks | M2.7, M3.1 |
| Muscle balance | Current folder as one split, planned | M2.7, M4.2 |
| | Really trained, 7 or 14 days | M4.3 |
| | One plan shows only its muscles | M2.8 |
| | Limits, the user's own | M4.1, M4.3 |
| Progress check | Trend per exercise | M5.1, M5.2 |
| | Flat: one suggestion, 8-week test | M5.4 |
| | Falling: ask first; pain | M5.5 |
| | Questions after a workout, one at a time | M5.4 |
| | Nothing changes without a yes | M5.4, M5.5 |
| | Words for sets, warm-ups | M2.9, M2.10 |
| | Estimated maximum up to 10 repetitions | M5.1 |
| Training | One exercise, one tap, last time | M2.9, M2.10 |
| | Rest timer, notification, repeated on a watch | M2.11 |
| | Real watch apps | M8.3 to M8.5 |
| | Saved at once, past stays | M2.2, M2.9 |
| | Kilos, repetitions, seconds; simple cardio | M2.9, M2.10, M2.12 |
| Exercises | List from free-exercise-db | M2.5 |
| | Two pictures each for the chosen ones | M2.4, M4.5 to M4.7 |
| | Offering the pictures to free-exercise-db | after M4.7, by the maintainer's decision |
| | Own exercises | M2.6 |
| Body data and statistics | Measurements with charts, trend line, gaps | M5.3 |
| | Chart per exercise, true timeline | M5.2 |
| | Muscles of each plan over time | M5.6 |
| Own AI | Button, questions, hand-over | M6.1, M6.2 |
| | Paste the answer | M6.3 |
| | Expert connection | M8.1, M8.2 |
| | Three switches, hidden while off | M6.1 |
| Backup | Three places, last 10, visible folder | M3.2, M3.4, M3.5 |
| | Password | M3.3 |
| | Warning after a week | M3.6 |
| | Restore asks first | M3.2 |
| | Export | M2.13 |
| Calorie app | Exchange | M9.1, M9.2 |
| Not in the app | No account, ads, tracking | M2.1 (permission check), M7.1 |
