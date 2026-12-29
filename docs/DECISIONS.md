# Decisions

One row per decision. Numbers are handed out by the coordinator and never reused. Rephrase the maintainer's words, never quote him; attribute by question number, and say who decided (**Vondor**, or the AI by tool and model, e.g. "decided by Claude (model-name 1.2)").

**Reserved rows.** Every handed-out number exists here as a `Reserved` row (written by the first pull request of a Sprint or phase, plus a spare block for fix agents). A pull request replaces its own row and never appends at the end, so parallel pull requests do not conflict.

| ID | Status | Decision | Source |
|---|---|---|---|
| D-000 | Decided | The project is called **Jolokilo** (Bhut Jolokia, the ghost pepper, plus kilo); decided by Vondor (2026-12-29). Searches of Google Play, Apple's App Store (Germany) and the web found no other use; the official trademark registers are still to be searched before a release (Q-001). | |
| D-001 | Decided | Code licence **GPL-3.0-or-later**; documentation CC-BY-SA-4.0, small configuration files CC0-1.0 (`REUSE.toml`). That the app is open source is decided by Vondor (2026-12-29); the licence was proposed by Claude (claude-opus-5-6) and accepted by Vondor by merging pull request #1. | |
| D-002 | Decided | Every commit is signed off under the DCO. Agents of the maintainer's team sign off every commit in his own git identity as committer, a standing permission for all his projects (2026-12-18, as in KassenSturz); never in their own or anyone else's name; decided by Vondor (team standard). | AGENTS.md §7.10 |
| D-003 | Decided | Pull requests that touch no human gate are merged by the maintainer's own agent team itself once CI is green, under its rules in Agent-Teams (default for every project, 2026-12-18); every other human gate stays with the maintainer; decided by Vondor (team standard, as KassenSturz D-154). | AGENTS.md §3.2 |
| D-004 | Decided | Build numbers are `MAJOR.YYMMDD.N`, computed from git by `tools/build-version.sh`; no step pull request edits a version file; decided by Vondor (team standard). | AGENTS.md §7.11 |
| D-005 | Decided | **What the app is:** strength training planner and log, open source, for everyone, without a login; the AI gets plain yes/no switches per part of the app, all off at first; charts use a true timeline; own design, no copy of another app; decided by Vondor (2026-12-29). | [`SCOPE.md`](SCOPE.md) |
| D-006 | Decided | **Movement pictures are pictograms:** a plain silhouette in two steps, drawn by this project; muscles are shown on a separate body picture with different colours for primary, secondary and lightly used. Two sample exercises first, more only once the style is approved; decided by Vondor (2026-12-29). | |
| D-007 | Decided | **Colours of SerpentSoftware** for the app and its pictures: slate `#2B3440`, green `#1F7A50`, lime `#B5E655`, orange `#E4572E`. The app has its own icon; the publisher's logo is only a small 'made by' mark; decided by Vondor (2026-12-29). | |
| D-008 | Decided | **Two views of muscle balance on the same body picture.** Planned: the folder the user is training now counts as one split, and the picture shows whether it is balanced. Really trained: every logged set of the last 7 or 14 days, whichever plan or folder it came from; decided by Vondor (2026-12-29). | [`SCOPE.md`](SCOPE.md) |
| D-009 | Decided | **Sports claims are fact-checked, app design is not up for debate.** Agents check every claim about training against published studies, also the maintainer's own, and record it in `RESEARCH.md`; on app design the maintainer decides; decided by Vondor (2026-12-29). | AGENTS.md §5 |
| D-010 | Decided | **Everyday words, scientific data:** users see everyday gym words for the training types; the rules behind them come from published studies (D-009). The types follow the repetitions: Max strength (1 to 6), Muscle building (7 to 20) and Endurance (21 or more); Cardio stays the word for running, cycling and the like. Decided by Vondor (2026-12-29). | |
| D-011 | Decided | **Watches, languages, stores:** watches are supported where an open source library exists; the app ships in German, English and Polish; people get it from the Play Store and as a download on GitHub; a later Apple release stays possible, so nothing is chosen that rules it out. Decided by Vondor (2026-12-29). The Wear OS wording in AGENTS.md §2 and §4 is older and changes only with the maintainer's approval. | |
| D-012 | Decided | **App Store permission:** the GPL gets an additional permission so that the app can later be offered in Apple's App Store ([`LICENSE-EXCEPTION.md`](../LICENSE-EXCEPTION.md)). Adding it is decided by Vondor (2026-12-29); the text was written by Claude (claude-opus-5-6), counts once he approves it, and is checked in the law review of the offer. | |
| D-013 | Decided | **Prototype pictures before code:** once everything is settled, every screen is drawn with all features, and the maintainer approves the pictures before any code is written; decided by Vondor (2026-12-29). | ROADMAP M1.4 |
| D-014 | Decided | **A paper alone proves little.** The quality of sports science varies, and experienced lifters without an academic background can be right or wrong. The maintainer and the agents weigh each claim together: agents bring the sources, he brings his training experience. Adds to D-009; decided by Vondor (2026-12-29). How it is weighed: Q-012. | [`RESEARCH.md`](RESEARCH.md) |
| D-015 | Decided | **Workout screen: one exercise at a time,** not the whole plan as a list. Last time's weight and repetitions are filled in; one tap logs the same again, or the user changes the number; the rest timer then starts by itself. Decided by Vondor (2026-12-29). | [`SCOPE.md`](SCOPE.md) |
| D-016 | Decided | **Technology: Flutter**, so that a later Apple version can reuse most of the app; parts that need Android itself (watch links) are small extra pieces. Decided by Vondor (2026-12-29). Answers the language and UI part of Q-003. | [`ARCHITECTURE.md`](ARCHITECTURE.md) |
| D-017 | Decided | **Storage:** one SQLite database in the app; saved after every set; past workouts never change when a plan does; deleted things go to a bin that empties itself after 4 weeks; a copy is made before an update changes the database; everything can be exported to an open file. Decided by Vondor (2026-12-29). | [`SCOPE.md`](SCOPE.md) |
| D-018 | Decided | **Backup:** off until turned on; Google Drive, Nextcloud or a folder on the phone; after each workout; own visible folder, no access to other files; last 10 kept; optional password; Android's own app backup off; no sync between phones. Decided by Vondor (2026-12-29). | [`SCOPE.md`](SCOPE.md) |
| D-019 | Decided | **AI connection:** for everyone one button that hands question and data to the AI app on the phone, and a way to paste the answer back; for experts an MCP connection over the home network, under "For experts" only. No server run by the project. Android AppFunctions are looked at again when more AI apps use them. Decided by Vondor (2026-12-29). | [`SCOPE.md`](SCOPE.md) |
| D-020 | Decided | **Watches:** the first version uses phone notifications, which watches repeat; real watch apps come later, first where an open source library exists (D-011). Decided by Vondor (2026-12-29). | [`SCOPE.md`](SCOPE.md) |
| D-021 | Decided | **Yardstick for every screen:** a gym-goer with no interest in technology understands it within seconds. What fails is simplified or moves to "For experts". Decided by Vondor (2026-12-29). | |
| D-022 | Decided | **Full scope and building order:** everything in [`SCOPE.md`](SCOPE.md) is built, in this order: training, backup and bin, muscles, progress, AI button, first release; then the AI connection for experts, the watch apps and the link to the calorie app. Decided by Vondor (2026-12-29). | [`ROADMAP.md`](ROADMAP.md) |
| D-023 | Decided | **Dark mode:** every screen has a light and a dark version from the first step on, not only the four drawn examples. Decided by Vondor (2026-12-29). | [`BUILD_PLAN.md`](BUILD_PLAN.md) |
| D-024 | Reserved | for M2.1 | |
| D-025 | Decided | **How the database is kept safe**, within D-017; decided by Claude (claude-opus-5-6), 2026-12-29. (1) All missing migrations of an update run in one transaction after one copy, so the file has either the old or the newest layout. (2) The file is checked before anything opens it for writing, because Android deletes a database it finds damaged. (3) Only the app itself creates or updates the database; a part beside it, such as a notification, asks to open the app first. (4) Exercises and body parts of the app use their permanent key as id instead of a random one. (5) Sets have a place in their exercise that is taken only once, so a set logged from two sides is stored once. (6) Muscles are stored by name without a fixed list in the file, so a new area needs no migration. | [`DATA_FORMAT.md`](DATA_FORMAT.md) |
| D-026 | Reserved | for M2.3 | |
| D-027 | Decided | **Pictures are drawn by the app from numbers.** The drawings are lists of points in `tools/pictures/`; `tools/convert_pictures.py` turns them into Dart data, so the app needs no picture files and no package for them. A tap that misses a muscle finds the nearest one within half a fingertip (24 pixels), because many muscles are smaller than a finger. The shins are drawn but not counted: a tap on them does nothing. Decided by Claude (claude-opus-5-6). | [`ARCHITECTURE.md`](ARCHITECTURE.md) |
| D-028 | Reserved | for M2.5 | |
| D-029 | Reserved | for M2.6 | |
| D-030 | Reserved | for M2.7 | |
| D-031 | Reserved | for M2.8 | |
| D-032 | Decided | **Rules of a workout,** in [`WORKOUT_RULES.md`](WORKOUT_RULES.md); decided by Claude (claude-opus-5-6), 2026-12-29, all easy to change. (1) Heavy starts at 80 % of the day's heaviest set: our own choice, not a study result. (2) While the user is still getting heavier towards last time's weight, light sets are shown as warm-ups at once, so "Same again" keeps offering the real set. (3) With more sets than last time, "Same again" follows the last one of last time, not the plan. (4) An exercise is better than last time if one set is better and none is worse. (5) The place of a set is never given away twice, so "Undo" always works. (6) A workout closed more than an hour after its last set ended with that set. (7) Exercises added during a workout rest 2 minutes. | [`BUILD_PLAN.md`](BUILD_PLAN.md) M2.9 |
| D-033 | Reserved | for M2.10 | |
| D-034 | Reserved | for M2.11 | |
| D-035 | Reserved | for M2.12 | |
| D-036 | Reserved | for M2.13 | |
| D-037 | Reserved | for M2.14 | |
| D-038 | Reserved | spare, for fixes | |
| D-039 | Reserved | spare, for fixes | |
| D-040 | Reserved | spare, for fixes | |

# Open questions

| ID | Asked by | Question | Options (R = recommended) | Answer |
|---|---|---|---|---|
| Q-001 | Claude | Is Jolokilo free as a trademark? DPMA, EUIPO and WIPO registers | R: search all three before the name appears in a store | |
| Q-002 | Claude | Is cardio one simple entry (time and distance), with the app made for strength training? | R: yes | Answered by Vondor (2026-12-29): simple entry for now; anything more for cardio comes later in this same app, not in a separate one ([#2](https://github.com/Vondor/Jolokilo/issues/2)) |
| Q-003 | Claude | Language, UI toolkit, storage and build tool | after the scope is approved | Answered by D-016 (Flutter) and D-017 (SQLite); the packages are chosen with the first build step |
| Q-004 | Claude | Which watch must work? | R: Wear OS | Answered by D-011: those with an open source library. Checked 2026-12-29: Pebble ([PebbleKit Android 2](https://github.com/pebble-dev/PebbleKitAndroid2), Apache-2.0) and Bangle.js (through [Gadgetbridge](https://espruino.com/Gadgetbridge)) have a way in. Wear OS's usual phone link is [part of Google Play services](https://developer.android.com/training/wearables/data/overview), so it is not open source; whether a link without it works is checked with the technology (Q-003) |
| Q-005 | Claude | Where do people get the app? | R: Play Store and a download on GitHub | Answered by D-011: both |
| Q-006 | Claude | Languages of the first version | R: German and English | Answered by D-011: German, English and Polish |
| Q-007 | Claude | How do muscles count in a plan summary? | R: a set counts fully for a primary muscle and half for a secondary one ([`RESEARCH.md`](RESEARCH.md)) | |
| Q-008 | Claude | When does the body picture say "a little", "enough", "a lot" and "maybe too much"? | R: under 10, 10 to 20, over 20 sets a week; "maybe too much" only if the user's own performance also falls ([`RESEARCH.md`](RESEARCH.md)) | Partly answered by Vondor (2026-12-29): averages are not enough, because people differ; the app checks each user's own progress with statistics, without AI. The starting numbers are still open |
| Q-009 | Claude | What is the type for 21 or more repetitions called: Endurance or Cardio? | R: Endurance | Answered by D-010: Endurance |
| Q-010 | Claude | Add a permission for Apple's App Store to the licence? | R: yes, before the first outside contribution. Apple's store terms are [seen as incompatible with the GPL](https://signal.org/blog/license-update/); with an added permission the app may be shipped there, and later every contributor would have to agree | Answered by D-012: yes |
| Q-011 | Claude | Are the database's muscle entries used as they are? | R: no; about 30 basic movements are judged by the maintainer and checked against studies, variations take over their values marked "guess", the rest stays marked "not checked yet" ([`RESEARCH.md`](RESEARCH.md)) | |
| Q-012 | Claude | How sure is a sports claim? | R: the labels solid, likely and guess in [`RESEARCH.md`](RESEARCH.md); only solid and likely claims lead to a hint in the app | |
| Q-013 | Claude | What is the app's id (application id) on Android? It cannot be changed after the first store release | R: `io.github.vondor.jolokilo`, because it belongs to the GitHub account and needs no domain; or one built from a domain the maintainer owns. It is set in one place, `android/app/build.gradle.kts`, and used from M2.1 on until this is answered | |
| Q-014 | Reserved | spare number | | |
| Q-015 | Reserved | spare number | | |
| Q-016 | Reserved | spare number | | |
| Q-017 | Reserved | spare number | | |
| Q-018 | Reserved | spare number | | |
| Q-019 | Reserved | spare number | | |
