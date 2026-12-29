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
| D-013 | Reserved | spare number | |

# Open questions

| ID | Asked by | Question | Options (R = recommended) | Answer |
|---|---|---|---|---|
| Q-001 | Claude | Is Jolokilo free as a trademark? DPMA, EUIPO and WIPO registers | R: search all three before the name appears in a store | |
| Q-002 | Claude | Is cardio one simple entry (time and distance), with the app made for strength training? | R: yes | Answered by Vondor (2026-12-29): simple entry for now; anything more for cardio comes later in this same app, not in a separate one ([#2](https://github.com/Vondor/Jolokilo/issues/2)) |
| Q-003 | Claude | Language, UI toolkit, storage and build tool | after the scope is approved | |
| Q-004 | Claude | Which watch must work? | R: Wear OS | Answered by D-011: those with an open source library. Checked 2026-12-29: Pebble ([PebbleKit Android 2](https://github.com/pebble-dev/PebbleKitAndroid2), Apache-2.0) and Bangle.js (through [Gadgetbridge](https://espruino.com/Gadgetbridge)) have a way in. Wear OS's usual phone link is [part of Google Play services](https://developer.android.com/training/wearables/data/overview), so it is not open source; whether a link without it works is checked with the technology (Q-003) |
| Q-005 | Claude | Where do people get the app? | R: Play Store and a download on GitHub | Answered by D-011: both |
| Q-006 | Claude | Languages of the first version | R: German and English | Answered by D-011: German, English and Polish |
| Q-007 | Claude | How do muscles count in a plan summary? | R: a set counts fully for a primary muscle and half for a secondary one ([`RESEARCH.md`](RESEARCH.md)) | |
| Q-008 | Claude | When does the body picture say "a little", "enough", "a lot" and "maybe too much"? | R: under 10, 10 to 20, over 20 sets a week; "maybe too much" only if the user's own performance also falls ([`RESEARCH.md`](RESEARCH.md)) | Partly answered by Vondor (2026-12-29): averages are not enough, because people differ; the app checks each user's own progress with statistics, without AI. The starting numbers are still open |
| Q-009 | Claude | What is the type for 21 or more repetitions called: Endurance or Cardio? | R: Endurance | Answered by D-010: Endurance |
| Q-010 | Claude | Add a permission for Apple's App Store to the licence? | R: yes, before the first outside contribution. Apple's store terms are [seen as incompatible with the GPL](https://signal.org/blog/license-update/); with an added permission the app may be shipped there, and later every contributor would have to agree | Answered by D-012: yes |
| Q-011 | Claude | Are the database's muscle entries used as they are? | R: no; checked against studies for every exercise with a picture, the rest marked "not checked yet" ([`RESEARCH.md`](RESEARCH.md)) | |
| Q-012 | Reserved | spare number | | |
