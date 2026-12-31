# Loop Caller Workflows Design

Shared GitHub Actions layout for `on-loop-*.yaml` caller workflows.

**Scope:** job graph, `target_matrix` handoff, triggers, concurrency, matrix fan-out, persistence job structure.  
**Out of scope:** domain detect logic — see [workflow designs](multi-branch-loops-design.md#workflow-design-documents). Platform target model — [Multi-Branch Loops Design](multi-branch-loops-design.md).

> **Refactor complete:** Job graph lives in `ci-loop-caller.yaml`; each `on-loop-*.yaml` is a thin caller (`with:` only, no `env:`). See [Loop Caller Reusable Workflow Design](loop-caller-reusable-design.md).

## Files

| Type     | Path                                                  | Role                                           |
| -------- | ----------------------------------------------------- | ---------------------------------------------- |
| Caller   | `.github/workflows/on-loop-<name>.yaml`               | Triggers, concurrency; loop config via `with:` |
| Reusable | `.github/workflows/ci-loop-caller.yaml`               | Shared detect → execute → record-skip          |
| Reusable | `.github/workflows/ci-loop-agent.yaml`                | L1/L2/L3 execute (`loop-execute`)              |
| Actions  | `y-miyazaki/config` `loop-detect`, `loop-finalize`, … | Generic phases                                 |

## Job Graph

Canonical diagram: [Loop Engineering Design — Workflow Architecture Diagram](loop-engineering-design.md#workflow-architecture-diagram). Job names and optional `ack-trigger`: [Loop Caller Reusable Workflow Design](loop-caller-reusable-design.md#jobs).

Handoff-only (not in that diagram):

- `loop-detect` uploads **loop-handoff**; slim `target_matrix` cells carry `target_json`, `prompt`, `handoff_key`.
- Execute downloads the artifact and resolves `result` / `verifier_context` by `handoff_key`.
- `record-skip` runs `loop-run-log` whenever `should_run=false`, whatever the `skip_reason`. Not used for `target_budget` (execute still runs; deferral is informational).

## Detect Job

### Required outputs

| Output                  | Source                                                                                                                                                                                                 |
| ----------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `should_run`            | `loop-detect` — true when `target_matrix` is non-empty                                                                                                                                                 |
| `skip_reason`           | `loop-detect` (both `target_scope` values): a value from the [Specification](../../reference/specification.md#skip_reason-vocabulary) `skip_reason` vocabulary, plus a one-line redacted `skip_detail` |
| `handoff_artifact_name` | `loop-detect` — artifact name for execute download (empty when `should_run=false`)                                                                                                                     |
| `target_matrix`         | Slim JSON array of candidates (see [Specification](../../reference/specification.md#job-handoff-loop-handoff-artifact))                                                                                |
| Config passthrough      | `delivery`, `pr_auto_merge`, `run_started_at`, `state_file` (other caller inputs go straight to `ci-loop-agent`)                                                                                       |

Each slim matrix cell carries: `target_json`, `prompt`, `handoff_key`. Full `result` and `verifier_context` live in the **loop-handoff** artifact (`payloads/<sanitized-key>.json`).

### Anti-pattern: double detect

**Forbidden:** invoking the detect script again in a caller `run:` step after `loop-detect`. Resolved in dogfood — detect facts and `verifier_context` are emitted once per `loop-detect` invocation.

### Target selection (inside `loop-detect`)

1. Read [caller inputs](workflows/loop-caller-inputs-reference.md) (`detect_branch_match`, `detect_pr_enabled`, `level`, …).
2. Enumerate integration branches / PRs; checkout per context; run `detect_script` per context.
3. Apply [trigger-aware priority](multi-branch-loops-design.md#trigger-aware-priority).
4. Cap at `detect_max_targets`; excess → `target_budget` on next cron.

## Execute Job (matrix)

Reusable workflow matrix cells cannot pair `needs.execute.outputs.*` with a separate finalize matrix job — GitHub Actions collapses reusable-workflow outputs across cells. **Finalize runs inside `ci-loop-agent.yaml`** (`finalize-l1` after `agent-l1`, `finalize-l2` after `agent-l2`). `finalize-l2` runs `loop-finalize` on every L2/L3 run; the `delivery` value alone decides what `loop-finalize` does (`issue_comment`, `issue_create`, `none`, `pr_create`, `pr_push`, or `pr_review`).

```yaml
execute:
  needs: [ack-trigger, detect]
  # Also requires detect to succeed and ack-trigger to succeed or be skipped
  if: always() && needs.detect.outputs.should_run == 'true' # …
  strategy:
    matrix:
      target: ${{ fromJson(needs.detect.outputs.target_matrix) }}
  uses: y-miyazaki/config/.github/workflows/ci-loop-agent.yaml@<commit SHA> # vX.Y.Z
  with:
    handoff_artifact_name: ${{ needs.detect.outputs.handoff_artifact_name }}
    prompt_text: ${{ matrix.target.prompt }}
    target_json: ${{ toJson(matrix.target.target_json) }}
    # … passthrough from detect + finalize config
```

`target_json` is required. `ci-loop-agent.yaml` derives the handoff key, current SHA, and base branch from `target_json`. `verifier_context` and `result` are resolved at runtime from the loop-handoff artifact.

**`level` vs finalize:** `pr_auto_merge` is derived once by `loop-detect` (true only when `level == L3` and `delivery == pr_create`); callers pass the detect output through unchanged.

```yaml
pr_auto_merge: ${{ needs.detect.outputs.pr_auto_merge }}
```

## Finalize (inside ci-loop-agent)

`finalize-l2` always runs after `agent-l2` (unless skipped/cancelled) so run-log is written even when `delivery` is `none`. The same job runs `loop-finalize` in the **same workflow instance**, preserving execute output pairing per matrix cell. `loop-finalize` branches on `delivery` only: an L2/L3 `delivery: none` loop still runs `loop-finalize` (finalize hook, state, agent branch cleanup; no push or PR). `finalize-l1` always runs after `agent-l1`: it runs `loop-finalize` (delivers `issue_comment`, writes no state), then appends the run log.

When `target_json.to.pr_number` or `target_json.entity.number` is set, `ci-loop-agent` runs `loop-notify-pr` in both finalize jobs (`finalize-l1` and `finalize-l2`) as a **sibling step** immediately after `loop-finalize` (not nested inside the composite — see [composite action composition](../../reference/specification.md#composite-action-composition)). See [loop-notify-pr Specification](../../reference/loop-notify-pr-specification.md).

### Persistence layer

All `.loop/*` writes in **finalize step** via `loop-finalize` — not separate caller `git push` steps.

| Input             | Example                                                 |
| ----------------- | ------------------------------------------------------- |
| `target_json`     | Matrix cell                                             |
| `finalize_script` | ci-sweeper: `update_run_ledger.sh`; docs-updater: empty |
| `state_branch`    | `state_branch` input (required)                         |

Push branch: `state_branch`, **not** `target.to.branch`.

**Merge-gated state (L2 `pr_create`):** `loop-finalize` writes `pending` to `state_branch` after creating the domain-only PR. `on-loop-state-promote.yaml` (`pull_request_target` `closed`) promotes `pending` → `last_sha` on merge (direct push preferred; auto-merge state PR when push is blocked). `pr_push` advances `last_sha` in the same finalize run.

**Invariant:** Finalize does not edit application/doc **source under repair**.

## Triggers

Document applicable triggers in every caller. Prefer one primary poll/event path plus `workflow_dispatch`.

The triggers and schedules of every caller are listed once in the [Loop Event Matrix](loop-event-matrix.md#start-methods). Update it in the change that adds or changes a trigger.

```yaml
# Example: event-driven CI sweeper (dogfood)
on:
  workflow_dispatch: {}
  workflow_run: # zizmor: ignore[dangerous-triggers] after ops checklist
    types: [completed]
    workflows:
      - on-ci-markdown
      # ... repair targets only (not on-loop-* / ci-loop-*)
```

```yaml
# Example: schedule polling (docs-updater — dogfood cron)
on:
  schedule:
    - cron: "0 9 * * 1" # Monday 09:00 UTC
  workflow_dispatch: {}
```

```yaml
# Example: weekly tech-debt scan (on-loop-tech-debt.yaml)
on:
  schedule:
    - cron: "0 8 * * 1" # Monday 08:00 UTC
  workflow_dispatch: {}
```

## Concurrency

`concurrency.group` **cannot use `env`**. Embed the group name in caller workflow YAML.

### Shared state branch (callers)

Scheduled and `workflow_run` `on-loop-*.yaml` callers and `on-loop-state-promote.yaml` use the same group for a given `state_branch` (currently `loop-state-main`):

```yaml
concurrency:
  cancel-in-progress: false
  group: loop-state-main
  queue: max
```

Queued runs wait for the active run to finish (detect → execute → finalize) before starting detect, so handoff JSON is never stale relative to peer loop activity. `queue: max` allows up to 100 pending runs in FIFO order (default `queue: single` would cancel an existing pending run when a third enters the group).

`ci-loop-caller` does **not** set job-level concurrency on `execute`; matrix cells within one run may still fan out in parallel.

### Per-entity group (entity-event callers)

`on-loop-github-issue-autofix`, `on-loop-github-issue-triage`, `on-loop-github-pr-revise`, and `on-loop-github-pr-review` key the group by the Issue / PR they act on (`loop-<loop_name>-<number>`) rather than by `state_branch`. The `schedule` runs of issue-autofix and issue-triage are the exception: they use `loop-state-main`. See [Multi-Branch Loops — Cross-Loop Coordination](multi-branch-loops-design.md#cross-loop-coordination-workflow-concurrency) for the rationale.

## Matrix Fan-Out

Each matrix cell = one `budget_max_runs_per_day` consumption. Cap enumeration in `loop-detect`.

## Permissions (least privilege pattern)

| Job         | Typical permissions                                                                                                                                    |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| detect      | `actions: read`, `contents: read`, `issues: read`, `pull-requests: read`                                                                               |
| execute     | `actions: read` (download artifact), `contents: write`, `issues: write`, `pull-requests: write` (finalize), `copilot-requests: write` (copilot engine) |
| record-skip | `contents: write`                                                                                                                                      |
| finalize    | Runs inside `ci-loop-agent`, which declares its own job permissions, capped by the `execute` grant                                                     |

`on-loop-state-promote` needs `contents: write` and a token with `pull-requests: write` when `loop-state-promote` opens a state PR fallback (dogfood: maintenance bot app token).

`ci-loop-agent` `finalize-l2` needs `pull-requests: write` to create the fix PR and to open the state PR when a protected branch blocks the direct state push. The agent jobs are read-only.

## Caller input conventions

- Keys **alphabetically ordered** (repository workflow convention).
- Shared caller keys: [Loop Caller Inputs Reference](workflows/loop-caller-inputs-reference.md).
- Branch/finalize caps: [Multi-Branch canonical table](multi-branch-loops-design.md#caller-configuration-canonical) (maps `DETECT_*` env names to `ci-loop-caller` inputs).

## Adding a New Loop Caller

Copy a thin `on-loop-*.yaml` (triggers + `with:` only). See [Loop Caller Reusable Workflow Design](loop-caller-reusable-design.md).

1. Copy `on-loop-changelog.yaml`, `on-loop-docs-updater.yaml`, or `on-loop-ci-sweeper.yaml` skeleton.
2. Add `docs/explanation/loop-engineering/workflows/loop-<name>-workflow-design.md`.
3. Link from [Multi-Branch workflow index](multi-branch-loops-design.md#workflow-design-documents).
4. Register in `mkdocs.yml` under **Explanation → Loop Engineering → Per-loop workflows**.
5. Package: `.apm/packages/<pkg>/.apm/skills/<name>/` with `SKILL.md` + `scripts/detect_*.sh` (+ optional ledger script).

## References

- [Multi-Branch Loops Design](multi-branch-loops-design.md)
- [Loop Engineering Design](loop-engineering-design.md)
- [Specification](../../reference/specification.md)
- [CI Sweeper Workflow](workflows/loop-ci-sweeper-workflow-design.md)
- [Changelog Workflow](workflows/loop-changelog-workflow-design.md)
- [Docs Updater Workflow](workflows/loop-docs-updater-workflow-design.md)
- [Report Tech Debt Workflow](workflows/loop-tech-debt-workflow-design.md)
- [Test Gap Workflow Design](workflows/loop-test-gap-workflow-design.md)
