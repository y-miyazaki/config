# CLAUDE.md

Rules for authoring under `.apm/packages/**`. Package sources are **distribution artifacts** — `apm install` copies them into this repository and into consumer repositories.

Edit targets and sync: [CLAUDE.md § Edit routing](../CLAUDE.md#edit-routing-must). Design depth: [apm-package-design.md](../docs/explanation/apm-package-design.md).

---

## Distributable vs maintainer-only (MUST)

| Write in `.apm/packages/**`                                    | Write in maintainer docs instead (`CLAUDE.md`, this file, `docs/`)                                                                                                        |
| -------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Portable contracts any consumer can follow                     | This repository's paths, CI, sync scripts, Loop caller/action names                                                                                                       |
| In-skill relative paths (`scripts/`, `references/`, `assets/`) | `apm install` / `sync_*` as normative user steps                                                                                                                          |
| Stem-based companion cross-links                               | Repo-specific `validate_*`, Bats `assert_*`, `scripts/lib/` paths in redistributable `references/`                                                                        |
| Behavior that does not assume this layout                      | Fixed universal directory mandates (`test/bats/` only, `docs/report/…` required)                                                                                          |
|                                                                | `agent_edit_allowed` / automation envelope **for this consumer** — see [loop-pr-body-skill-contract](../docs/explanation/loop-engineering/loop-pr-body-skill-contract.md) |

If a sentence applies only in this repository, it does **not** belong in a package source.

---

## Skill design (MUST)

Normative rules for **all** skills under `.apm/packages/**`. Design depth: [apm-package-design.md § Skill authoring](../docs/explanation/apm-package-design.md#skill-authoring-contract-vs-product).

| Rule                            | Requirement                                                                                                                                                                                                                                                                                                                           |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Self-contained interactive path | **MUST** run from user prompt + in-skill `references/` without requiring sibling skills, loop callers, or detect scripts                                                                                                                                                                                                              |
| Optional automation assets      | Detect scripts and `hints[]` JSON are **optional** caller inputs — document them as hints, not prerequisites                                                                                                                                                                                                                          |
| Consumer context wins           | Repository norms (testing, lint, paths, security) live in consumer `AGENTS.md`, steering rules, and user prompt — **MUST NOT** embed repo-specific principles in package `references/`                                                                                                                                                |
| No other skill prerequisites    | **MUST NOT** treat any other skill as a required prerequisite for interactive execution; optional routing via session `## Instructions` or consumer context does not create a hard dependency                                                                                                                                         |
| Portable scope only             | Path scope in skills: user allowlist/denylist, automation `## Constraints`, and portable skill limits — **MUST NOT** document ambient tool behavior (ignore files, default VCS exclusions)                                                                                                                                            |
| Portable verification           | Describe gate **procedure** (run what the repo already uses) — **MUST NOT** embed language/stack command tables in distributable `references/`                                                                                                                                                                                        |
| One owner per rule              | A rule, status definition, or default lives in one file of the skill (`SKILL.md`, or the reference it links); other files link to it and do not restate it. Sibling skills that share a contract (status definitions, edit-gate table, Verification `Result` values `pass \| fail \| skip \| blocked`) use the same wording           |
| Every path defined              | When a skill has several execution paths (Interactive, Automation, message run), every workflow step and table covers each combination. Name a combination once (for example "direct run") instead of leaving it undefined                                                                                                            |
| Read before write               | A step that edits files or writes a report first reads the target and its context (existing format, logs, nearest instructions, callers)                                                                                                                                                                                              |
| No unused scripts               | Every file under `scripts/` is used by the skill's workflow or references. A script the skill tells the agent not to use is removed with its Bats suite                                                                                                                                                                               |
| Portable script defaults        | Defaults inside `scripts/` do not name this repository's paths or globs; the caller sets them (an empty default means no filter)                                                                                                                                                                                                      |
| Verified tool interface         | Document and call an external tool only with arguments its own help or documentation defines. Check `--help` or the docs; an argument the tool silently ignores is a defect                                                                                                                                                           |
| Detect schema                   | A skill with a detect script ships `references/category-input-schema.md` describing the script's actual output, and lists it in its Reference Files Guide as `(read when detect JSON is present)`                                                                                                                                     |
| Unify siblings                  | When aligning sibling skills, a point that benefits one benefits all: apply it to every sibling in the set being aligned (files, Reference Files Guide entries, workflow references) regardless of cost; this is the approval the `AGENTS.md` disproportionate-cost escalation asks for. Do not offer a reduced option to save effort |
| Recurrence prevention           | When a violation found under `.apm/packages/**` repeats across skills, add one portable rule line to this file in the same change, unless a rule here already covers it. One-off wording fixes need no rule                                                                                                                           |

Violations are **blocking portability defects** on package PRs — same severity as DIST table rows below.

**Design comparison (SHOULD):** when deciding how a skill is written (edit gates, structure, rule style), compare with well-known external skills — for example the official plugin skills `skill-creator`, `claude-md-improver`, and `plugin-dev` `skill-development` — and record the comparison in the proposal or PR. Prefer an intent-level rule with its reason over enumerations or stacked MUSTs, as those skills do.

## Skill input contract (MUST)

Every skill's `argument-hint` and `## Input` section describe the same arguments. Sibling skills use the same words for the same argument.

| Rule                 | Requirement                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Hint matches Input   | `argument-hint` lists the arguments of the `## Input` table in the same order, then any tool-specific flags that `## Input` describes as bullets after the table. Write an argument in the hint only when the skill's workflow or script acts on it                                                                                                                                                                                                    |
| Input table          | `## Input` starts with a table `Argument \| Required \| Values \| Default`, one row per argument; automation inputs (detect JSON, `## Constraints`) follow as separate bullets                                                                                                                                                                                                                                                                         |
| Path arguments       | A path-taking skill accepts one or more paths, files or directories, and glob patterns; the hint spells it `paths or globs`. Name the one argument that way in every sibling; a skill narrower than that (symbols, a single PR) names its own noun instead                                                                                                                                                                                             |
| PR / Issue arguments | `<PR number or URL>` and `<issue number or URL>`; a bare number resolves the repository from the working directory unless `owner/repo` is given                                                                                                                                                                                                                                                                                                        |
| Edit mode            | Skills with an edit gate end the hint with `[survey\|apply]`                                                                                                                                                                                                                                                                                                                                                                                           |
| Validator flags      | Validation skills share one flag set, each flag meaning the same everywhere: `-h/--help`, `-v/--verbose`, `-q/--quiet` (suppress non-error output), `-f/--fix` (only where the tool has a fixer; read-only otherwise and the flag is rejected), `--changed-only` (scope to files with uncommitted git changes), `--skip-tests` (only where the validator runs tests). Tool-specific flags come after the shared ones. An unknown option exits non-zero |
| Script follows hint  | A flag or argument appears in a hint only when the script parses it, and every script flag in the shared set appears in the hint                                                                                                                                                                                                                                                                                                                       |

## Package placement (MUST)

Place new skills by **forge/runtime**, never by “this is a loop skill”:

| If the skill requires                        | Package                             |
| -------------------------------------------- | ----------------------------------- |
| No forge API; in-repo files                  | `repo-maintenance`                  |
| GitHub Issue/PR / `gh`                       | `github`                            |
| GitHub Actions YAML only                     | `github-actions`                    |
| Generic loop checker (not a domain)          | `loop`                              |
| Review/markdown/docs authoring with no forge | `common`                            |
| Language stack                               | `go` / `shell-script` / `terraform` |

Loop-capable skills (Interactive + Automation) are a **family**. Cross-cutting envelope, report shape, description triggers, and detect JSON changes MUST follow [Loop-Capable Skills](../docs/explanation/loop-engineering/loop-capable-skills.md) — do not patch a single loop entry skill’s shared contract in isolation.

YAML `description` on those skills MUST mention conversation use first or equally with automation; MUST NOT read as workflow-only.

---

## Loop PR body skills (MUST)

Applies to skills that ship `references/category-pr-body-links.md` (`changelog`, `ci-sweeper`, `docs-updater`, `refactor`, `tech-debt`, `test-gap`, `github-issue-autofix`, `github-pr-revise`). Contract depth: [loop-pr-body-skill-contract](../docs/explanation/loop-engineering/loop-pr-body-skill-contract.md). Enforced by `scripts/self/apm/check_loop_pr_body_contract.sh` (runs in `sync_apm_artifacts.sh loop-contract` and Bats).

| Rule                  | Requirement                                                                                                                                                                                                 |
| --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Reference guide       | `SKILL.md` **MUST** list `references/category-pr-body-links.md`, `assets/pr-body-template.md`, and `assets/pr-body-template-survey.md` in its reference guide — an agent only follows what `SKILL.md` names |
| Link everything       | Repository paths, commit SHAs, and workflow/job targets in Summary and Verification are markdown links per that skill's `category-pr-body-links.md`; a code span is not a link                              |
| Template placeholders | Templates and `common-output-format*.md` mark linkable items with `<linked path>`, `<linked sha>`, `<linked workflow>`, `<linked job>` — **MUST NOT** use a backtick path or an example `org/repo` link     |
| Template rules block  | Each template's leading comment carries the link rule and `Keep the table columns as written` — columns are not renamed, merged, or dropped (docs-updater's one-item bullet exception stays)                |
| Format is not a gate  | Link and column drift is steered by the above, **not** by `check_agent_report.sh` REJECT — a cosmetic miss must not cost a maker retry                                                                      |
| Platform safety net   | `loop-finalize` (`render_pr_body_linkify_agent_text`) links changed-file paths and detected SHAs the agent left unlinked. Maintainer-only: package sources **MUST NOT** rely on it or mention it            |

Comment-posting skills (`github-issue-triage`, `github-pr-review`) have no PR body template, but their comment/review text carries the same links: each ships `references/category-pr-body-links.md` (the file name is shared across loop skills; here it covers comment and review text) and lists it in `SKILL.md`. `github-pr-review` pins line links to a full commit SHA; `github-issue-triage` links `#N`, commits, and existing paths.

Adding a loop skill that ships `category-pr-body-links.md` means adding it to `LOOP_PR_BODY_LINKS_SKILLS` (PR body skills) or `LOOP_COMMENT_LINKS_SKILLS` (comment-posting skills) in the checker.

---

## Redistribution (DIST) — maintainer judgment

Enforce via PR review and this file. **Not** an `agent-skills-review` or `instructions-review` ItemID — those skills run in external repos and must stay generalized.

| In package sources                   | Judgment                                                                                                                                                                                                    |
| ------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **MUST NOT** embed                   | Config-repo paths/trees, internal automation names, maintainer CLI as required steps, Loop platform names for this consumer, single canonical paths for all consumers, large eval corpora in the skill tree |
| **SHOULD** use                       | Portable checklist contracts, in-skill paths, stem cross-links, stable `https://` references                                                                                                                |
| Local-only skills in a consumer repo | Repo-specific rules live in that repo's `AGENTS.md` / `docs/` — not in redistributable package sources                                                                                                      |

Review skills (`agent-skills-review`, `instructions-review`) **MUST** encode generalized checks only.

---

## Release bar (this repository only)

| Rule           | Requirement                                                                                                                                                                                                                                                                   |
| -------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Mock eval      | Verifies contract structure — not production behavior.                                                                                                                                                                                                                        |
| Behavior       | **MUST** be covered by `test/bats/`, `scripts/*/validate.sh`, and/or real executor / `waza run --baseline` in this repo.                                                                                                                                                      |
| Ship decision  | **Mock eval green + repo CI green** before releasing skills from this repository.                                                                                                                                                                                             |
| Eval packaging | **SHOULD** keep a thin harness (`eval.yaml`, task YAMLs); avoid large corpora inside distributable skill trees (E-01 / E-03 — maintainer judgment, not review ItemIDs).                                                                                                       |
| Eval naming    | **MUST** name task files `evals/tasks/<skill-name>-<scenario>.yaml`, and start task `id` with `<skill-name>-`.                                                                                                                                                                |
| Eval contract  | Mock executor echoes the prompt, so mock green does not prove graders match the output contract. Before release, run a real executor (`waza run --baseline`) when SKILL.md or `common-output-format.md` changes, and keep grader strings inside that skill's output contract. |

---

## Validation scripts mirror (MUST)

Edit repo `scripts/<domain>/` only — do not hand-edit skill copies. Transforms: `sync_validate_mirror.sh`.

| Domain         | Mirrored files                             |
| -------------- | ------------------------------------------ |
| `shell-script` | `validate.sh`, `fix_function_doc_order.sh` |
| `terraform`    | `validate.sh`, `check_attr_order.py`       |
| `go`           | `validate.sh`                              |

Redaction patterns follow the same rule: `.github/actions/lib/loop/redact.sh` owns the list and the `ci-sweeper` script `detect_ci_failures.sh` carries a copied function body (`sanitize_log_excerpt`); `test/bats/scripts/redact_patterns_mirror.bats` fails on drift.

Path layout differs only in library import lines and `WORKSPACE_ROOT` depth for `shell-script` `validate.sh` — see `sync_validate_mirror.sh` and [CLAUDE.md § Edit routing](../CLAUDE.md#edit-routing-must).

---

## Hook scripts across targets (MUST)

`*-hooks-claude`, `*-hooks-copilot`, and `*-hooks-cursor` ship the **same** `.apm/hooks/scripts/*.sh` for each hook. Only the hook definition JSON differs per target (event names, keys, and `version` are not interchangeable — see [apm-package-design.md](../docs/explanation/apm-package-design.md)).

| Rule                  | Requirement                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| --------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Byte-identical copies | A script is copy-pasted unchanged into every target package of the same hook family. Never fix or extend one target's copy alone — change one, then copy to all.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| Agent differences     | Handle them inside the script by detecting the agent from the stdin event JSON and branching only the response (block vs warn, output format). Never fork the script.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| Shared event code     | The hook-event helpers are the same text in every hook script, because apm cannot ship a shared library: `truncate_reason_text`, `collapse_reason_for_cursor_display`, `emit_json_with_reason`, and the blocked-state functions (`blocked_state_file`, `clear_blocked_state`, `compute_state_hash`, `is_blocked_state`, `record_blocked_state`). A hook differs through variables it sets in `main` (`HOOK_BLOCK_LIMIT`, `HOOK_SESSION_LIMIT`), never through its own copy of these functions. `report_failure` (agent detection and output formats; `prettier.sh` and `shfmt.sh` (PostToolUse formatters) omit only the `record_blocked_state` call because they have no blocked-state gate). `gitleaks_prompt.sh` and `terraform_fmt.sh` have no event helpers and are exempt. `get_changed_files` differs only in the file scope of its hook. `test/bats/scripts/self/apm/hook_blocked_state.bats` fails when the helpers drift apart. Change a shared helper in every hook script of every package in the same change; never add or alter a helper in a single script (for example a one-off `is_cursor_event` in `review_gate.sh`), or the scripts drift apart. Code specific to one hook (for example `set_review_options` in `review_gate.sh`) is fine. |
| Capability gaps       | When an agent cannot block (for example Copilot `userPromptSubmitted`, whose config-file hook output is dropped), the shared script warns for that agent instead of blocking.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| Enforcement           | `test/bats/scripts/self/apm/hook_gitleaks_prompt.bats` fails when any common-hooks script differs between targets.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |

---

## Pointers (not rules)

| Topic                                 | Document                                                                           |
| ------------------------------------- | ---------------------------------------------------------------------------------- |
| Skill self-containment (all skills)   | This file — [§ Skill design (MUST)](#skill-design-must)                            |
| Skill vs product, automation envelope | [apm-package-design.md](../docs/explanation/apm-package-design.md)                 |
| Loop PR body rules (links, templates) | This file — [§ Loop PR body skills (MUST)](#loop-pr-body-skills-must)              |
| Instruction sync                      | [instructions-sync-workflow.md](../docs/explanation/instructions-sync-workflow.md) |
| Loop platform (this consumer)         | [Loop Engineering](../docs/explanation/loop-engineering/index.md)                  |
| SKILL authoring stems                 | companion `agent-skills` rules; `agent-skills-review` skill                        |
