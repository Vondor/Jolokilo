# Decisions

One row per decision. Numbers are handed out by the coordinator and never reused. Rephrase the maintainer's words, never quote him; attribute by question number, and say who decided (**Vondor**, or the AI by tool and model, e.g. "decided by Claude (model-name 1.2)").

**Reserved rows.** Every handed-out number exists here as a `Reserved` row (written by the first pull request of a Sprint or phase, plus a spare block for fix agents). A pull request replaces its own row and never appends at the end, so parallel pull requests do not conflict.

| ID | Status | Decision | Source |
|---|---|---|---|
| D-000 | Decided | The project is called **{{PRODUCT}}**; decided by Vondor. | |
| D-001 | Decided | Code licence **{{LICENCE}}**; documentation CC-BY-SA-4.0, small configuration files CC0-1.0 (`REUSE.toml`); decided by Vondor. | |
| D-002 | Decided | Every commit is signed off under the DCO. Agents of the maintainer's team sign off every commit in his own git identity as committer, a standing permission for all his projects (2026-12-18, as in KassenSturz); never in their own or anyone else's name; decided by Vondor (team standard). | AGENTS.md §7.10 |
| D-003 | Decided | Pull requests that touch no human gate are merged by the maintainer's own agent team itself once CI is green, under its rules in Agent-Teams (default for every project, 2026-12-18); every other human gate stays with the maintainer; decided by Vondor (team standard, as KassenSturz D-154). | AGENTS.md §3.2 |
| D-004 | Decided | Build numbers are `MAJOR.YYMMDD.N`, computed from git by `tools/build-version.sh`; no step pull request edits a version file; decided by Vondor (team standard). | AGENTS.md §7.11 |
| D-005 | Reserved | spare number: the coordinator hands it out; the pull request that records the decision replaces this row | |
| D-006 | Reserved | spare number | |
| D-007 | Reserved | spare number | |

# Open questions

| ID | Asked by | Question | Options (R = recommended) | Answer |
|---|---|---|---|---|
| Q-001 | Reserved | spare number | | |
