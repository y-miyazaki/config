# Multi-Branch Loops Design

Platform architecture for Loop Engineering loops that act on more than one branch (and ref).

**Scope:** target model, caller `env` contract, state, attempt accounting, `loop-detect` orchestration.  
**Out of scope:** GitHub Actions YAML job layout — see [Loop Caller Workflows Design](loop-caller-workflows-design.md). Per-loop behavior — see [Workflow designs](#workflow-design-documents).

| Document                                                        | Role                                                 |
| --------------------------------------------------------------- | ---------------------------------------------------- |
| [Loop Engineering Design](loop-engineering-design.md)           | Invariants, Phase Contract, finalize strategy matrix |
| [Loop Caller Workflows Design](loop-caller-workflows-design.md) | Shared `on-loop-*.yaml` shell                        |
| [Specification](../../reference/specification.md)               | Action I/O, detect script contract, outcome enum     |

## Problem

Phase 0 loops assume **one branch per run**: detect polls `main` only; execute/finalize ignore `head_branch` in detect JSON.

Two **independent**, caller-configurable capabilities:

| Capability               | Example                                                                | Typical loops                |
| ------------------------ | ---------------------------------------------------------------------- | ---------------------------- |
| **Integration branches** | Drift or CI on `main`, `develop`, `release/*` → fix **to** that branch | `docs-updater`, `ci-sweeper` |
| **Pull request heads**   | CI fails on open PR → fix **on PR branch**                             | `ci-sweeper`                 |

## Design Goal

| Loop             | Integration branches | Pull requests        |
| ---------------- | -------------------- | -------------------- |
| **docs-updater** | Default on           | Default off          |
| **ci-sweeper**   | Configurable         | Configurable         |
| **Future loops** | Same target contract | Same target contract |

## Caller Configuration (canonical)

Defined here only. Other docs link to this section.

`ci-loop-caller` workflow inputs map to these `loop-detect` environment variables — see [Loop Caller Inputs Reference](workflows/loop-caller-inputs-reference.md#branch-configuration).

| Variable                   | `ci-loop-caller` input     | Description                                                                                                                                                                                                                   | Default / empty            |
| -------------------------- | -------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------- |
| `DETECT_BRANCH_MATCH`      | `detect_branch_match`      | Comma-separated branch patterns. Empty = no integration targets (the state branch is not watched implicitly). Rejected with `delivery: pr_push`.                                                                              | `""`                       |
| `DETECT_PR_ENABLED`        | `detect_pr_enabled`        | `true` / `false`. Watch open PR heads.                                                                                                                                                                                        | `false`                    |
| `DETECT_PR_NUMBER`         | `detect_pr_number`         | When set, fetch that open PR only and skip integration watch (comment loops).                                                                                                                                                 | `""`                       |
| `DETECT_BRANCH_MATCH_MODE` | `detect_branch_match_mode` | `list` \| `glob` \| `regex`.                                                                                                                                                                                                  | `glob`                     |
| `DETECT_PRIORITY`          | `detect_priority`          | Cron mode order. Overridden by [trigger-aware priority](#trigger-aware-priority).                                                                                                                                             | `integration,pull_request` |
| `LOOP_SCOPED_HEAD_BRANCH`  | (env / future input)       | When set, detect enumerates only this integration branch or PR head. `workflow_run` dogfood derives from event head.                                                                                                          | `""` (scan all)            |
| `DEFAULT_LEVEL`            | `level`                    | `L1` \| `L2` \| `L3`. L3 + `delivery: pr_create` → GitHub auto-merge on bot fix PR. [Single level switch](#single-level-switch).                                                                                              | `L2`                       |
| `DETECT_PR_DENYLIST`       | `detect_pr_denylist`       | PR scan filter tokens (`draft`, `label:<name>`, `wip_title`) — see [CI Sweeper Workflow](workflows/loop-ci-sweeper-workflow-design.md#pr-exclusion-detect_pr_denylist). Fork heads are refused by the gate, not by this list. | `draft,label:no-loop`      |
| `DETECT_PR_BOT_ALLOWLIST`  | `detect_pr_bot_allowlist`  | Bot logins to include **while scanning**. Empty = all bots excluded. Not applied when `DETECT_PR_NUMBER` names the PR.                                                                                                        | `""`                       |
| `DETECT_MAX_TARGETS`       | `detect_max_targets`       | Max targets per cron tick (fan-out cap).                                                                                                                                                                                      | `3`                        |
| `STATE_BRANCH`             | `state_branch`             | Branch for `.loop/*` persistence commits and state migration fallback. Required; never watched unless matched by `detect_branch_match`.                                                                                       | (none)                     |

`.loop/*` metadata is **always centralized** on `state_branch` (typically `main`), aligned with [cobusgreyling loop-engineering](https://github.com/cobusgreyling/loop-engineering). Fix PRs may target other branches; state does not follow `target.to.branch`.

### Env validation

| Condition              | `skip_reason`   |
| ---------------------- | --------------- |
| Invalid config / regex | `config_error`  |
| Both modes disabled    | `no_changes`    |
| Fan-out cap            | `target_budget` |
| Daily cap              | `budget`        |
| Open pending fix PR    | `pending_pr`    |

## Single level switch

`DEFAULT_LEVEL` is **not** split per mode (intentional). One autonomy posture per loop name. Workaround for mixed needs: two caller workflows, same skill, different `env`.

## Trigger-aware priority

| Trigger        | Order / scope                                                                                          |
| -------------- | ------------------------------------------------------------------------------------------------------ |
| `schedule`     | `LOOP_PRIORITY` — integration before pull_request; scan all resolved watch targets                     |
| `workflow_run` | **Enumerate only** the failed `head_branch`: matching open PR if any, else matching integration branch |

`workflow_run` scoping is enforced in `loop-detect` via `LOOP_SCOPED_HEAD_BRANCH` (explicit) or, for ci-sweeper dogfood, `CI_SWEEPER_WORKFLOW_RUN_ID` + `CI_SWEEPER_EVENT_HEAD_BRANCH` (stable event head — not the per-scan rewritten `CI_SWEEPER_HEAD_BRANCH`). Domain detect scripts still apply branch-mismatch guards as defense in depth.

`workflow_run` is enabled for dogfood `ci-sweeper` after the [ops checklist](workflows/loop-ci-sweeper-workflow-design.md#workflow_run-operational-checklist). Other loops stay schedule / `workflow_dispatch` until their checklist passes.

## `loop-detect` orchestration

`loop-detect` owns platform enumeration and checkout. The caller **never** re-invokes the detect script.

```text
loop-detect
  1. Read LOOP_* + state (targets map)
  2. Pin DETECT_SCRIPT to an absolute path in the trusted checkout, then snapshot the state file and run log from `origin/<state_branch>` (see [Trusted ref](#trusted-ref))
  3. Resolve integration branch list (glob/regex)
  4. Optionally enumerate open PRs (LOOP_PULL_REQUESTS); admission_evaluate_pr_scope decides each PR's scope once, before any
     checkout: a fork head (or an unknown origin), a denylisted PR and a bot-authored PR are not targets
  5. Apply trigger scope (LOOP_SCOPED_HEAD_BRANCH / LOOP_SCOPED_PR_NUMBER / workflow_run event head) → drop non-matching targets
  6. For each remaining scan context:
       a. check the target out in the target tree (a separate worktree; the trusted checkout never switches)
       b. write the state paths (state file, run log, finalize_commit_paths) into the target tree from origin/<state_branch>
       c. invoke the pinned detect_script with the target tree as its working directory
       d. if not skip: build candidate (target_json, result, prompt, verifier_context)
  7. Apply LOOP_PRIORITY + LOOP_MAX_TARGETS_PER_SCHEDULE
  8. Write loop-handoff artifact (full result + verifier_context per key)
  9. Output slim target_matrix (JSON array; handoff_key per cell, no inlined result)
```

Execute and finalize jobs use **matrix fan-out** over `target_matrix` — one cell per target, parallel with per-target `concurrency.group`.

Detect scripts scan **only the current context**: their working directory is the target tree, a separate worktree that holds the branch or ref `loop-detect` checked out. The **script** and its libraries always come from the pinned path in the trusted checkout, which never switches to a target, so a PR head cannot run its own copy of them. A detect script therefore resolves what it sources from its own file location (`SCRIPT_DIR`), never from the working directory or `git rev-parse --show-toplevel`: both point into the target tree, which for a PR is the PR head's content. Reading the target's files as data is the point; sourcing or running them is not allowed.

### Trusted ref

A job that holds a write token (both `detect` jobs, both `record-skip` jobs, `finalize-l1`, `finalize-l2`) must not run code that a PR author controls. On a `pull_request*` event the default checkout is the PR merge ref, so these jobs check out `inputs.state_branch` instead (`ref: ${{ startsWith(github.event_name, 'pull_request') && inputs.state_branch || '' }}`). Other events keep their default ref, which is already the default branch or a ref a maintainer chose. The read-only agent jobs keep the event ref because the maker edits it.

Each kind of data has one source and one owner:

| Data                                                                       | Source                  | Owner                                                                                                                                                                               |
| -------------------------------------------------------------------------- | ----------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Code that runs with a write token (scripts, libraries) and the budget file | The trusted checkout    | The checkout `ref` expression in this section; nothing switches that checkout to a target (the `pr_push` landing merge runs in a separate worktree too)                             |
| State (state file, run log, `finalize_commit_paths` ledgers)               | `origin/<state_branch>` | `lib/loop/state_snapshot.sh` (`state_snapshot_from_branch`, `state_snapshot_materialize`)                                                                                           |
| Target content (an integration branch or a PR head)                        | The target tree         | `lib/loop/target_tree.sh` (`target_tree_resolve`, `target_tree_checkout`)                                                                                                           |
| Whether a PR head may run at all                                           | The admission gate      | `admission_evaluate_head` in `.github/actions/loop-detect/lib/internal/admission.sh`, applied once per PR by `admission_evaluate_pr_scope`: same-repository heads only, forks never |

`loop-detect` checks targets out only in the target tree and writes the state paths into it from the state branch before the detect script runs, so a ledger copy on a PR head is never read. With `target_scope: entity`, `loop-detect` reads the state file and the run log from the snapshot. `loop-finalize` writes `finalize_commit_paths` from the state branch before the finalize hook and reads the state file through the snapshot (`write_state.sh`), never from the checked-out tree. The state commit starts from the state branch commit those paths came from, so a job checkout older than the ledger does not block it. `loop-worktree-setup` resolves the agent's starting commit with the same `target_tree_resolve`. `loop-run-log` checks out the state branch tip before it appends and pushes. Branch names, the loop name, the state file path and other state paths are validated by one definition, `lib/loop/check_names.sh`.

## Target Model (from / to)

```json
{
  "mode": "integration",
  "key": "integration:main",
  "from": { "branch": "main", "ref": "abc123" },
  "to": { "branch": "main" }
}
```

```json
{
  "mode": "pull_request",
  "key": "pull_request:42",
  "from": { "branch": "feature/auth", "ref": "def456" },
  "to": { "branch": "feature/auth", "pr_number": 42 },
  "base": { "branch": "main" }
}
```

| Field                  | Description                                                     |
| ---------------------- | --------------------------------------------------------------- |
| `mode`                 | `integration` \| `pull_request`                                 |
| `key`                  | State key: `integration:<branch>` or `pull_request:<pr_number>` |
| `from` / `to` / `base` | Detect, finalize, checker diff baseline                         |

## Branch roles and fix direction

Three branch roles on callers — detailed tables in [Loop Caller Inputs Reference](workflows/loop-caller-inputs-reference.md#branch-configuration):

| Role         | `ci-loop-caller` input                                                 | Behavior                                                                                      |
| ------------ | ---------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- |
| **Watch**    | `detect_branch_match`, `detect_branch_match_mode`, `detect_pr_enabled` | Detect scans matching integration branches and/or open PR heads                               |
| **State**    | `state_branch`, `state_file`                                           | `.loop/*` persistence commits land on `state_branch`; optional path override via `state_file` |
| **Autonomy** | `level`                                                                | L2: human merge on bot fix PR; L3: GitHub auto-merge on bot fix PR when `delivery: pr_create` |

## Platform Contract: candidates and `target_json`

| Phase        | Role                                                                                                                   |
| ------------ | ---------------------------------------------------------------------------------------------------------------------- |
| **Detect**   | Output `target_matrix` when `should_run=true`. Each cell: `target_json`, `prompt`, `verifier_context`, `result`        |
| **Execute**  | Input one matrix cell; worktree from `from`; `verifier_context` always wired (may be empty)                            |
| **Finalize** | Input same cell + execute outputs; strategy per [finalize matrix](loop-engineering-design.md#finalize-strategy-matrix) |

Recorded in [Specification](../../reference/specification.md).

## Execute and Checker (platform)

| Mode         | Worktree                   | Checker diff baseline |
| ------------ | -------------------------- | --------------------- |
| integration  | `from.ref` @ `from.branch` | `to.branch`           |
| pull_request | `from.ref` @ `from.branch` | `base.branch`         |

`verifier_context`: platform always passes to `loop-execute`. Content is domain-specific (CI logs, detect fact summary). See [Specification](../../reference/specification.md).

## State and Attempt Accounting

### `targets` map

```json
{
  "targets": {
    "integration:main": {
      "last_sha": "abc123",
      "outcome": "pr_created",
      "consecutive_failures": 0,
      "attempt_fingerprint": "sha256:…"
    }
  }
}
```

Field sets differ by loop — see each workflow design doc.

### Per-target state delivery

L2 `pr_create` loops use **merge-gated `pending`**: fix PRs carry domain files only; `loop-finalize` writes `targets[key].pending` to `state_branch` without advancing `last_sha`; `on-loop-state-promote` promotes `pending.sha` → `last_sha` when the fix PR merges.

**Always on `state_branch` (not in fix PRs):** run log, budget, and per-target cursor state — operational metadata, not reviewer-facing.

**On `REJECT`:** finalize still writes target state to `state_branch` (failure accounting without a fix PR).

#### Loop defaults (dogfood)

| Loop           | State delivery                                    |
| -------------- | ------------------------------------------------- |
| `changelog`    | Merge-gated `pending` via `on-loop-state-promote` |
| `docs-updater` | Merge-gated `pending` (same as changelog)         |
| `ci-sweeper`   | Merge-gated `pending`; run ledger for dedupe      |

### State delivery philosophy

**State is not a reviewer-facing deliverable.** `.loop/state-*.json` holds machine cursors (`last_sha`), outcomes, and circuit-breaker counters — analogous to a CI cache key or migration ledger, not to `CHANGELOG.md` or doc fixes. Asking humans to approve state in a PR is a category error.

| Delivery                                                                                                | Verdict                                                                                                                                                                                                                                                        |
| ------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Direct push to `state_branch`** (bot token + branch-protection bypass for `.loop/*`)                  | **Target.** State updates are infrastructure writes, not review gates.                                                                                                                                                                                         |
| **Merge-gated state push** (`pull_request_target` `closed` + `merged` → promote `pending` → `last_sha`) | **Chosen L2 model.** Fix PR is domain-only; state advances on the merge **event**, not because a human approved a state diff.                                                                                                                                  |
| **State-only PR** (auto-merge fallback when direct push blocked)                                        | **External-repo fallback.** Same pattern as run-log PR; not the L2 happy path. Blocked for `advance` + `pr_pushed` (a `pr_create` run records `pending` instead). Humans should not review state in normal operation — configure ruleset bypass when possible. |
| **`pr_push`**                                                                                           | **Platform exception.** Dogfood L3 uses `pr_create` + GitHub auto-merge for integration targets; `pr_push` lands on an existing PR head.                                                                                                                       |

**What matters more than PR vs push is _when_ `last_sha` advances:**

- Pushing state at finalize **before** the fix PR merges → cursor races ahead; rejected fixes are skipped on re-detect. **Wrong** for L2 `pr_create`.
- Advancing `last_sha` **when the fix is accepted** (PR merged, or `pr_push`) → **correct**.

So “state should be pushed, not PR’d” is right for **delivery mechanism**. It is insufficient without **timing**: centralized direct push belongs at **fix acceptance**, not unconditionally at finalize success.

**`git push --force`:** not part of normal loop operation. “強制” here means **bypass the PR gate** (ruleset allowing `github-actions[bot]` to push `.loop/*` to `state_branch`), not rewriting history on every run. Reserve force-push for explicit recovery only.

**Platform direction (chosen):**

1. **L2:** Fix PR carries **domain files only**. On `pull_request_target` `closed` + `merged`, a platform handler **direct-pushes** state to `state_branch` (promote `pending` → `last_sha`). Humans never review or merge state.
2. **L2 + `to.branch != state_branch`:** Same merge hook; state always lands on `state_branch`, not on the fix branch.
3. **`pr_push`:** single atomic push to the existing PR head; no **new fix PR**, no `pending` state cursor.

**Pending cursor:** On `pr_created`, finalize writes `targets[key].pending = { sha, pr, … }` to `state_branch` via direct push **without** advancing `last_sha` (state PR fallback when push is blocked). `on-loop-state-promote` (`pull_request_target` `closed`) promotes `pending.sha` → `last_sha` on merge or clears `pending` when closed without merge (same push / PR-fallback pattern). Promote updates **only** `state_branch` / the repository default branch (or the `state_branch` input) — never open fix-PR heads — so `[skip ci]` state commits cannot pollute a PR HEAD and suppress Actions. Detect blocks on `pending.pr` only while that PR is `OPEN`; `CLOSED` / `MERGED` pending is treated as stale (warn and continue) until promote clears it. Re-open detect therefore still sees the same commits if the fix PR is closed without merge (after stale pending is ignored or cleared).

### Migration

On first Phase 1+ read, if legacy flat `last_sha` exists and `targets` is absent:

1. `loop-detect` (`lib/internal/state.sh` `state_migrate_targets`) copies `last_sha` (and related fields) into `targets["integration:<default_branch>"]`
2. Subsequent writes **omit** flat `last_sha` — `targets` only

### Circuit breaker (per `target.key`)

| Field                  | Role                                                                                                                      |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `attempt_fingerprint`  | workflow run / commit range + failure class                                                                               |
| `consecutive_failures` | ≥3 and `last_run` less than 30 days old → `circuit_breaker` (`skip_reason`); a value that is not a count → `fact_missing` |

`outcome: watch` does **not** increment `consecutive_failures`. CI run-ledger is **secondary** dedupe — see [CI Sweeper Workflow](workflows/loop-ci-sweeper-workflow-design.md#detect-truth-source).

## Cross-Loop Coordination (workflow concurrency)

Scheduled and `workflow_run` loop callers (`on-loop-*.yaml`) and `on-loop-state-promote.yaml` share a workflow-level concurrency group keyed by state branch (e.g. `loop-state-main` when `state_branch: main`). Runs queue with `cancel-in-progress: false` and `queue: max` so detect always sees fresh repository state before execute.

Entity-event callers (Issue / PR comment driven) instead key the group by the entity they act on. Serializing them on `loop-state-main` would queue a reviewer's `@loop` comment behind a 90-minute scheduled agent run, and an event burst would exceed the 100-run `queue: max` limit (excess runs are canceled). Per-entity groups serialize repeat events on the same Issue / PR while leaving different entities parallel. Concurrent `.loop/*` writes from these loops are absorbed by the protected-branch PR fallback in `loop-run-log` / `loop-finalize`.

| Workflow                | `concurrency.group` | Notes                                              |
| ----------------------- | ------------------- | -------------------------------------------------- |
| `on-loop-changelog`     | `loop-state-main`   | Serializes with other loops on same `state_branch` |
| `on-loop-docs-updater`  | `loop-state-main`   | Same                                               |
| `on-loop-ci-sweeper`    | `loop-state-main`   | Same (replaces per-`workflow_run` group)           |
| `on-loop-refactor`      | `loop-state-main`   | Same                                               |
| `on-loop-tech-debt`     | `loop-state-main`   | Same                                               |
| `on-loop-test-gap`      | `loop-state-main`   | Same                                               |
| `on-loop-state-promote` | `loop-state-main`   | Avoids state PR races during loop runs             |

Entity-event callers use per-entity groups (`cancel-in-progress: false`, `queue: max`):

| Workflow                       | `concurrency.group`                 | Keyed by            |
| ------------------------------ | ----------------------------------- | ------------------- |
| `on-loop-github-issue-autofix` | `loop-github-issue-autofix-<issue>` | Issue number        |
| `on-loop-github-issue-triage`  | `loop-github-issue-triage-<issue>`  | Issue number        |
| `on-loop-github-pr-revise`     | `loop-github-pr-revise-<pr>`        | Pull request number |
| `on-loop-github-pr-review`     | `loop-github-pr-review-<pr>`        | Pull request number |

See [Loop Caller Workflows — Concurrency](loop-caller-workflows-design.md#concurrency).

## Implementation Phases

| Phase | Platform deliverable                                                   | Status                                             |
| ----- | ---------------------------------------------------------------------- | -------------------------------------------------- |
| **0** | Single-branch dogfood                                                  | ✅ Done                                            |
| **1** | `target_matrix`; `targets` map; no double detect; workflow concurrency | ✅ Done                                            |
| **2** | `target_json` on execute/finalize; `finalize_script`; `pr_push`        | ✅ Done                                            |
| **3** | Matrix fan-out; shared workflow concurrency (`loop-state-<branch>`)    | ✅ Done                                            |
| **4** | `workflow_run` per loop ops checklist                                  | ✅ Done (ci-sweeper dogfood; other loops TBD)      |
| **5** | L3 integration `push` (opt-in)                                         | Planned                                            |
| **6** | Optional `repository` on target                                        | Future                                             |
| **7** | `ci-loop-caller.yaml` — thin callers + `with:`                         | ✅ Done ([design](loop-caller-reusable-design.md)) |
| **8** | Merge-gated state push (`on-loop-state-promote`)                       | ✅ Done                                            |

Caller/workflow steps: [Loop Caller Workflows Design](loop-caller-workflows-design.md).

### Shared platform checklist (all loops)

Do not copy this list into per-loop workflow designs.

- [x] `detect_branch_match` + per-branch `targets["integration:<branch>"]`
- [x] State: `targets` map only (no flat `last_sha`)
- [x] `target_matrix` through detect → matrix execute/finalize
- [x] Merge-gated state via `on-loop-state-promote.yaml` (`pending` → `last_sha`)
- [x] Readable PR body: agent Overview/Summary + finalize Run Metadata (`render_pr_body.sh`, `loop-notify-pr`)
- [x] Thin `on-loop-*.yaml` via `ci-loop-caller`

## Workflow Design Documents

| Loop                     | Document                                                                                | Caller workflow                     |
| ------------------------ | --------------------------------------------------------------------------------------- | ----------------------------------- |
| **changelog**            | [Changelog Workflow Design](workflows/loop-changelog-workflow-design.md)                | `on-loop-changelog.yaml`            |
| **ci-sweeper**           | [CI Sweeper Workflow Design](workflows/loop-ci-sweeper-workflow-design.md)              | `on-loop-ci-sweeper.yaml`           |
| **docs-updater**         | [Docs Updater Workflow Design](workflows/loop-docs-updater-workflow-design.md)          | `on-loop-docs-updater.yaml`         |
| **tech-debt**            | [Report Tech Debt Workflow Design](workflows/loop-tech-debt-workflow-design.md)         | `on-loop-tech-debt.yaml`            |
| **test-gap**             | [Test Gap Workflow Design](workflows/loop-test-gap-workflow-design.md)                  | `on-loop-test-gap.yaml`             |
| **refactor**             | [Refactor Workflow Design](workflows/loop-refactor-workflow-design.md)                  | `on-loop-refactor.yaml`             |
| **github-issue-triage**  | [Issue Triage Workflow Design](workflows/loop-github-issue-triage-workflow-design.md)   | `on-loop-github-issue-triage.yaml`  |
| **github-issue-autofix** | [Issue Autofix Workflow Design](workflows/loop-github-issue-autofix-workflow-design.md) | `on-loop-github-issue-autofix.yaml` |
| **github-pr-revise**     | [PR Revise Workflow Design](workflows/loop-github-pr-revise-workflow-design.md)         | `on-loop-github-pr-revise.yaml`     |
| **github-pr-review**     | [PR Review Workflow Design](workflows/loop-github-pr-review-workflow-design.md)         | `on-loop-github-pr-review.yaml`     |

Add new loops as `docs/explanation/loop-engineering/workflows/<name>-workflow-design.md` without growing this file.

Shared caller configuration: [Loop Caller Inputs Reference](workflows/loop-caller-inputs-reference.md).

## Decision Summary

| Question                    | Decision                                                                                                        |
| --------------------------- | --------------------------------------------------------------------------------------------------------------- |
| Config                      | Caller `with:` on `ci-loop-caller` ([inputs reference](workflows/loop-caller-inputs-reference.md))              |
| Target shape                | `mode` + from/to/base                                                                                           |
| Branch scan                 | `loop-detect` enumerates + checkout; detect script per context                                                  |
| Fan-out                     | `target_matrix` → execute/finalize matrix                                                                       |
| State persistence           | Direct push to `state_branch` (no state PR); merge-gated `pending` and [philosophy](#state-delivery-philosophy) |
| `loop-pr-ci-healer` package | **No**                                                                                                          |
| Levels                      | Single `DEFAULT_LEVEL`; L2 default                                                                              |
| Bot PRs                     | Excluded; `LOOP_PR_INCLUDE_BOTS` opt-in                                                                         |
| Detect filters              | Stable mechanical only; Skill classifies Watch                                                                  |

## References

- [Loop Engineering Design](loop-engineering-design.md)
- [Loop Caller Workflows Design](loop-caller-workflows-design.md)
- [cobusgreyling loop-engineering](https://github.com/cobusgreyling/loop-engineering)
