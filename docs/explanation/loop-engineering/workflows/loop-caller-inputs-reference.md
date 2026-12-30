# Loop Caller Inputs Reference

`workflow_call` inputs for the loop caller reusable workflow `ci-loop-caller.yaml`, passed from thin `on-loop-*.yaml` callers via `with:`. Its `target_scope` input selects what one run covers; both scopes use the `loop-detect` action.

| `target_scope`     | `loop-detect` script | Callers                                                                                                                                          |
| ------------------ | -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `branch` (default) | `lib/detect.sh`      | Branch / PR-head loops (changelog, ci-sweeper, docs-updater, refactor, tech-debt, test-gap, code-review, github-issue-autofix, github-pr-revise) |
| `entity`           | `lib/entity.sh`      | Entity-event loops bound to one Issue / PR (github-issue-triage, github-pr-review)                                                               |

Both scopes share `ci-loop-agent.yaml` for execute and finalize. Inputs below apply to both scopes; the [entity scope](#entity-scope-target_scope-entity) section lists the inputs that `target_scope: entity` ignores and how it differs.

**Status:** Implemented. Callers pass configuration via `with:` on `ci-loop-caller.yaml`.

| Layer                              | Document                                                                                               |
| ---------------------------------- | ------------------------------------------------------------------------------------------------------ |
| Reusable workflow design           | [Loop Caller Reusable Workflow Design](../loop-caller-reusable-design.md)                              |
| Job graph and invariants           | [Loop Caller Workflows Design](../loop-caller-workflows-design.md)                                     |
| Platform branch/finalize semantics | [Multi-Branch Loops — canonical table](../multi-branch-loops-design.md#caller-configuration-canonical) |
| Per-loop behavior                  | [Workflow design docs](#per-loop-design-docs)                                                          |

Keys in `ci-loop-caller.yaml` `inputs` and caller `with:` blocks are **alphabetically ordered** (repository workflow convention).

**Naming rule:** input names are snake_case with the domain first and the attribute last. A prefix names the domain: `agent_` (maker and checker), `detect_` (what detect watches), `finalize_` (landing and post-processing), `pr_` (the PR that finalize creates), `state_` (`.loop/` persistence), `trigger_` (the event that started the run), plus the existing `budget_` and `run_log_`. Only `delivery`, `level`, `loop_name`, and `environment` have no prefix. The same name carries one value through caller inputs, `ci-loop-agent.yaml`, action inputs, prompt keys, and (uppercased) environment variables. Design: [Loop Delivery Plan Design](../../../superpowers/specs/2026-10-17-loop-delivery-plan-design.md).

## How inputs flow

```text
on-loop-*.yaml (with:)
  → ci-loop-caller.yaml
      detect      → loop-detect (detect_env_json forwarded to the detect script)
      ack-trigger → gh api reactions (only when trigger_comment_ack)
      execute     → ci-loop-agent.yaml (matrix)
      record-skip → loop-run-log
```

`target_scope` is forwarded to `loop-detect`. Entity callers (`target_scope: entity`) never set `trigger_comment_ack`, so their `ack-trigger` job is skipped.

## Credentials (via `secrets:`)

Per [GitHub reusable workflow docs](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#using-inputs-and-secrets-in-a-reusable-workflow), credentials use the **`secrets:`** keyword — not `with:`. Do **not** use `secrets: inherit` (locks callee secret names to the caller's names).

| Secret (callee)       | Required | Role                                                                                |
| --------------------- | -------- | ----------------------------------------------------------------------------------- |
| `AGENT_TOKEN`         | yes      | Engine API key. Mapped internally per `agent_engine` input.                         |
| `BOT_APP_CLIENT_ID`   | no       | GitHub App client ID for ruleset-bypass / elevated API (preferred when configured). |
| `BOT_APP_PRIVATE_KEY` | no       | GitHub App private key paired with `BOT_APP_CLIENT_ID`.                             |
| `GH_TOKEN`            | no       | Optional explicit token override. Empty → job `GITHUB_TOKEN` after App attempt.     |

Token minting is **per job** via `loop-resolve-push-token` (same-job step output only), and only in the detect, ack-trigger, record-skip, and finalize jobs: the agent jobs use the read-only `github.token` and never see `BOT_APP_*` or `GH_TOKEN`. Do not pass resolved tokens across jobs via `needs.*.outputs`. Design rationale: [GitHub token resolution](../loop-caller-reusable-design.md#github-token-resolution). Do not declare `workflow_call` secret `GITHUB_TOKEN` / `github_token` (reserved names).

The App token carries only the permissions the job requests through the `loop-resolve-push-token` inputs `permission_contents`, `permission_issues` and `permission_pull_requests` (`read` or `write`, default `read`) and `permission_workflows` (default empty = none; `write` only on the finalize jobs that push allowlisted workflow changes). The job `permissions:` block does not limit an App token.

Callers remap local names explicitly. Optional `with: environment:` lets reusable jobs bind an environment for environment-scoped secrets named like the callee expects (`BOT_APP_*`). Callers cannot set `environment:` on a job that `uses:` a reusable.

When App credentials live only in that environment, every job that mints a token (`detect`, `ack-trigger`, `finalize`, `record-skip`; the agent jobs use the read-only `github.token`) must set `environment:` so `BOT_APP_*` resolve. Without it, mint is skipped and attribution falls back to `github-actions[bot]`. Remapping `MAINTENANCE_BOT_*` from the caller job cannot read environment-scoped values.

Example caller mapping:

```yaml
jobs:
  loop:
    uses: org/repo/.github/workflows/ci-loop-caller.yaml@<sha>
    secrets:
      AGENT_TOKEN: ${{ secrets.AGENT_TOKEN }}
      BOT_APP_CLIENT_ID: ${{ secrets.MAINTENANCE_BOT_APP_CLIENT_ID }}
      BOT_APP_PRIVATE_KEY: ${{ secrets.MAINTENANCE_BOT_APP_PRIVATE_KEY }}
    with:
      environment: default
```

## Branch configuration

Branch-related caller inputs fall into **three roles**. Mixing them up is the most common configuration mistake.

| Role         | Question it answers                                       | `ci-loop-caller` inputs                                                                    | Dogfood (typical)                                                                |
| ------------ | --------------------------------------------------------- | ------------------------------------------------------------------------------------------ | -------------------------------------------------------------------------------- |
| **Watch**    | Which branches / PR heads does detect scan?               | `detect_branch_match`, `detect_branch_match_mode`, `detect_pr_enabled`, `detect_pr_number` | `main`, `glob`, `false` (ci-sweeper: `true`; pr-revise: `true` plus a PR number) |
| **State**    | Where do `.loop/*` commits (state, budget, run-log) land? | `state_branch`, `state_file`                                                               | `main`, (default path)                                                           |
| **Autonomy** | Human review vs GitHub auto-merge on the **bot fix PR**   | `level`                                                                                    | `L2`                                                                             |

Platform semantics (target model, checker baseline): [Multi-Branch Loops Design](../multi-branch-loops-design.md#branch-roles-and-fix-direction).

### Scope: `detect_pr_number`

Optional. When set, `loop-detect` fetches that open PR via `gh pr view` (does not list up to 50 PRs), drops integration watch targets, and keeps only that PR. Empty or `0` = unset. With `delivery: pr_push`, an unset value makes detect skip with `skip_reason` `pr_number_missing`; run-log records `skipped`. Dogfood: [PR Revise Workflow Design](loop-github-pr-revise-workflow-design.md#domain-detect-environment-detect_env_json).

### Watch: `detect_branch_match` + `detect_branch_match_mode`

`loop-detect` resolves `detect_branch_match` into concrete branch names using `detect_branch_match_mode`:

| `detect_branch_match_mode` | `detect_branch_match` meaning        | Example                                                      |
| -------------------------- | ------------------------------------ | ------------------------------------------------------------ |
| `list`                     | Exact branch names (comma-separated) | `main,develop` → scan those two only                         |
| `glob` (default)           | Patterns matched against `origin/*`  | `main` → `main`; `release/*` → all matching release branches |
| `regex`                    | Extended regex per pattern           | `^release/.*`                                                |

When `detect_branch_match` is **empty**, detect watches **no integration branch**; there is no fallback to `state_branch`. A branch caller needs `detect_branch_match`, `detect_pr_enabled: true`, or both; otherwise every run has zero targets.

`detect_pr_enabled: true` adds a second watch path: open PR **head** branches (see [Fix direction](#fix-direction-integration-vs-pull_request) below). Does not change where state is stored.

### State: `state_branch` + `state_file`

| Input          | Role                                                                                                                                                                                                                  |
| -------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `state_branch` | Branch for **all** `.loop/*` persistence commits — `state-<loop_name>.json`, budget file, run-log. Required. It stores state only and is not a watch target. Stays on `main` even when fixing `develop` or a PR head. |
| `state_file`   | Optional override for the state JSON path (default `.loop/state-<loop_name>.json`). Does not change which branch receives commits — only the file path.                                                               |

Dogfood sets `detect_branch_match: main` and `state_branch: main` (pr-revise sets `detect_pr_enabled: true` and `state_branch: main`). That matches the usual model: **watch `main` (and optionally other integration branches / PR heads); keep loop metadata on `main`.**

### Level × finalize matrix

`delivery` is required on every loop caller and has no default. It states where the agent output goes. The branch caller accepts these values:

| `delivery`      | Meaning                                                                                        | Usable targets                 | Dogfood                                                                                  |
| --------------- | ---------------------------------------------------------------------------------------------- | ------------------------------ | ---------------------------------------------------------------------------------------- |
| `pr_create`     | Create a new branch and PR (L3: enable auto-merge; draft via `pr_draft`)                       | `integration`, `pull_request`  | changelog, ci-sweeper, docs-updater, refactor, tech-debt, test-gap, github-issue-autofix |
| `pr_push`       | Merge the latest PR head, then push to the existing PR head branch; no new PR                  | `pull_request` only            | github-pr-revise (default; manual dispatch may pick `pr_create`)                         |
| `none`          | The platform delivers nothing                                                                  | all                            | —                                                                                        |
| `issue_comment` | Finalize posts one Issue comment from `message.md` and applies allowlisted labels (L1, L2, L3) | Issue entity (`kind == issue`) | github-issue-triage (L1)                                                                 |
| `pr_review`     | Finalize posts one `COMMENT` review from `review.json` (L2, L3)                                | PR entity (`kind == pr`)       | github-pr-review (L2)                                                                    |
| `issue_create`  | Finalize opens one Issue per new finding in `issues.json` (L2, L3)                             | `integration` only             | code-review (L2)                                                                         |

`log`, `issue`, `notion`, and `open_pr` are no longer accepted.

`loop-detect` (both scopes) derives `pr_auto_merge` once (`level == L3` and `delivery == pr_create`) and export it next to `delivery`. `ci-loop-caller.yaml` passes both to `ci-loop-agent.yaml` unchanged; callers write no expression.

| Mode                         | L2                                    | L3                                                    |
| ---------------------------- | ------------------------------------- | ----------------------------------------------------- |
| `integration` (`pr_create`)  | Bot fix PR → `to.branch`; human merge | Bot fix PR → `to.branch`; **auto-merge**              |
| `pull_request` (`pr_create`) | Bot fix PR → PR head; notify human PR | Bot fix PR → PR head; **auto-merge**; notify human PR |
| `pull_request` (`pr_push`)   | Push to the PR head; no new PR        | Push to the PR head; no auto-merge                    |

L3 **auto-merge** is [GitHub PR auto-merge](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/incorporating-changes-from-a-pull-request/automatically-merging-a-pull-request) on the **bot fix PR** — not direct push to the branch. The human's open PR is not auto-merged.

`delivery: pr_push` has three extra rules, enforced in `lib/loop/delivery.sh`: it requires `detect_pr_enabled: true`, it rejects `detect_branch_match`, and it fails when an integration target appears. Without a PR number, detect skips with `pr_number_missing`.

`delivery: none` makes `loop-finalize` create no PR and deliver nothing. The agent branch is pushed temporarily and deleted in the same finalize run, whatever the verdict. A `finalize_script` may still run. `loop-finalize` always runs at L2/L3; the former `finalize_enabled` flag is removed.

`delivery: issue_comment` and `delivery: pr_review` (entity loops such as [PR Review Workflow Design](loop-github-pr-review-workflow-design.md#finalize-with-delivery-pr_review) and [Issue Triage Workflow Design](loop-github-issue-triage-workflow-design.md)) also create no PR and delete the temporarily pushed agent branch after delivery. Deliver Message in `loop-finalize` posts the message files once, with the loop marker, Meta and the footer. At L1 the agent writes `message.md` and `message_labels.json` to `LOOP_MESSAGE_DIR`, and the `message_json` job output carries them to `finalize-l1`. At L2/L3 `finalize_script` writes `message.md` or `review.json`. Validation rules:

- At L1, `delivery` is `none` or `issue_comment`, and `finalize_script` is rejected.
- At L2/L3, `issue_comment` and `pr_review` require `finalize_script`.
- `finalize_label_allowlist` is allowed only with `issue_comment`, `issue_create` or `pr_review`.
- `issue_create` is L2/L3 only and requires `finalize_script`, a non-empty `finalize_label_allowlist`, and `agent_unchanged_verdict: REJECT`. It targets integration branches only (`delivery.sh` rejects other target kinds and `detect_pr_enabled: true`). L1 and `target_scope: entity` reject it.
- For `issue_create`, `finalize_label_allowlist` lists the labels put on every created Issue and used for the duplicate lookup, so never remove a label from it once Issues exist.
- A caller with `issue_create` never lists a Webhook intake label (`autofix`, `needs-triage`, `triage:needs-info`) in `finalize_label_allowlist` (invariant 10 in [Loop Engineering Design](../loop-engineering-design.md#design-invariants)).
- `loop-detect` with `target_scope: branch` rejects `issue_comment` and `pr_review`, because it emits only `integration` and `pull_request` targets.

`delivery: issue_create` (the code-review loop, see [Loop Code Review Workflow Design](loop-code-review-workflow-design.md)) also creates no PR and deletes the temporarily pushed agent branch. `finalize_script` writes `issues.json`, an array of `{title, body, fingerprint}`. Deliver Message skips a finding when an open or closed Issue carrying every `finalize_label_allowlist` label already holds its marker `<!-- <loop_name>:fp:<hash16> -->`, then opens at most `finalize_issue_limit` Issues. The outcome is `issue_created`, and the state advances on APPROVE even with zero findings. `finalize_outcome_override` is ignored for `issue_create`.

`target_json` is required at every level including L1, because Deliver Message reads the Issue or PR number from `handoff_key`. An empty `target_json` fails `loop-finalize` Parse Target. External callers of `ci-loop-agent.yaml` at L1 must now pass it.

Direct push to an integration branch (the former `git_landing_integration: push`) and the `git_landing_*` inputs are removed. See [Finalize strategy matrix](../loop-engineering-design.md#finalize-strategy-matrix).

### Fix direction: integration vs `pull_request`

Detect builds one `target_json` per watch context. **Execute** checks out `from.branch` / `from.ref`. **Finalize** opens a bot fix PR (`pr_create`) or pushes to the PR head (`pr_push`) at `to.branch` (watched integration branch or PR head), not `state_branch`.

An integration `target_json` also carries `from.since`, the stored `last_sha` of the target (empty on the first run). A `finalize_script` reads it to know the start of the loop range (the code-review `finalize_script` re-verifies each finding against `since..ref`).

```text
integration mode (changelog, docs-updater, ci-sweeper on main)
  watch:  detect_branch_match → checkout main (or develop, release/*, …)
  worktree: from.branch == watched integration branch
  finalize: pr_create → bot fix PR to to.branch
  L2: human merges fix PR
  L3: auto-merge on fix PR
  state: state_branch (main) — separate from fix target

pull_request mode (ci-sweeper, detect_pr_enabled: true)
  watch:  open PR head branch (e.g. hotfix/0001)
  worktree: from.branch == PR head
  finalize: pr_create → bot fix PR to to.branch (PR head, not main)
            (pr_push → push directly to the PR head, no fix PR)
  loop-notify-pr: comment on human PR with fix PR link + summary
  L2: human merges bot fix PR into head branch; then merges human PR
  L3: auto-merge bot fix PR into head branch
  checker diff baseline: base.branch (PR base, e.g. main)
  state: state_branch (main) — separate from fix target
```

| Mode           | Watched branch            | Bot fix PR targets | Human PR notify |
| -------------- | ------------------------- | ------------------ | --------------- |
| `integration`  | `integration:main` (etc.) | `to.branch`        | No              |
| `pull_request` | PR head (`feature/…`)     | PR head branch     | Yes             |

**Summary:** monitored branches and PR heads are **watch targets**; `state_branch` is **metadata only**; fixes and pushes always target the **branch that was watched** (`to.branch`), not `main`, unless `main` itself is the watch target.

### Per-target items (`detect_items`)

With `detect_items: true`, a detect script may return `result.items[]`, each `{key, entity: {kind, number}, context, verifier_context}`. `loop-detect` turns every item into its own target and keeps state per item under `integration:<branch>#<key>`.

- Requires `detect_pr_enabled: false`, `detect_branch_match_mode` `list` or `glob` (`regex` is rejected), and a `detect_branch_match` that is exactly one literal branch name matching `^[a-zA-Z0-9/_.-]+$` (no comma or glob characters).
- The branch-level `integration:<branch>` circuit breaker is not consulted. The per-item breaker and `pending` state apply instead.
- Items are ordered by state `last_run`, oldest first, then capped by `detect_max_targets`.
- Each execute cell passes `target_key` to the run log and to `loop-worktree-setup`, which names the agent branch `<prefix>/<skill>/<YYYYMMDD-HHMMSS>`; the `-<slug>-<hash8>` suffix is appended only for per-item keys (containing `#`), and other keys keep the plain name.
- The `detect` job has `issues: read` so detect scripts can read Issue data.

### Branch-related inputs (complete)

| Input                      | Type    | Role                                                                 | Default                               | Maps to `loop-detect`      |
| -------------------------- | ------- | -------------------------------------------------------------------- | ------------------------------------- | -------------------------- |
| `detect_branch_match`      | string  | Comma-separated patterns / names to watch                            | `""` (no integration watch)           | `detect_branch_match`      |
| `detect_branch_match_mode` | string  | How to interpret `detect_branch_match` patterns                      | `glob`                                | `detect_branch_match_mode` |
| `detect_pr_enabled`        | boolean | Watch open PR heads                                                  | `false`                               | `detect_pr_enabled`        |
| `detect_pr_number`         | number  | Fetch only this PR; drops integration targets                        | unset (`0`)                           | `detect_pr_number`         |
| `detect_priority`          | string  | Order when both integration and PR candidates exist                  | `integration,pull_request`            | `detect_priority`          |
| `level`                    | string  | `L2` human merge on bot fix PR; `L3` GitHub auto-merge on bot fix PR | (required)                            | `level`                    |
| `state_branch`             | string  | `.loop/*` persistence only                                           | (required)                            | `state_branch`             |
| `state_file`               | string  | Override state JSON path                                             | `""` (`.loop/state-<loop_name>.json`) | `state_file`               |

Related but not branch-scoped: `detect_max_targets` (fan-out cap after watch), `detect_pr_denylist` / `detect_pr_bot_allowlist` (PR watch filters).

## Agent and engine

| Input                          | Type   | Description                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | Default (dogfood)                                                 |
| ------------------------------ | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------- |
| `agent_maker_max_budget_usd`   | number | Spend cap in USD for one maker session, the main limit; `agent_maker_max_turns` is the runaway stop. Only `claude` enforces it; other engines log a warning. See [Token Budget Management](../loop-engineering-design.md#token-budget-management)                                                                                                                                                                                                                                                                                                                                                       | `5` (default; no loop overrides it)                               |
| `agent_maker_max_turns`        | number | Max maker agent turns per loop attempt                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | `100` (all loops)                                                 |
| `agent_maker_model`            | string | Maker model ID. Empty = engine default                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | `claude-sonnet-5-6`                                               |
| `agent_maker_effort`           | string | Maker reasoning effort. Only engines with an effort flag (claude) consume it                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            | `medium`                                                          |
| `agent_loop_max_attempts`      | number | Max Agent→Verify retry cycles before finalize records failure                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           | `3`                                                               |
| `agent_checker_instructions`   | string | Caller-owned markdown rubric (`## Criteria for APPROVE` / `REJECT`)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     | Domain-specific                                                   |
| `agent_checker_max_budget_usd` | number | Spend cap in USD for one checker session, the main limit; `agent_checker_max_turns` is the runaway stop. Only `claude` enforces it; other engines log a warning. See [Token Budget Management](../loop-engineering-design.md#token-budget-management)                                                                                                                                                                                                                                                                                                                                                   | `3` (default; no loop overrides it)                               |
| `agent_checker_max_turns`      | number | Max checker agent turns per verification                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                | `100` (all loops)                                                 |
| `agent_checker_model`          | string | Checker model ID                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        | `claude-opus-5-6`                                                 |
| `agent_checker_path_pattern`   | string | Extended regex that picks file paths out of checker text                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                | Per loop                                                          |
| `agent_checker_effort`         | string | Checker reasoning effort. Only engines with an effort flag (claude) consume it                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | `medium`                                                          |
| `agent_engine`                 | string | AI engine: `claude` \| `copilot` \| `codex` \| `cursor`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 | `claude` (required)                                               |
| `agent_branch_prefix`          | string | Worktree branch prefix for the maker (L2/L3). Also the prefix `loop-finalize` accepts when it validates the agent branch name                                                                                                                                                                                                                                                                                                                                                                                                                                                                           | `loop`                                                            |
| `agent_cli_version`            | string | Version of the engine CLI that `loop-execute` installs. Pin it: the CLI runs with the loop credentials (every caller of this repository pins the same version, see [CLI version pinning](loop-code-review-workflow-design.md#cli-version-pinning)). `latest` installs unpinned (a warning is logged). The `cursor` engine ignores it: its installer publishes no version or checksum, so the `version` output is `unpinned`                                                                                                                                                                             | `latest`                                                          |
| `agent_commit_message`         | string | Commit message prefix for loop attempts (L2/L3)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         | `chore: loop-automated update`                                    |
| `level`                        | string | Autonomy: `L1` \| `L2` \| `L3`. Required, no default                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    | Per loop                                                          |
| `agent_maker_skill_name`       | string | Maker skill (e.g. `changelog`). Must match `.agents/skills/<name>/`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     | Per loop                                                          |
| `agent_checker_skill_name`     | string | Checker skill slash-loaded by `loop-execute` (not the maker)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            | `loop-verifier`                                                   |
| `agent_report_check`           | string | Deterministic check applied to the maker report before the LLM checker: `paths` (`### Changes` lists repository paths), `commits` (`### Changes` lists commits; `### Skipped` replaces `### Deferred`), or empty (default) to skip the check. Declared per skill by the caller                                                                                                                                                                                                                                                                                                                          | Per loop (empty = no format check)                                |
| `agent_tool_allowlist`         | string | Newline-separated permission rules the skill needs, in the engine's own syntax (claude: `Bash(gh issue view:*)`). Added after a fixed read-only git baseline (`git diff`, `git log`, `git show`, `git status`); the host repository's `.claude/settings.json` allow rules are not applied in CI. MCP tool calls, `WebFetch`, and `WebSearch` are no longer granted from the host settings — add them here (`mcp__<server>`, `WebFetch`) when a skill needs them. Only `claude` applies these rules — other engines warn and ignore them (see [Engine permission surfaces](#engine-permission-surfaces)) | Per loop (often empty)                                            |
| `agent_tool_denylist`          | string | Newline-separated permission rules the maker must never use, in claude syntax (for example `Agent`). Appended to the fixed deny list of `--disallowedTools`, so they outrank every allow rule. Write a path rule as `Edit(path)`: it covers every file-editing tool, while `Write(path)`, `NotebookEdit(path)` and `MultiEdit(path)` match no call and have no effect (Claude Code permissions documentation). `claude` only and L2/L3 only, in both scopes; `loop-detect` (which receives `agent_engine` for this check) fails closed for any other engine or level                                    | Empty (code-review: `Agent`; refactor: `Edit(.claude/skills/**)`) |

### Engine permission surfaces

Permission rule syntax does not translate between engines, so `loop-execute` never mistranslates `agent_tool_allowlist`. What each engine actually enforces differs:

| Engine    | Host repository config applied                                                                                                                                             | Blanket flag passed                                           |
| --------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| `claude`  | `.claude/settings.json` `deny` / `ask` only (its `allow` stays inactive without workspace trust), plus the fixed baseline, the fixed deny list, and `agent_tool_allowlist` | `--permission-mode acceptEdits` (maker) / `dontAsk` (checker) |
| `cursor`  | `.cursor/cli.json` deny rules; `--force` short-circuits its allow rules                                                                                                    | `--trust`, `--force`                                          |
| `copilot` | none                                                                                                                                                                       | `--allow-all-tools`                                           |
| `codex`   | none — the CLI has no per-tool allowlist                                                                                                                                   | `--auto-approve`                                              |

`claude` does not get workspace trust from `loop-execute`, so `permissions.allow` and `additionalDirectories` from the host `.claude/settings.json` are not used and Claude Code prints a "this workspace has not been trusted" warning on stderr. The host's `deny` and `ask` rules, hooks, `env`, and `.mcp.json` still apply, and a skill's `allowed-tools` takes effect regardless of trust ([Claude Code skills documentation](https://code.claude.com/docs/en/skills)). What a session may run comes from the role's permission mode, the fixed read-only git baseline, `agent_tool_allowlist`, and a fixed deny list: GitHub writes (`gh issue`/`gh pr`/`gh release`/`gh label` mutations and `gh api` with a write method), `git push`, `curl` and `wget`, `env` and `printenv`, `sudo`, and `--output` file writes from `git diff`, `git log`, and `git show`. The deny list is a guard against mistakes, not the enforcement boundary; the boundary is the agent job's read-only token. The other engines are unchanged. The fixed deny list also covers `gh run cancel`/`rerun`, `gh secret`, `gh variable`, and `gh workflow run`. On a persistent self-hosted runner that ran an older version of `loop-execute`, `~/.claude.json` may still hold `hasTrustDialogAccepted` for the workspace, in which case the host `permissions.allow` stays active there; remove that key (or use ephemeral runners) to get the behavior described here. GitHub-hosted runners are not affected.

### How agent configuration reaches execute

Caller inputs that `loop-detect` only echoed now go straight to `ci-loop-agent`. The detect job still owns the values it resolves or computes — `delivery`, `handoff_artifact_name`, `pr_auto_merge`, `run_started_at`, `should_run`, `skip_detail` (to `record-skip` only), `skip_reason`, `state_file`, `target_matrix` — and nothing else passes through it.

| Value                                                                                                                                                                                                                                                       | Path                                                                                                                                                                                                                                                                                                                                                                                                          |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `agent_*`, `environment`, `finalize_commit_paths`, `finalize_issue_limit`, `finalize_label_allowlist`, `finalize_script`, `finalize_outcome_override`, `level`, `loop_name`, `pr_body`, `pr_draft`, `pr_labels`, `pr_title`, `run_log_file`, `state_branch` | caller input → `ci-loop-agent`                                                                                                                                                                                                                                                                                                                                                                                |
| `delivery`, `handoff_artifact_name`, `pr_auto_merge`, `run_started_at`, `should_run`, `skip_reason`, `state_file`, `target_matrix`                                                                                                                          | detect job → `needs.detect.outputs.*` → `ci-loop-agent`. `delivery` and `state_file` enter as caller inputs and come back resolved; `pr_auto_merge` is derived once from `level` and `delivery`; `handoff_artifact_name`, `should_run`, `skip_reason` and `target_matrix` are produced by the detect script; `run_started_at` comes from the detect job's own `Record Run Start` step, not from `loop-detect` |

A domain detect script can change only the second group. It cannot alter the model, effort, turn caps, skill names, or permission rules for the run.

## Platform inputs

Canonical branch/finalize/PR semantics: [Multi-Branch canonical table](../multi-branch-loops-design.md#caller-configuration-canonical).

| Input                       | Type    | Description                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              | Default (dogfood)                                                                                                                                                                                                            |
| --------------------------- | ------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `agent_edit_allowlist`      | string  | Comma-separated globs the maker may edit. Required at L2/L3 (empty is rejected; write `**` for unrestricted); must be empty at L1                                                                                                                                                                                                                                                                                                                                                                                                        | Per loop (`**` in the GitHub loops)                                                                                                                                                                                          |
| `agent_edit_denylist`       | string  | Comma-separated globs the maker must not touch. Optional at L2/L3; must be empty at L1. The platform default (`DEFAULT_EXECUTE_DENYLIST` in `lib/loop/edit_paths.sh`: secret files and private keys, plus agent CLI config that runs code or grants tools) always applies, and a caller value is merged with it, so list only repository paths. `{a,b}` groups are rejected (also in `agent_edit_allowlist`): list each pattern. A leading `/` or a trailing `/` (except `**/`) is rejected; `[` and `]` match literally (`app/[id]/**`) | Empty (platform default); tech-debt adds `src/**,.github/**`; ci-sweeper and refactor add `.apm/packages/*-hooks-*/**`; issue-autofix and pr-revise add `.apm/packages/*-hooks-*/**,.github/actions/**,.github/workflows/**` |
| `agent_edit_target`         | string  | Maker artifact: `fix` \| `report`. Required at L2/L3; must be empty at L1. Not derived from `delivery` (tech-debt uses `pr_create` with `report`)                                                                                                                                                                                                                                                                                                                                                                                        | Per loop (`fix` except code-review, pr-review, tech-debt: `report`)                                                                                                                                                          |
| `agent_unchanged_verdict`   | string  | `APPROVE` \| `REJECT` when the maker produces no file diff. Required at L2/L3 (`REJECT` is mandatory with `delivery: issue_create`); must be empty at L1. Applies in both places that observe an empty result: `loop.sh` after the maker, and the checker when the branch diff against the base is empty. Set `APPROVE` only for a loop whose success state is "no edit"                                                                                                                                                                 | Per loop (`REJECT` in the dogfood L2 loops)                                                                                                                                                                                  |
| `budget_max_runs_per_day`   | number  | Daily run cap keyed by `loop_name` (each matrix cell counts). `.loop/loop-budget.json` overrides when present (ci-sweeper budget file: `50`)                                                                                                                                                                                                                                                                                                                                                                                             | `1`–`20` (caller; budget file may be higher)                                                                                                                                                                                 |
| `budget_max_tokens_per_day` | number  | Daily aggregated token cap                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               | `1000000` (code-review: `8000000`)                                                                                                                                                                                           |
| `delivery`                  | string  | Required, no default. Where the agent output goes: `none` \| `pr_create` \| `pr_push` \| `issue_comment` \| `issue_create` \| `pr_review` (not passed to skills). Drives push, PR creation, state mode, and outcome in `loop-finalize`. See [Level × finalize matrix](#level--finalize-matrix)                                                                                                                                                                                                                                           | Per loop                                                                                                                                                                                                                     |
| `detect_branch_match`       | string  | Comma-separated integration branch patterns to watch. Empty = no integration watch; rejected with `pr_push`                                                                                                                                                                                                                                                                                                                                                                                                                              | `main` (pr-revise: unset)                                                                                                                                                                                                    |
| `detect_branch_match_mode`  | string  | How to interpret `detect_branch_match`: `list`, `glob`, or `regex`                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | `glob`                                                                                                                                                                                                                       |
| `detect_env_json`           | string  | JSON object of domain detect-script environment variables (see [Domain detect environment](#domain-detect-environment-detect_env_json))                                                                                                                                                                                                                                                                                                                                                                                                  | `{}`                                                                                                                                                                                                                         |
| `detect_items`              | boolean | Per-target mode. The detect script's `result.items[]` becomes one target per item, keyed `integration:<branch>#<key>`. Requires `detect_pr_enabled: false`, mode `list` or `glob`, and one literal branch name in `detect_branch_match`; see [Per-target items](#per-target-items-detect_items)                                                                                                                                                                                                                                          | `false`                                                                                                                                                                                                                      |
| `detect_max_targets`        | number  | Max targets per cron tick after priority filters                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         | `3`                                                                                                                                                                                                                          |
| `detect_pr_bot_allowlist`   | string  | Comma-separated bot logins to include when scanning PRs. Empty = exclude all bots. The bot-author heuristic is a scanning filter only: when `detect_pr_number` names a PR, author provenance never excludes it, while `detect_pr_denylist` tokens (`draft`, `wip_title`, `label:*`) and the fork-head rule still apply (an out-of-scope named PR logs a notice and is not a target)                                                                                                                                                      | `""`                                                                                                                                                                                                                         |
| `detect_pr_denylist`        | string  | PR scan filter tokens: `draft`, `label:<name>`, `wip_title`. Empty: branch scope applies `draft,label:no-loop`; entity scope applies no token. A fork head is always out of scope (`admission_evaluate_pr_scope`), whatever the tokens; a `fork` token is ignored                                                                                                                                                                                                                                                                        | `""` (pr-revise: `label:no-loop`; pr-review: `draft,label:no-loop,label:loop-automation`)                                                                                                                                    |
| `detect_pr_enabled`         | boolean | Watch open PR heads for detect. Required `true` with `pr_push`                                                                                                                                                                                                                                                                                                                                                                                                                                                                           | `false` except ci-sweeper and pr-revise                                                                                                                                                                                      |
| `detect_pr_number`          | number  | Watch only this open PR; `0` = unset. With `pr_push`, unset skips with `pr_number_missing`                                                                                                                                                                                                                                                                                                                                                                                                                                               | pr-revise: from the event / dispatch                                                                                                                                                                                         |
| `detect_priority`           | string  | Target mode priority order (comma-separated)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | `integration,pull_request`                                                                                                                                                                                                   |
| `detect_script`             | string  | Path to domain `detect_*.sh` under the skill package (e.g. `.agents/skills/docs-updater/scripts/detect_changes.sh`). Optional on `ci-loop-caller.yaml`: empty runs the built-in range detect (see [Built-in range detect](#built-in-range-detect)); `target_scope: entity` requires it and fails when it is empty                                                                                                                                                                                                                        | Per loop                                                                                                                                                                                                                     |
| `environment`               | string  | GitHub environment bound by every reusable job that mints a token, so environment-scoped `BOT_APP_*` resolve (see [Credentials](#credentials-via-secrets))                                                                                                                                                                                                                                                                                                                                                                               | `default`                                                                                                                                                                                                                    |
| `finalize_commit_paths`     | string  | Extra state paths that `loop-finalize` may add to its commit; an allowlist for the files `finalize_script` writes. `loop-detect` writes them into the target tree and `loop-finalize` into the checkout from `origin/<state_branch>` before they are read                                                                                                                                                                                                                                                                                | `""`                                                                                                                                                                                                                         |
| `finalize_script`           | string  | Bash script that `loop-finalize` runs once at L2/L3 regardless of `delivery` (for example a ledger or `render_review.sh`). It may update files under the repository root and write message files to `LOOP_MESSAGE_DIR`; it receives `GH_TOKEN` (read-only use), `GITHUB_REPOSITORY` and `LOOP_MESSAGE_DIR`, no Meta block, and not `detect_env_json` values. Required with `issue_comment`, `issue_create` and `pr_review` at L2/L3, rejected at L1                                                                                      | `""`                                                                                                                                                                                                                         |
| `finalize_label_allowlist`  | string  | Newline-separated labels that Deliver Message may add or remove from `message_labels.json`. Allowed only with `delivery: issue_comment`, `issue_create` or `pr_review`; empty ignores `labels` with a warning, and labels outside the list are skipped with a warning. With `issue_create` it is required and means the labels put on created Issues and used for the duplicate lookup                                                                                                                                                   | `""` (triage: its eight triage labels)                                                                                                                                                                                       |
| `finalize_issue_limit`      | number  | Maximum Issues one `delivery: issue_create` run opens. Applied after the duplicate check; findings beyond it are listed in the step summary and dropped. Used only with `issue_create`; must be a positive integer                                                                                                                                                                                                                                                                                                                       | `5` (code-review: `3`)                                                                                                                                                                                                       |
| `finalize_outcome_override` | string  | Explicit finalize outcome (for example `watch`)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | `""`                                                                                                                                                                                                                         |
| `handoff_artifact_suffix`   | string  | Suffix for the handoff artifact name `loop-handoff-<run_id><suffix>` (`A-Z a-z 0-9 . _ -`); both scopes. Set it when one workflow run calls `ci-loop-caller.yaml` several times (matrix), so the artifacts do not collide                                                                                                                                                                                                                                                                                                                | `""`                                                                                                                                                                                                                         |
| `loop_name`                 | string  | Loop identifier: `.loop/state-<loop_name>.json`, budget key, run-log tag. Align caller filename: `on-loop-<loop_name>.yaml`                                                                                                                                                                                                                                                                                                                                                                                                              | Per loop                                                                                                                                                                                                                     |
| `pr_body`                   | string  | Optional static prefix (dogfood: unset). `loop-finalize` puts it first and composes the rest (see [Loop PR Body Skill Contract](../loop-pr-body-skill-contract.md#pr-body-composition-order)).                                                                                                                                                                                                                                                                                                                                           | `""`                                                                                                                                                                                                                         |
| `pr_draft`                  | boolean | Create the finalize PR as a draft when `delivery: pr_create`                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | `false` (issue-autofix: dispatch input)                                                                                                                                                                                      |
| `pr_labels`                 | string  | Comma-separated labels for the created PR (missing labels are created first)                                                                                                                                                                                                                                                                                                                                                                                                                                                             | `loop-automation`                                                                                                                                                                                                            |
| `pr_title`                  | string  | PR title when `delivery` is `pr_create`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | Per loop                                                                                                                                                                                                                     |
| `state_branch`              | string  | Required. Branch for `.loop/*` persistence only; not a watch target                                                                                                                                                                                                                                                                                                                                                                                                                                                                      | `main`                                                                                                                                                                                                                       |
| `state_file`                | string  | Override state JSON path                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 | `.loop/state-<loop_name>.json`                                                                                                                                                                                               |
| `target_scope`              | string  | What one run covers: `branch` (enumerate branches and PRs) \| `entity` (the one Issue or PR entity of the event; `detect_script` required). See [Entity scope](#entity-scope-target_scope-entity)                                                                                                                                                                                                                                                                                                                                        | `branch` (triage, pr-review: `entity`)                                                                                                                                                                                       |
| `trigger_comment_ack`       | boolean | Run the `ack-trigger` job after detect proceeds: posts an `eyes` reaction on each gathered comment (fallback: the trigger comment). Comment webhooks only                                                                                                                                                                                                                                                                                                                                                                                | `false` (pr-revise: `true`)                                                                                                                                                                                                  |

The agent-prefixed inputs for the maker prompt and engine are in [Agent and engine](#agent-and-engine). Dogfood `finalize_*` values are in the [Per-loop design docs](#per-loop-design-docs).

**Four-plane contract:** See [Loop write target & delivery design](../../../superpowers/specs/2026-07-23-loop-write-target-delivery-design.md) and [Loop Delivery Plan Design](../../../superpowers/specs/2026-10-17-loop-delivery-plan-design.md). `level` controls autonomy and whether the agent may edit (L1 never edits; the prompt key `agent_edit_allowed` is derived from it); `agent_edit_target`, `agent_edit_allowlist`, `agent_edit_denylist`, and `agent_unchanged_verdict` shape agent edits, and the prompt carries `agent_edit_target` and `agent_report_file`; `delivery` controls platform finalize (skills do not see `delivery`).

**Readable PR body:** Dogfood callers set `pr_body: ""`; narrative is agent-owned (`## Overview`, `## Summary` tables). See [Loop PR Body Skill Contract](../loop-pr-body-skill-contract.md).

### Optional file-path inputs (supported by `loop-detect`)

| Input          | Description                               | Default                  |
| -------------- | ----------------------------------------- | ------------------------ |
| `budget_file`  | Path to loop budget JSON                  | `.loop/loop-budget.json` |
| `run_log_file` | JSONL run log path for budget aggregation | `.loop/loop-run-log.md`  |

## `loop-detect` input mapping

`ci-loop-caller` inputs map to `loop-detect` action `with:` under the **same name**. The action takes only the inputs below; the other caller inputs go straight to `ci-loop-agent.yaml`.

| `ci-loop-caller` input               | `loop-detect` input                                     |
| ------------------------------------ | ------------------------------------------------------- |
| `agent_edit_allowlist`               | `agent_edit_allowlist`                                  |
| `agent_edit_denylist`                | `agent_edit_denylist`                                   |
| `agent_edit_target`                  | `agent_edit_target`                                     |
| `agent_engine`                       | `agent_engine` (only to validate `agent_tool_denylist`) |
| `agent_maker_instructions`           | `agent_maker_instructions`                              |
| `agent_maker_skill_name`             | `agent_maker_skill_name`                                |
| `agent_tool_denylist`                | `agent_tool_denylist` (validated)                       |
| `agent_unchanged_verdict`            | `agent_unchanged_verdict`                               |
| `budget_file`                        | `budget_file`                                           |
| `budget_max_runs_per_day`            | `budget_max_runs_per_day`                               |
| `budget_max_tokens_per_day`          | `budget_max_tokens_per_day`                             |
| `delivery`                           | `delivery`                                              |
| `detect_branch_match`                | `detect_branch_match`                                   |
| `detect_branch_match_mode`           | `detect_branch_match_mode`                              |
| `detect_env_json`                    | `detect_env_json`                                       |
| `detect_items`                       | `detect_items`                                          |
| `detect_max_targets`                 | `detect_max_targets`                                    |
| `detect_pr_bot_allowlist`            | `detect_pr_bot_allowlist`                               |
| `detect_pr_denylist`                 | `detect_pr_denylist`                                    |
| `detect_pr_enabled`                  | `detect_pr_enabled`                                     |
| `detect_pr_number`                   | `detect_pr_number`                                      |
| `detect_priority`                    | `detect_priority`                                       |
| `detect_script`                      | `detect_script`                                         |
| `finalize_commit_paths`              | `finalize_commit_paths`                                 |
| `finalize_issue_limit`               | `finalize_issue_limit` (validated)                      |
| `finalize_label_allowlist`           | `finalize_label_allowlist` (validated)                  |
| `finalize_script`                    | `finalize_script` (validated)                           |
| `handoff_artifact_suffix`            | `handoff_artifact_suffix`                               |
| `level`                              | `level`                                                 |
| `loop_name`                          | `loop_name`                                             |
| `run_log_file`                       | `run_log_file`                                          |
| `state_branch`                       | `state_branch`                                          |
| `state_file`                         | `state_file`                                            |
| `target_scope`                       | `target_scope`                                          |
| _(via `secrets.GH_TOKEN` + resolve)_ | `github_token` (action; resolved in-job)                |

The detect action validates the `level` / `delivery` / `agent_edit_*` / `agent_unchanged_verdict` combination.

Domain-specific detect script variables use `detect_env_json` keys (not `loop-detect` inputs). The state branch reaches the detect script as the environment variable `STATE_BRANCH`.

## Prompt inputs (caller-facing)

Thin `on-loop-*.yaml` callers configure prompts with **two multiline strings** on `ci-loop-caller.yaml`:

| Input                        | Role                                            | Assembled by                                                                                        |
| ---------------------------- | ----------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| `agent_maker_instructions`   | Domain maker task                               | `loop-detect` → `matrix_build_prompt_text` → `matrix.target.prompt` → `ci-loop-agent` `prompt_text` |
| `agent_checker_instructions` | Domain APPROVE/REJECT rubric                    | Passed through to `loop-execute` `## Task` section                                                  |
| `agent_checker_skill_name`   | Generic checker skill (default `loop-verifier`) | `loop-execute` slash-loads skill; INITIAL/REGRESSION scaffolding is **not** caller-configurable     |

Do **not** configure `prompt_verifier_*`, `prompt_implementer_feedback`, or `prompt_file` on callers — those are `loop-execute` internals (not exposed on `ci-loop-agent`).

## Built-in range detect

An empty `detect_script` on `ci-loop-caller.yaml` (or `loop-detect`) makes `loop-detect` run `lib/internal/range_detect.sh` instead of a domain script. With `target_scope: entity`, `detect_script` is required.

| Step            | Behavior                                                                                                                                                  |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Range           | Changed files between the stored `last_sha` and `HEAD`. The paths `.loop/`, the resolved `state_file` and the `run_log_file` are excluded by git pathspec |
| No changed file | `{"skip": true}`; the run ends as a skip                                                                                                                  |
| Changed files   | `skip: false`, `result` with `since`, `head`, `changed_count`, and `verifier_context` holding `<since>..<head>` plus up to 100 changed file paths         |
| Unsafe path     | The loop runs with a range-only `verifier_context` (no file list)                                                                                         |
| Git failure     | The detect phase fails                                                                                                                                    |
| Unreachable SHA | When the stored `last_sha` no longer exists, the range falls back to `HEAD~10`. Only this case falls back                                                 |

## Detect permissions

See [Loop Caller Reusable Workflow Design — Detect permissions](../loop-caller-reusable-design.md#detect-permissions). Branch/PR thin callers and entity-event callers both `uses:` **`ci-loop-caller.yaml`**; entity-event callers set `target_scope: entity`. Both scopes use one job-permission set, and every `on-loop-*` caller grants at least what the reusable's jobs declare (`test/bats/github-actions/loop-caller-parity.bats` pins it).

| Job / scope                             | Permissions                                                              |
| --------------------------------------- | ------------------------------------------------------------------------ |
| `ci-loop-caller` `detect` (both scopes) | `actions: read`, `contents: read`, `issues: read`, `pull-requests: read` |
| Thin caller workflow                    | execute baseline + `actions: read`                                       |

Loop behavior (git-only vs `detect_pr_enabled` vs `gh run list`) is selected by caller `with:` (`detect_script`, `detect_pr_enabled`, `detect_env_json`) — not by choosing a different reusable workflow file.

## Entity scope (`target_scope: entity`)

`ci-loop-caller.yaml` with `target_scope: entity` binds one GitHub entity event (Issue / PR) instead of scanning branches: `loop-detect` runs `lib/entity.sh`, which runs `detect_script` once and builds a single-element `target_matrix`. Execute and finalize reuse `ci-loop-agent.yaml` as in branch scope. Used by `on-loop-github-issue-triage.yaml` and `on-loop-github-pr-review.yaml`; `example/on-ci-loop-caller-entity.yaml` is the consumer template. The detect job timeout is 10 minutes (30 in branch scope).

### Inputs ignored in entity scope

Branch-watch, PR-scan and branch-only finalize inputs have no effect when detect is bound to a single entity:

`detect_branch_match`, `detect_branch_match_mode`, `detect_items`, `detect_max_targets`, `detect_pr_bot_allowlist`, `detect_pr_enabled`, `detect_pr_number`, `detect_priority`, `finalize_issue_limit`

`agent_tool_denylist` is not ignored: `lib/entity.sh` validates it as in branch scope. `trigger_comment_ack` and, at L2/L3, `finalize_commit_paths` also work as in branch scope.

### Entity-scope behavior of `detect_pr_denylist`

Different from the branch-scope scan filter: in entity scope it lists the PR scope tokens (`draft`, `wip_title`, `label:<name>`) that the admission gate applies to the `result.gate.pr_scope` facts a detect script reports (`admission_evaluate_pr_scope`). A PR with a bot author is out of scope, and a fork head is always refused (`head_untrusted`), whatever the tokens. Unlike `detect_pr_number` on `ci-loop-caller`, an explicit PR number (`workflow_dispatch`) does not bypass the bot-author rule here: a Bot-authored PR stays out of scope until a person reviews it by other means. Empty (the default) applies no token in entity scope; a detect script that reports no `pr_scope` (triage, autofix) is not affected. `on-loop-github-pr-review.yaml` sets `draft,label:no-loop,label:loop-automation`.

### Entity-specific behavior

Entity scope has no per-caller defaults for `delivery` or `level`; both are required, as on `ci-loop-caller`. The `agent_edit_*` and `agent_unchanged_verdict` inputs follow the same `level`-keyed rule: required at L2/L3, empty at L1.

| Loop                | `level` | `delivery`      | `agent_edit_*` / `agent_unchanged_verdict`                                                   |
| ------------------- | ------- | --------------- | -------------------------------------------------------------------------------------------- |
| github-issue-triage | `L1`    | `issue_comment` | none set                                                                                     |
| github-pr-review    | `L2`    | `pr_review`     | `agent_edit_allowlist: "**"`, `agent_edit_target: report`, `agent_unchanged_verdict: REJECT` |

An L1 loop that edited nothing is behaving correctly, so triage sets none of the edit inputs and L1 outcomes without a diff are `unchanged`.

`handoff_artifact_suffix` (default `""`, both scopes) is appended to the handoff artifact name, giving `loop-handoff-<run_id><suffix>` (`loop-handoff-<run_id>` when empty). `.github/actions/loop-detect/lib/handoff_name.sh` builds the name and publishes it as the handoff step output. Allowed characters: `A-Z a-z 0-9 . _ -`. Set it when one workflow run calls `ci-loop-caller.yaml` several times (for example a matrix over Issue numbers), so their artifacts do not collide.

## Domain detect environment (`detect_env_json`)

JSON object string forwarded to `loop-detect` (both scopes), which passes it to the detect script process only (`env KEY=VALUE bash <detect_script>`). The rest of the detect step, later steps, and `GITHUB_ENV` never see it. Keys use **detect-script env names** (for example `CHANGELOG_*`, `CI_SWEEPER_*`). Empty object `{}` when no domain env is required.

Validation (`.github/actions/loop-detect/lib/internal/detect_env.sh`): keys match `^[A-Z_][A-Z0-9_]*$`; reserved names (`GITHUB_*`, `RUNNER_*`, `INPUT_*`, `GIT_*`, `GH_*`, `BASH_*`, `LD_*`, `SSL_*`, `CURL_*`, `*_PROXY`, `PATH`, `HOME`, `TMPDIR`, `IFS`, `NODE_OPTIONS`, `SHELL`, ...) and names already set in the environment are rejected; values must be scalars without CR or LF; entries with an empty or `null` value are skipped.

Each detect script normalizes these keys at startup via `configure_detect_environment` (defaults, `./` stripping). Detect CLI stays `--scope` / `--since` for `loop-detect`, so it can invoke every domain script uniformly. The `test-gap`, `tech-debt`, `docs-updater`, and `refactor` detect scripts also accept `--paths <comma-separated paths or globs>` (matching rules: `repo_path_in_scope` in `scripts/lib/repo_paths.sh`); interactive runs use it to limit the output to a user-named scope, and `loop-detect` does not pass it.

`GH_TOKEN` is **not** passed via `detect_env_json` — pass optional `secrets.GH_TOKEN` on the reusable; each job resolves App → `GH_TOKEN` → job `GITHUB_TOKEN` via `loop-resolve-push-token` (no `GITHUB_TOKEN` fallback when the App mint fails).

**Per-loop keys and dogfood values** are documented under `### Domain detect environment` in each workflow design doc (not duplicated here).

| Loop                 | Domain env section                                                                                                                  |
| -------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| changelog            | [Changelog — Domain detect environment](loop-changelog-workflow-design.md#domain-detect-environment-detect_env_json)                |
| ci-sweeper           | [CI Sweeper — Domain detect environment](loop-ci-sweeper-workflow-design.md#domain-detect-environment-detect_env_json)              |
| docs-updater         | [Docs Updater — Domain detect environment](loop-docs-updater-workflow-design.md#domain-detect-environment-detect_env_json)          |
| refactor             | [Refactor — Domain detect environment](loop-refactor-workflow-design.md#domain-detect-environment-detect_env_json)                  |
| tech-debt            | [Report Tech Debt — Domain detect environment](loop-tech-debt-workflow-design.md#domain-detect-environment-detect_env_json)         |
| test-gap             | [Test Gap — Domain detect environment](loop-test-gap-workflow-design.md#domain-detect-environment-detect_env_json)                  |
| github-issue-triage  | [Issue Triage — Domain detect environment](loop-github-issue-triage-workflow-design.md#domain-detect-environment-detect_env_json)   |
| github-issue-autofix | [Issue Autofix — Domain detect environment](loop-github-issue-autofix-workflow-design.md#domain-detect-environment-detect_env_json) |
| github-pr-review     | [PR Review — Domain detect environment](loop-github-pr-review-workflow-design.md#domain-detect-environment-detect_env_json)         |
| github-pr-revise     | [PR Revise — Domain detect environment](loop-github-pr-revise-workflow-design.md#domain-detect-environment-detect_env_json)         |

## Legacy `env` name mapping

| Legacy caller `env`                                                                             | `ci-loop-caller` input                                           |
| ----------------------------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| `AGENT_*`, `DEFAULT_ENGINE`, `DEFAULT_LEVEL`, `AGENT_MAKER_SKILL_NAME`                          | `agent_*` (`agent_engine` for the engine, `level` for the level) |
| `DEFAULT_BASE_BRANCH`, `LOOP_STATE_PUSH_BRANCH`                                                 | `state_branch`                                                   |
| `LOOP_ALLOWLIST`                                                                                | `agent_edit_allowlist`                                           |
| `LOOP_BUDGET_MAX_RUNS_PER_DAY`                                                                  | `budget_max_runs_per_day`                                        |
| `LOOP_BUDGET_MAX_TOKENS_PER_DAY`                                                                | `budget_max_tokens_per_day`                                      |
| `LOOP_DENYLIST`                                                                                 | `agent_edit_denylist`                                            |
| `LOOP_DETECT_SCRIPT`                                                                            | `detect_script`                                                  |
| `LOOP_INFER_FILES_PATTERN`                                                                      | `agent_checker_path_pattern`                                     |
| `LOOP_INTEGRATION_BRANCHES`                                                                     | `detect_branch_match`                                            |
| `LOOP_BRANCH_MATCH`                                                                             | `detect_branch_match_mode`                                       |
| `LOOP_MAX_TARGETS_PER_SCHEDULE`                                                                 | `detect_max_targets`                                             |
| `LOOP_NAME`                                                                                     | `loop_name`                                                      |
| `LOOP_NO_CHANGES_VERDICT`                                                                       | `agent_unchanged_verdict`                                        |
| `LOOP_PR_*`, `LOOP_PROMPT_INSTRUCTIONS`, `LOOP_IMPLEMENTER_INSTRUCTIONS`, `LOOP_PULL_REQUESTS`  | `pr_*`, `agent_maker_instructions`, `detect_pr_enabled`          |
| `prompt_instructions` (deprecated workflow input)                                               | `agent_maker_instructions`                                       |
| `skill_name` (deprecated workflow input)                                                        | `agent_maker_skill_name`                                         |
| `verifier_skill_name` (deprecated workflow input)                                               | `agent_checker_skill_name`                                       |
| `CHANGELOG_*`, `CI_SWEEPER_*`, `DOCS_UPDATER_*`, `TECH_DEBT_*`, `REFACTOR_*`, `PR_*`, `ISSUE_*` | `detect_env_json` keys (per-loop tables in workflow design docs) |
| `DOMAIN_PERSISTENCE_SCRIPT`                                                                     | `finalize_script`                                                |

## Per-loop design docs

| Loop                 | Design doc                                                                    | Caller workflow                                             |
| -------------------- | ----------------------------------------------------------------------------- | ----------------------------------------------------------- |
| changelog            | [Changelog Workflow Design](loop-changelog-workflow-design.md)                | `on-loop-changelog.yaml`                                    |
| ci-sweeper           | [CI Sweeper Workflow Design](loop-ci-sweeper-workflow-design.md)              | `on-loop-ci-sweeper.yaml`                                   |
| docs-updater         | [Docs Updater Workflow Design](loop-docs-updater-workflow-design.md)          | `on-loop-docs-updater.yaml`                                 |
| refactor             | [Refactor Workflow Design](loop-refactor-workflow-design.md)                  | `on-loop-refactor.yaml`                                     |
| tech-debt            | [Report Tech Debt Workflow Design](loop-tech-debt-workflow-design.md)         | `on-loop-tech-debt.yaml`                                    |
| test-gap             | [Test Gap Workflow Design](loop-test-gap-workflow-design.md)                  | `on-loop-test-gap.yaml`                                     |
| github-issue-triage  | [Issue Triage Workflow Design](loop-github-issue-triage-workflow-design.md)   | `on-loop-github-issue-triage.yaml` (`target_scope: entity`) |
| github-issue-autofix | [Issue Autofix Workflow Design](loop-github-issue-autofix-workflow-design.md) | `on-loop-github-issue-autofix.yaml`                         |
| github-pr-revise     | [PR Revise Workflow Design](loop-github-pr-revise-workflow-design.md)         | `on-loop-github-pr-revise.yaml`                             |
| github-pr-review     | [PR Review Workflow Design](loop-github-pr-review-workflow-design.md)         | `on-loop-github-pr-review.yaml` (`target_scope: entity`)    |
| code-review          | [Loop Code Review Workflow Design](loop-code-review-workflow-design.md)       | `on-loop-code-review.yaml`                                  |

## References

- [Loop Caller Reusable Workflow Design](../loop-caller-reusable-design.md)
- [Loop Caller Workflows Design](../loop-caller-workflows-design.md)
- [Specification](../../../reference/specification.md)
