# The docs folder: a map

Start here instead of reading the big files in full. Each file below has one line saying what it is for. Read only the files your task needs, and only the part you need.

- **The code is the truth.** Where a document and the code disagree, the document is the bug: fix it in your pull request.
- **Decisions: search, don't read.** Look up the numbers your task names, for example `grep -n '^| D-003 ' docs/DECISIONS.md`, and search for the number in later rows too, since a later row can revise an earlier one.
- **Roadmap: read the newest block.** The milestone table is at the top; the last block is the current work.

| File | What it is |
|---|---|
| [`DECISIONS.md`](DECISIONS.md) | The ledger: every decision (D-nnn) and open question (Q-nnn), with who decided it. |
| [`SCOPE.md`](SCOPE.md) | What the finished app does, and what it does not. |
| [`RESEARCH.md`](RESEARCH.md) | Studies behind the training limits and types, and what they do not show. |
| [`ROADMAP.md`](ROADMAP.md) | Milestones and their steps with status and pull request. |
| [`BUILD_PLAN.md`](BUILD_PLAN.md) | Every build step with order, criteria, tester rounds and the planned data model. |
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | The parts, how they depend on each other, where data lives. |
| [`DATA_FORMAT.md`](DATA_FORMAT.md) | Every table and unit of the database, and how to change the layout. |
| [`WORKOUT_RULES.md`](WORKOUT_RULES.md) | Warm-ups, last time, "Same again", better, next set, rest: every rule of a workout in words. |
| [`MUSCLE_RULES.md`](MUSCLE_RULES.md) | How sets count for each muscle, planned and really trained, the levels, and what of it comes from studies. |
| [`PROGRESS_RULES.md`](PROGRESS_RULES.md) | When the app says stronger, no change or weaker, what it asks, and how often it is wrong. |
| [`EXPORT_FORMAT.md`](EXPORT_FORMAT.md) | The file of "Save as a file", for people who want to read it with another program. |
| [`SHARE_FORMAT.md`](SHARE_FORMAT.md) | The file with a shared plan or folder: what is in it, what never is, and what is refused. |
| [`EXERCISES.md`](EXERCISES.md) | Where the exercise list comes from, how its muscles were converted, and what is not checked yet. |
| [`TEST_BUILD.md`](TEST_BUILD.md) | How a test build gets onto a phone, how to update it, what to try first, and the test key. |
| [`GOOGLE_PLAY.md`](GOOGLE_PLAY.md) | How a build gets to the testers on Google Play, what is where, and what to do if a key is lost or stolen. |
| [`GLOSSARY.md`](GLOSSARY.md) | The plain words users see, and the internal terms behind them. |
| [`THIRD_PARTY.md`](THIRD_PARTY.md) | Every dependency with its licence, and the licence allowlist. |
| [`PRIVACY.md`](PRIVACY.md) | The privacy policy for users, linked in the store. Change it before the app handles data differently. |
| [`THREAT_MODEL.md`](THREAT_MODEL.md) | What we protect, from whom, and what stops each threat. |

Add a line here for every new document.
