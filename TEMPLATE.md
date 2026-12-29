# Using this template

This repository is the starting point for every new agent-driven project of Vondor. It holds the structure the team uses everywhere (modelled on KassenSturz): one rules file for every AI, a docs folder with a decision ledger and a roadmap, pull-request and issue templates with "Made by" and the human-gate list, licence headers checked by REUSE, a DCO sign-off check, and the build-number script.

How the agents themselves work (roles, Sprints, rules) lives in the private **Agent-Teams** repository, not here. This template is the *product side*; Agent-Teams is the *team side*.

**Delete this file in the new project's first pull request.**

## 1. Create the repository

On GitHub: **Use this template → Create a new repository** (owner `Vondor`). Pick public or private. Leave "Include all branches" off.

## 2. First pull request: fill the placeholders

Every placeholder has the form `{{NAME}}`. Find them all with:

```sh
grep -rn '{{' --exclude-dir=.git . | grep -v '\${{'
```

| Placeholder | What goes there | Decided where |
|---|---|---|
| `{{PRODUCT}}` | Product name as written | D-000 |
| `{{REPO}}` | `Vondor/<repo name>` | |
| `{{YEAR}}` | Year of the first commit | |
| `{{LICENCE}}` | SPDX id of the code licence, e.g. `GPL-3.0-or-later` (the maintainer's usual choice) | D-001, human gate |
| `{{ONE_LINE}}` | What it is, in one sentence | |
| `{{MISSION}}` | Who it is for and what it does better than the alternatives | AGENTS.md §1 |
| `{{STAGE}}` | Release stage, normally `Alpha` | |
| `{{PLATFORMS}}` | Platforms in priority order (the maintainer's default: KDE Plasma → GNOME → Windows → macOS) | |
| `{{AREAS}}` | Area labels, e.g. `area:ci`, `area:docs` plus the code areas | |

(The `grep -v` hides GitHub Actions expressions like `${{ github.sha }}`.) Then, in the same pull request:

1. Add the code licence text: `pipx run reuse download {{LICENCE}}` (writes `LICENSES/<id>.txt`), and a top-level `LICENSE` copy if GitHub should show it.
2. Replace this repository's `README.md` with the product's README (see `README.product.md`, then delete that file).
3. Write the product's own rules into `AGENTS.md` §3.1 (extra hard rules), §4 (stack), §5 (domain rules); delete sections that do not apply instead of leaving them empty.
4. Add the formatter, linter and tests to `.github/workflows/ci.yml`.
5. Adapt the human-gate list in `.github/PULL_REQUEST_TEMPLATE.md` to §3.2, and fill rows D-000 to D-004 in `docs/DECISIONS.md`.
6. Run `pipx run reuse lint` and the `grep` above; both must be clean.
7. Delete `TEMPLATE.md`.

## 3. Repository settings (on the maintainer's computer)

Cloud agent sessions cannot write repository settings, so this runs with the maintainer's own `gh` login, by him or by an agent session on his computer:

```sh
tools/apply-repo-settings.sh Vondor/<repo> "DCO sign-off" "Licence headers (REUSE)" "Build version" "ShellCheck"
```

It applies the baseline of Agent-Teams `general/rules/repo-settings.md` (squash and rebase merges only, auto-merge on, delete head branches, Issues on, Projects/Wiki/Discussions off, secret scanning and push protection where available) and creates or updates the `Protect main` ruleset with the given required checks. Run it again whenever a CI job is added or renamed. Record the ruleset id and link in the Agent-Teams project file.

**Private repositories get no protection on the maintainer's free plan.** GitHub refuses rulesets and branch protection (HTTP 403 "Upgrade to GitHub Pro or make this repository public") and also auto-merge and secret scanning on private repositories. This template stays private on purpose, so its `main` is unprotected. For a new repository that is meant to be public:

1. Make it public as soon as the maintainer has decided so (a human decision; never change visibility on your own), and before the first pull request is merged into `main`.
2. Then run the script above and check that the ruleset exists: `gh api repos/Vondor/<repo>/rulesets --jq '.[]|[.id,.name,.enforcement]'` must list `Protect main` as `active`.
3. Until both are done, treat `main` as unprotected: say so in the project file and in every report, and do not merge anything yourself.

If the script stops with the 403 above, the repository is still private: report it to the maintainer instead of working around it.

Labels (agents can create these from the cloud): one milestone label per milestone (`m0`, `m1`, …), the `area:*` labels, the kinds `step`, `fix`, `ui-round`, `retro`, and `human-gate`, `outside-review`.

## 4. Team side (Agent-Teams)

Add `projects/<name>/README.md` in Agent-Teams from its project skeleton (`export/bundle/agent-team/project-skeleton/README.md`): repository URL, stage, labels, required checks, whether self-merge is allowed, notification channel, history table. Self-merge of non-gated pull requests is allowed only once that file records the maintainer's permission.

## 5. Public repositories

For a public repository, follow Agent-Teams `general/rules/no-session-links.md` from the first commit: no AI-session links or session trailers in commits, pull requests, issues or docs.

## Keeping this template current

When a team rule changes something every product needs (PR template, CI basics, a hard rule), update this template in the same round. The generic, owner-free version of the same skeleton is Agent-Teams `export/bundle/agent-team/product-skeleton/`; keep the two in step.
