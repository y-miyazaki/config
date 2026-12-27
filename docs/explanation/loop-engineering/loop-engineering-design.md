# Loop Engineering Design

This document describes the design philosophy, architecture, and design principles of Loop Engineering.
For concrete specifications (Actions/Workflows list, interfaces), see [Specification](../../reference/specification.md).

## Implementation Status

| Loop (`loop_name`)     | Skill (`common`)       | Status                                          | Level         |
| ---------------------- | ---------------------- | ----------------------------------------------- | ------------- |
| `docs-updater`         | `docs-updater`         | Dogfood L2; multi-branch on `main`              | L2 (Assisted) |
| `ci-sweeper`           | `ci-sweeper`           | Dogfood L2; integration + PR heads              | L2 (Assisted) |
| `changelog`            | `changelog`            | Dogfood L2; weekly schedule                     | L2 (Assisted) |
| `refactor`             | `refactor`             | Dogfood L2; weekly schedule                     | L2 (Assisted) |
| `tech-debt`            | `tech-debt`            | Dogfood L2; weekly report PR                    | L2 (Assisted) |
| `github-issue-triage`  | `github-issue-triage`  | Dogfood L1 / in progress                        | L1 (Report)   |
| `github-issue-autofix` | `github-issue-autofix` | Dogfood L2 / in progress                        | L2 (Assisted) |
| `github-pr-revise`     | `github-pr-revise`     | Dogfood L2 / in progress                        | L2 (Assisted) |
| `code-review`          | built-in `code-review` | L2; weekly schedule; `issue_create`             | L2 (Assisted) |
| `github-pr-review`     | `github-pr-review`     | L2; `pull_request_target` + `workflow_dispatch` | L2 (Assisted) |
| `test-gap`             | `test-gap`             | Dogfood L2; weekly schedule                     | L2 (Assisted) |
| `loop-stale-pr`        | —                      | Not started                                     | -             |

Platform actions (`loop-detect` `target_matrix`, handoff artifact, `finalize_script`, merge-gated `pending`) are implemented — see [Multi-Branch Loops Design](multi-branch-loops-design.md).

## Loop Candidate Roadmap

Referencing the design philosophy of GitHub Agentic Workflows ([official blog](https://github.blog/ai-and-ml/automate-repository-tasks-with-github-agentic-workflows/), [Self-Healing CI case study](https://pascoal.net/2026/03/12/self-healing-ci-using-gh-aw/)), the following loops are under consideration.

### Tier 1 (High Priority — Implementable with Existing Infrastructure)

| Loop             | Detection Method                                    | Agent Behavior                    | Expected Level                                                                                  |
| ---------------- | --------------------------------------------------- | --------------------------------- | ----------------------------------------------------------------------------------------------- |
| **docs-updater** | git diff: doc drift facts on integration branches   | Triage stale docs; open fix PR    | L2 — see [Docs Updater Workflow](workflows/loop-docs-updater-workflow-design.md)                |
| **ci-sweeper**   | GitHub API: failed runs (integration + optional PR) | Auto-fix; PR or push per mode     | L2 default; L3 opt-in — see [CI Sweeper Workflow](workflows/loop-ci-sweeper-workflow-design.md) |
| **changelog**    | git log: parse conventional commits                 | Auto-generate/update CHANGELOG.md | L2 — see [Changelog Workflow](workflows/loop-changelog-workflow-design.md)                      |
| **refactor**     | repo scan: duplication_block / oversized_unit hints | O1/O2 structural fix; open PR     | L2 — see [Refactor Workflow](workflows/loop-refactor-workflow-design.md)                        |
| **tech-debt**    | full-repo mechanical debt sensors                   | Classify + write dated report PR  | L2 — see [Report Tech Debt Workflow](workflows/loop-tech-debt-workflow-design.md)               |
| **test-gap**     | schedule + ledger-absent targets + git churn        | Select targets; add tests; PR     | L2 — see [Test Gap Workflow Design](workflows/loop-test-gap-workflow-design.md)                 |

#### CI failure repair — one package, layered responsibilities

`ci-sweeper` stays **one loop** (one detect script, one entry skill, one caller). CI failure repair does not split into stack-specific loop packages. Routing and defer rules split across detect facts, entry skill references, and caller config.

See also [Ubiquitous Language](CONTEXT.md) and [Detect Script Output](#detect-script-output).

##### Detect script output

Every detect script emits a common envelope (see [Specification — Detect script output](../../reference/specification.md#detect-script-output-per-context)):

| Field              | Role                               |
| ------------------ | ---------------------------------- |
| `skip`             | No actionable work in this context |
| `result`           | Domain JSON (facts only)           |
| `verifier_context` | Optional markdown for verify       |

The `result` body is **observation-trigger-specific** — not one shared schema:

| Trigger family | Loop (`loop_name`) | Skill (`common`) | Example `result` fields                                  |
| -------------- | ------------------ | ---------------- | -------------------------------------------------------- |
| CI failure     | `ci-sweeper`       | `ci-sweeper`     | `failures[]`, `failure_type` hint, (future) `stack_hint` |
| Doc drift      | `docs-updater`     | `docs-updater`   | `changed_files`, `affected_docs`, …                      |
| Changelog      | `changelog`        | `changelog`      | `commits[]`, …                                           |
| Refactor hints | `refactor`         | `refactor`       | `hints[]` (`duplication_block`, `oversized_unit`)        |
| Tech debt      | `tech-debt`        | `tech-debt`      | `signals[]`, `hotspots[]`, `previous_report`             |
| Test gap       | `test-gap`         | `test-gap`       | `hotspots[]`, `ledger`, `verifier_context`               |

Semantic arrays such as `findings[]` are **Execute** output only — see [Semantic Findings](CONTEXT.md#language). Detect emits mechanical facts.

With `detect_items: true` on `ci-loop-caller`, `result` may also carry `items[]`, each `{key, entity: {kind, number}, context, verifier_context}`; `loop-detect` fans each item out as its own target. See [Loop Caller Inputs Reference](workflows/loop-caller-inputs-reference.md#per-target-items-detect_items).

##### Execute — stack routing (A')

Distributable entry skills stay **repository-neutral**. Named domain skills (e.g. `github-actions-validation`, repo-specific sweepers) are **caller configuration** — not hardcoded in APM skill `references/`. Coupling belongs in the consumer caller YAML.

| Layer                               | Responsibility                                      | Example                                                                                  |
| ----------------------------------- | --------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| Detect                              | Mechanical facts                                    | `failures[]`, optional `stack_hint` from `workflow_name`                                 |
| Entry skill                         | Generic orchestration                               | Classify, read caller `## Instructions` for dispatch, fix one regression, report outcome |
| Caller `agent_maker_instructions`   | **Stack routing (A')** — named skills for this repo | `on-loop-ci-sweeper.yaml`: workflow → skill map                                          |
| Caller `agent_checker_instructions` | Failure kind defer (B) appendix                     | REJECT coverage/deps fixes until domain skill exists                                     |

Platform prompt shape (`loop-detect` → `matrix_build_prompt_text`):

```text
Run the {agent_maker_skill_name} skill.
## Change Detection Result
{detect JSON}
## Instructions          ← caller agent_maker_instructions (routing + repo overlay)
## Constraints           ← level, allowlist
```

The agent reads entry skill workflow via SKILL.md; **named skill paths live in `## Instructions`**, not in distributable references.

##### Failure kind defer (B)

For failure kinds outside minimal CI repair (coverage threshold, dependency breakage):

| Layer                               | Responsibility                                                                           |
| ----------------------------------- | ---------------------------------------------------------------------------------------- |
| Entry skill                         | Generic `DO NOT USE FOR`, checklist — classify Watch, no edit (no named consumer skills) |
| Caller `agent_checker_instructions` | Appendix — REJECT diffs that address deferred kinds; may name expected domain skills     |

CI failure kinds outside minimal repair (coverage threshold, dependency breakage) stay in **`ci-sweeper`** — defer via [Failure kind defer (B)](#failure-kind-defer-b), optional domain skills in caller `agent_maker_instructions` / checker appendix. No separate `loop-test-coverage` package.

### Tier 2 (Medium Priority — new observation triggers)

| Loop                    | Observation trigger          | Agent Behavior                                 | Expected Level |
| ----------------------- | ---------------------------- | ---------------------------------------------- | -------------- |
| **github-issue-triage** | GitHub API: unlabeled issues | Codebase analysis → label assignment + comment | L1 → L2        |
| **stale-pr**            | GitHub API: stale PRs        | Review comment or close suggestion             | L1             |

### Tier 3 (Low Priority — Complex Safety Measures)

| Loop                  | Observation trigger          | Agent Behavior                          | Expected Level   |
| --------------------- | ---------------------------- | --------------------------------------- | ---------------- |
| **security-advisory** | GitHub Advisory DB: new CVEs | Create PR for vulnerability remediation | L1 (report only) |
| **api-docs**          | OpenAPI spec diff (git diff) | API documentation sync                  | L2               |

**CI failure extensions (not new loops):** Renovate/bot PR handling and dependency-breakage repair are **caller filters** (`detect_pr_bot_allowlist`, `detect_pr_denylist`) plus domain skills under `ci-sweeper` — see [CI Sweeper — dependency update](workflows/loop-ci-sweeper-workflow-design.md#dependency-update-caller-filter--domain-skill).

### Selection Criteria

Priority assessment when adding new loops:

1. **ROI**: Manual handling frequency × time per occurrence > loop construction cost
2. **Safety**: Is the file scope restrictable via allowlist?
3. **Verifiability**: Are there clear criteria that a checker can evaluate?
4. **Graduated Promotion**: Promote to L2 only after 2+ weeks of stable operation at L1
5. **Trigger separation**: New loop packages need a distinct observation trigger (git diff, git log, GitHub API entity, CI failure sensor, …). Extending an existing trigger (e.g. coverage failure under CI) uses the same loop package + caller config — not a new `loop-*` name. A trigger may also be **state-based**: schedule + targets absent from a domain ledger + git churn (`test-gap`; see [Loop test-gap Design](../../superpowers/specs/2026-10-11-loop-test-gap-design.md)). Such a loop still needs a distinct write target and checker rubric, not only a distinct schedule

### References

- [GitHub Agentic Workflows Official](https://docs.github.com/en/copilot/concepts/agents/about-github-agentic-workflows)
- [GitHub Blog: Automate repository tasks](https://github.blog/ai-and-ml/automate-repository-tasks-with-github-agentic-workflows/)
- [Self-Healing CI with GitHub Agentic Workflows](https://pascoal.net/2026/03/12/self-healing-ci-using-gh-aw/)
- [Transform Your SDLC with Agentic Workflows](https://colinsalmcorner.com/transform-sdlc-with-agentic-workflows/)

## Package Structure

Loop **entry** skills are domain skills (no `loop-` name prefix) split by forge. Shared actions stay domain-agnostic. Family map: [Loop-Capable Skills](loop-capable-skills.md). Consolidation of duplicate `loop-*` _skill names_ remains [Loop Skill Consolidation Design](../../superpowers/specs/2026-07-21-loop-skill-consolidation-design.md); packages later split on forge in [APM package forge split](../../superpowers/specs/2026-08-14-apm-package-forge-split-design.md).

```text
.apm/packages/repo-maintenance/.apm/skills/
  docs-updater/   changelog/   ci-sweeper/   refactor/   tech-debt/   test-gap/
.apm/packages/github/.apm/skills/
  github-issue-triage/   github-issue-autofix/   github-pr-revise/
.apm/packages/loop/.apm/skills/
  loop-verifier/          # generic checker; domain rubric stays on the caller
```

Callers reference installed paths (e.g. `.agents/skills/<skill-name>/scripts/...`). Workflow filenames remain `on-loop-<loop_name>.yaml`.

## Naming Conventions

| Identifier type | Naming pattern             | Example                                                |
| --------------- | -------------------------- | ------------------------------------------------------ |
| Workflow file   | `on-loop-<loop_name>.yaml` | `on-loop-docs-updater.yaml`                            |
| `loop_name`     | kebab-case (state key)     | `docs-updater`, `ci-sweeper`, `changelog`, `tech-debt` |
| Skill directory | kebab-case (no `loop-`)    | `docs-updater`, `ci-sweeper`, `refactor`, `tech-debt`  |

## docs-updater (Docs Update Loop)

| Component                                                                           | Description                                                        |
| ----------------------------------------------------------------------------------- | ------------------------------------------------------------------ |
| `.apm/packages/repo-maintenance/.apm/skills/docs-updater/SKILL.md`                  | Hook/manual + automation triage; automation path uses `findings[]` |
| `.apm/packages/repo-maintenance/.apm/skills/docs-updater/scripts/detect_changes.sh` | Per-branch doc drift facts (`changed_files`, `affected_docs`)      |
| `eval.yaml` + `evals/tasks/`                                                        | waza evaluation suite (interactive + automation paths)             |

## ci-sweeper (CI Sweeper)

| Component                                                                             | Description                                               |
| ------------------------------------------------------------------------------------- | --------------------------------------------------------- |
| `.apm/packages/repo-maintenance/.apm/skills/ci-sweeper/SKILL.md`                      | Fix / Watch / Escalate classification + minimal CI repair |
| `.apm/packages/repo-maintenance/.apm/skills/ci-sweeper/scripts/detect_ci_failures.sh` | Failed run detection (stable filters only)                |
| `.apm/packages/repo-maintenance/.apm/skills/ci-sweeper/scripts/update_run_ledger.sh`  | `finalize_script` target for finalize                     |

For caller inputs and behavior, see [CI Sweeper Workflow Design](workflows/loop-ci-sweeper-workflow-design.md).

## changelog (Changelog Maintenance)

| Component                                                                                  | Description                                             |
| ------------------------------------------------------------------------------------------ | ------------------------------------------------------- |
| `.apm/packages/repo-maintenance/.apm/skills/changelog/SKILL.md`                            | Keep a Changelog editing from conventional commit facts |
| `.apm/packages/repo-maintenance/.apm/skills/changelog/scripts/detect_changelog_commits.sh` | Per-branch conventional commit facts (`commits[]`)      |
| `eval.yaml` + `evals/tasks/`                                                               | waza evaluation suite                                   |

For caller inputs and behavior, see [Changelog Workflow Design](workflows/loop-changelog-workflow-design.md).

## refactor (Structural Refactor)

| Component                                                                        | Description                                              |
| -------------------------------------------------------------------------------- | -------------------------------------------------------- |
| `.apm/packages/repo-maintenance/.apm/skills/refactor/SKILL.md`                   | Interactive + loop structural O1/O2 apply                |
| `.apm/packages/repo-maintenance/.apm/skills/refactor/scripts/detect_refactor.sh` | Mechanical hints (`duplication_block`, `oversized_unit`) |

For caller inputs and behavior, see [Refactor Workflow Design](workflows/loop-refactor-workflow-design.md).

## tech-debt (Technical Debt Report)

| Component                                                                          | Description                                                          |
| ---------------------------------------------------------------------------------- | -------------------------------------------------------------------- |
| `.apm/packages/repo-maintenance/.apm/skills/tech-debt/SKILL.md`                    | Classify mechanical debt signals; write dated report under allowlist |
| `.apm/packages/repo-maintenance/.apm/skills/tech-debt/scripts/detect_tech_debt.sh` | Full-repo sensors (`signals[]`, `hotspots[]`)                        |
| `eval.yaml` + `evals/tasks/`                                                       | waza evaluation suite                                                |

For caller inputs and behavior, see [Report Tech Debt Workflow Design](workflows/loop-tech-debt-workflow-design.md).

## test-gap (Missing Test Addition)

| Component                                                                               | Description                                                          |
| --------------------------------------------------------------------------------------- | -------------------------------------------------------------------- |
| `.apm/packages/repo-maintenance/.apm/skills/test-gap/SKILL.md`                          | Select under-tested targets; add tests within the allowlist          |
| `.apm/packages/repo-maintenance/.apm/skills/test-gap/scripts/detect_test_gap.sh`        | Language-agnostic facts (`hotspots[]`, `ledger`, `verifier_context`) |
| `.apm/packages/repo-maintenance/.apm/skills/test-gap/scripts/update_test_gap_ledger.sh` | `finalize_script` target for finalize                                |

For caller inputs and behavior, see [Test Gap Workflow Design](workflows/loop-test-gap-workflow-design.md).

## Execution Flow

Canonical nest diagram is the mermaid below (draw once). Handoff / double-detect rules: [Loop Caller Workflows Design](loop-caller-workflows-design.md). Job specs and optional `ack-trigger`: [Loop Caller Reusable Workflow Design](loop-caller-reusable-design.md).

### Workflow Architecture Diagram

```mermaid
flowchart TD
    trigger([schedule / workflow_run / workflow_dispatch]) --> caller

    subgraph caller["on-loop-*.yaml"]
        direction TB
        C1[loop job → ci-loop-caller*]
    end

    C1 --> detect

    subgraph detect["detect job (ci-loop-caller)"]
        direction TB
        D1[loop-detect action] --> D2{should_run?}
        D2 -->|false| D_SKIP[record-skip job optional]
        D2 -->|true| D3[target_matrix + handoff artifact]
    end

    D2 -->|true| ACK[ack-trigger job optional]
    D3 --> EXEC_RW

    subgraph EXEC_RW["execute job (matrix) → ci-loop-agent.yaml"]
        direction TB
        LEVEL{level?}
        LEVEL -->|L1| A_L1[agent-l1 job]
        A_L1 --> F_L1[finalize-l1 job]
        LEVEL -->|L2/L3| A_L2[agent-l2 job]
        A_L2 --> F_L2[finalize-l2 job]
        F_L1 --> F_LOG[loop-run-log step]
        F_L2 --> F_LOG
        F_L2 --> F_FIN[loop-finalize step]
        F_L2 --> F_NOTIFY[loop-notify-pr step optional]
    end

    subgraph finalize_inside["loop-finalize step detail"]
        direction TB
        F_FIN --> F_STRAT{delivery}
        F_STRAT -->|pr_create L2| F_PENDING[pending cursor + fix PR]
        F_STRAT -->|pr_push| F_PUSH[push_target merge + push]
        F_STRAT -->|issue_comment / issue_create / pr_review| F_DELIVER[Deliver Message: one comment, review, or new Issues + allowlisted labels]
        F_STRAT -->|REJECT / metadata| F_META[outcome metadata only]
        F_PENDING --> F_PROMOTE[on-loop-state-promote on merge]
    end
```

### Component Structure Diagram

```mermaid
graph LR
    subgraph callers["Caller Workflows"]
        CW1[on-loop-changelog]
        CW2[on-loop-docs-updater]
        CW3[on-loop-ci-sweeper]
        CW4[on-loop-refactor]
        CW5[on-loop-tech-debt]
    end

    subgraph caller_reusable["Reusable Caller"]
        RC1[ci-loop-caller.yaml]
    end

    subgraph agent_reusable["Agent Reusable"]
        RW1[ci-loop-agent.yaml]
    end

    subgraph actions["Composite Actions"]
        CA0[loop-detect]
        CA2[loop-execute]
        CA3[loop-finalize]
        CA10[loop-run-log]
    end

    CW1 --> RC1
    CW2 --> RC1
    CW4 --> RC1
    CW5 --> RC1
    CW3 --> RC1
    RC1 --> CA0
    RC1 --> RW1
    RC2 --> RW1
    RW1 --> CA2
    RW1 --> CA3
    RW1 --> CA10
```

## STATE Files

State and observability files under `.loop/` (multi-loop coordination principle). Per-loop state is `.loop/state-<loop_name>.json`. Domain sidecars (for example `state-ci-sweeper-run-ledger.json`) are extra files, not aliases. The shared run log is JSONL in a markdown file.

```text
.loop/
  state-docs-updater.json           ← owned by docs-updater
  state-ci-sweeper.json             ← owned by ci-sweeper
  state-ci-sweeper-run-ledger.json  ← ci-sweeper workflow_run_id ledger (sidecar)
  state-changelog.json              ← owned by changelog
  state-refactor.json               ← owned by refactor
  state-tech-debt.json              ← owned by tech-debt
  state-test-gap.json               ← owned by test-gap
  state-test-gap-ledger.json        ← test-gap processed-target ledger (sidecar)
  state-github-issue-triage.json    ← owned by github-issue-triage
  state-github-issue-autofix.json   ← owned by github-issue-autofix
  state-github-pr-revise.json       ← owned by github-pr-revise
  state-code-review.json            ← owned by code-review
  loop-budget.json                  ← per-loop daily run/token caps (read by loop-detect)
  loop-run-log.md                   ← shared JSONL run history (append via loop-run-log; 30-day prune)
  .gitkeep
```

- State read is performed inline by `loop-detect` (`lib/internal/state.sh`); writes are performed inline by `loop-finalize` (`lib/write_state.sh`)
- `loop-run-log` is invoked as a sibling step in `ci-loop-agent` after `loop-finalize` (or `record-skip` in callers) to append outcome, attempts, verdict, and token usage
- `loop-detect` aggregates today's entries from `loop-run-log.md` against `loop-budget.json` (or `budget_max_*` inputs) and may set `skip_reason=budget`
- With `detect_items`, state targets are keyed `integration:<branch>#<key>`, one per item. Both autofix jobs use `integration:main#issue:<N>`: the scheduled job (L2) for each Issue it picks up, and the Webhook job for the Issue a human named. They share the pending state and the circuit breaker of an Issue. `loop-finalize` removes a `#` key when it has no `pending` and `last_run` is older than 30 days, whatever the outcome. `write_state` retries the state push up to 3 times on `fetch first` / `non-fast-forward`, or when the ref moved while the server applied the push (`cannot lock ref ... is at X but expected Y`); it carries `finalize_commit_paths` files and merges keyed JSON a rival changed. If the state cannot be read again during a retry, the step fails and nothing is pushed. A `[remote rejected]` ruleset rejection is not retried
- `.gitattributes` is configured with `merge=ours` to prevent merge conflicts
- On first run (no stored `last_sha`), `loop-detect` runs a custom detect script with `--scope all` (`state_target_detect_scope` in `lib/internal/state.sh`): a `HEAD~10` window holds only loop bookkeeping commits on a quiet branch. The built-in range detect and the recorded `from.since` still use the `HEAD~10` default (`state_target_last_sha`). A stored `last_sha` that is no longer a commit in the repository (history was rewritten) is an error in the custom detect scripts of `changelog`, `docs-updater` and `refactor`: they return error JSON instead of reporting nothing to do

## L2 Promotion Requirements

| Requirement              | Approach                                                                                                                              | Status         |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Daily budget enforcement | `.loop/loop-budget.json` + `loop-detect` guards; usage from `loop-execute` → `loop-run-log`                                           | ✅ Implemented |
| loop-verifier skill      | Caller `agent_checker_skill_name` (default `loop-verifier`); execute slash-loads skill; domain rubric in `agent_checker_instructions` | ✅ Implemented |
| Maker-Checker separation | Implemented in `loop-execute` (bounded Agent→Verify in `ci-loop-agent` L2/L3)                                                         | ✅ Implemented |
| Worktree isolation       | `loop-worktree-setup` + push/cleanup inside `loop-execute` via `ci-loop-agent` L2/L3                                                  | ✅ Implemented |
| Denylist / Allowlist     | Defined in SKILL.md, checked by checker                                                                                               | ✅ Implemented |

## Design Principles

### Component Design Principles

| Type              | Location                                     | Principle                                                                                                                                   |
| ----------------- | -------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| Reusable Workflow | `.github/workflows/ci-loop-*.yaml`           | Generic logic only. Domain-specific criteria are passed from the caller via inputs                                                          |
| Composite Action  | `.github/actions/loop-*`                     | Aggregation of generic steps. Must not depend on specific scripts, repository-specific paths, or domain vocabulary                          |
| Caller Workflow   | `.github/workflows/on-loop-*.yaml`           | Domain-specific logic: detection script path, checker criteria, allowlist, `agent_maker_instructions`, PR metadata                          |
| APM Package       | `.apm/packages/<domain>/<name>/`             | Distributes Agent Skills only. Does not distribute Workflows or Actions                                                                     |
| Skill             | `.apm/packages/<domain>/<name>/.apm/skills/` | Generic orchestration + boundaries. Named consumer domain skills live in caller `agent_maker_instructions`, not distributable `references/` |

**Decision criterion**: If the answer to "Can another repository use this via remote reference?" is YES, it belongs in an action/workflow. If NO (depends on specific paths or scripts), write it inline in the caller.

### Domain Isolation in Actions

`loop-*` composite actions and reusable workflows must remain domain-agnostic. When adding loops such as `ci-sweeper`, `code-review`, or tech-debt remediation, domain logic must not leak into shared actions — otherwise every new loop requires editing the action layer.

| Layer              | Domain-specific (caller / skill)                                                            | Generic (action / reusable workflow)                                                                                                                            |
| ------------------ | ------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Detection criteria | `detect_script` path, script output (`result` facts); omit it for the built-in range detect | `loop-detect` enumeration, checkout, guards, `target_matrix`                                                                                                    |
| Maker prompt       | `agent_maker_instructions`, `agent_checker_instructions`, PR title/body                     | `loop-detect` prompt assembly via `.github/actions/loop-detect/lib/internal/build_constraints.sh` (agent_edit_allowed, agent_edit_allowlist, agent_edit_target) |
| Checker context    | Detect fact summary or CI log excerpt per target                                            | Always wire `verifier_context` to `loop-execute` (may be empty)                                                                                                 |
| Path scope         | `LOOP_ALLOWLIST`, Skill allowed paths                                                       | denylist defaults in `loop-execute`, allowlist enforcement                                                                                                      |
| Checker checker    | `agent_checker_skill_name` (e.g. `loop-verifier` from `loop` package)                       | Slash-load `/skill <SKILL.md>`; path guards; INITIAL/REGRESSION orchestration in `loop-execute`                                                                 |
| Checker domain bar | `agent_checker_instructions` in caller `env`                                                | Appended to checker prompt `## Task`; embedded fallbacks only when skill files are missing                                                                      |
| Domain persistence | `finalize_script` path (optional)                                                           | `loop-finalize` invokes script with standard env; no domain logic in action                                                                                     |

**Caller input pattern** for a new `on-loop-*.yaml` (after [Loop Caller Reusable Workflow Design](loop-caller-reusable-design.md)):

```yaml
jobs:
  loop:
    uses: y-miyazaki/config/.github/workflows/ci-loop-caller.yaml@<commit SHA> # vX.Y.Z
    with:
      agent_checker_instructions: |
        ## Criteria for APPROVE
        ...
      allowlist: "src/**,tests/**"
      detect_script: .agents/skills/ci-sweeper/scripts/detect_ci_failures.sh
      level: L2
      loop_name: ci-sweeper
      agent_maker_instructions: |
        Fix the failing CI checks identified in the detection result.
        Do not change unrelated files.
      agent_maker_skill_name: ci-sweeper
      agent_checker_skill_name: loop-verifier
    explicit secrets: map
```

Copy `on-loop-changelog.yaml` as a thin caller template (`with:` on `ci-loop-caller.yaml`).

**Anti-patterns** (do not embed in `loop-*` actions):

- Task-specific verbs in prompt text ("triage findings", "update CHANGELOG", "fix lint errors")
- Hardcoded file paths or glob patterns for a single loop
- Domain-specific default commit messages or PR templates inside actions

`loop-detect` is the boundary for prompt assembly: caller supplies `agent_maker_instructions` (domain task); detect injects generic `## Constraints` via `.github/actions/loop-detect/lib/internal/build_constraints.sh` (agent_edit_allowed, agent_edit_allowlist, agent_edit_target).

### Maker-Checker Separation (Most Important Principle)

The implementation agent (Maker/Maker) and the verification agent (Checker/Checker) must always be separate agent sessions. If the same agent verifies its own output, confirmation bias occurs and errors are overlooked.

Checker design principles:

- Generic checker behavior comes from the caller-supplied checker skill (`agent_checker_skill_name`; default `loop-verifier`). Domain APPROVE/REJECT rules stay in caller `agent_checker_instructions` — not in the checker skill.
- Default stance is "reject" (look for reasons to reject, not to approve)
- The checker never reads the maker's instruction files as instructions. `loop-execute` runs it in a separate worktree where every path the maker changed under the trusted list (`CHECKER_TRUSTED_PATHS_DEFAULT` in `lib/internal/checker_tree.sh`: `CLAUDE.md`, `AGENTS.md`, `.claude/`, `.agents/`, `.cursor/`, `.kiro/`, `.codex/`, `.apm/`, `apm_modules/`, and similar) is restored to its `origin/<base>` version, or removed when the base has none. The maker's changes to those paths stay in the branch and reach the checker as data in `.loop/trusted-paths.diff`. A trusted directory the maker replaced with a symlink is restored too (the list names the bare directories, and symlinks on a restored path are removed first), and a checker skill resolved inside the maker worktree is read from the checker tree instead. A new instruction location is one more entry in that list. The tree cannot be built: the attempt is a REJECT, never an unreviewed approval
- Prompt must include CI test output and lint results as mandatory inputs
- Use a model that is more powerful than, or from a different family than, the implementation agent
- `/goal` stop condition evaluation is also performed with a fresh model (not the same model as the maker)

### Design Stop Conditions First

Design how a loop stops before creating the loop itself. Never launch L3 without stop conditions.

3-tier stop levels:

| Level                  | Example Trigger                                                               |
| ---------------------- | ----------------------------------------------------------------------------- |
| Slow Down (decelerate) | Token budget exceeds 80% / false positive rate exceeds 30%                    |
| Pause (temporary halt) | Production incident in progress / schema migration                            |
| Kill (complete stop)   | 2 consecutive S2+ incidents / cost-to-value inversion for 2 consecutive weeks |

### Graduated Autonomy (L1 → L2 → L3 Promotion Rules)

New patterns always start at L1. Even if an existing loop is at L3, new features start at L1.

| Tier            | Description                                                                                                                                                                                                                             | Approximate Duration            |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------- |
| L1 (Report)     | Read-only agent session; structured outcome in `.loop/state-*.json` and/or GitHub comment — no file edits in the worktree                                                                                                               | 1-2 weeks                       |
| L2 (Assisted)   | Worktree modifications + bot review PR when `delivery: pr_create`; human merges fix PR. Auto-merge limited to path allowlist. `delivery: issue_create` (L2 and above only) opens Issues for findings, bounded by `finalize_issue_limit` | Consider L3 after stabilization |
| L3 (Unattended) | Only when denylist + budget cap + metrics + human gate are all established                                                                                                                                                              | Only after conditions are met   |

L1 → L2 migration checklist:

- State file schema is documented
- SKILL.md includes build / test commands
- Maker and checker are separate sessions
- Denylist explicitly includes auth, payments, secrets, and infrastructure
- Auto-merge eligible paths are restricted via allowlist
- Daily token cap and maximum sub-agent count are configured

### Token Budget Management

Token costs tend to increase quadratically as conversation accumulates.

**Implemented controls** (detect + finalize path):

| Mechanism         | Location                                                                                                  | Behavior                                                                                                                                                                                                                                                                                                                                                                                             |
| ----------------- | --------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Per-loop policy   | `.loop/loop-budget.json` (`max_runs_per_day`, `max_tokens_per_day`, `max_cost_usd_per_day`)               | Overrides `budget_max_*` inputs on `loop-detect` when present                                                                                                                                                                                                                                                                                                                                        |
| Attempt cap       | Caller `agent_loop_max_attempts` → `AGENT_LOOP_MAX_ATTEMPTS`                                              | Bounds Agent→Verify retries in `loop-execute`; not read from `loop-budget.json`. The checker prompt states the mode, the attempt, and the cap; REGRESSION mode starts only after a checker has judged the branch. The checker skill owns what each mode rejects                                                                                                                                      |
| Session caps      | `agent_maker_max_budget_usd` (default 5), `agent_checker_max_budget_usd` (default 3), `agent_*_max_turns` | Spend is the main limit of one agent session (`claude --max-budget-usd`); the turn cap is only a runaway stop. A capped maker is rejected without a checker session, after the path guards, and the next attempt continues from its partial work. A capped checker never approves and ends the run (fail closed)                                                                                     |
| Daily aggregation | `loop-detect` reads `.loop/loop-run-log.md`                                                               | Skips execute when today's runs or tokens exceed the cap, or a cap or a logged token count cannot be read (`skip_reason=budget`)                                                                                                                                                                                                                                                                     |
| Measured usage    | `loop-execute` output `usage_json`                                                                        | Passed through finalize into `loop-run-log` for the next detect cycle                                                                                                                                                                                                                                                                                                                                |
| Usage breakdown   | `usage_json.sessions` / `usage_json.by_model`                                                             | One record per agent session (`role`, `attempt`, `model`, tokens, cost, `end_reason`) so a maker/checker run mixing models reports cost per model; flat totals stay the budget guard's input. `end_reason` is why the claude CLI ended the session (for example `completed`, `max_turns`, `api_error`); it is absent when none was reported, and an early end is also a `::warning::` in the job log |
| Retention         | `loop-run-log`                                                                                            | Prunes JSONL entries older than 30 days                                                                                                                                                                                                                                                                                                                                                              |

Example policy entry (matches dogfood `.loop/loop-budget.json`). `loop-detect` consumes only `max_runs_per_day`, `max_tokens_per_day` and `max_cost_usd_per_day`; under a token or cost cap, a run of today whose usage cannot be read stops the next run (fail closed). `max_attempts_per_run` in the file is unused — set attempt limits via `agent_loop_max_attempts` on the caller:

```json
{
  "loops": {
    "changelog": {
      "max_attempts_per_run": 3,
      "max_runs_per_day": 5,
      "max_tokens_per_day": 1000000
    },
    "ci-sweeper": {
      "max_attempts_per_run": 3,
      "max_runs_per_day": 50,
      "max_tokens_per_day": 1000000
    },
    "docs-updater": {
      "max_attempts_per_run": 3,
      "max_runs_per_day": 5,
      "max_tokens_per_day": 1000000
    }
  }
}
```

Cost compression patterns:

| Pattern                                 | Token Reduction Rate (reference)  |
| --------------------------------------- | --------------------------------- |
| Scope limitation (sub-agent separation) | ~40%                              |
| Coordinator/specialist separation       | ~54%                              |
| Context trimming (every 10-15 calls)    | ~23%                              |
| Prompt caching (fixed prompts)          | Up to 90% for fixed portions only |

Design countermeasures:

- Execute triage path with an inexpensive model, invoke a powerful model only when actionable items exist
- Early exit when detect finds no actionable items or budget is exhausted (cobusgreyling ci-sweeper: ~5k tokens green no-op reference)
- Context reset at phase boundaries (triage → fix → verify)
- Enforce daily run/token caps in `loop-detect`; treat Slow Down stop conditions as operational policy on top of those caps

### Worktree Isolation

For L2 and above where auto-fixes are performed, branch isolation is mandatory. All supported engines (`claude`, `copilot`, `codex`, `cursor`) run as CLI engines under `ci-loop-agent.yaml`.

**Engine execution model:**

| Level | Path                                                                 | Branch / working directory                                  |
| ----- | -------------------------------------------------------------------- | ----------------------------------------------------------- |
| L1    | `loop-agent-once`                                                    | Read-only on the checked-out workspace (no worktree branch) |
| L2/L3 | `loop-worktree-setup` → `loop-execute` (bundle and cleanup internal) | Isolated worktree path and agent branch                     |

**Unified contract**: `ci-loop-agent.yaml` L2/L3 outputs `{ branch, has_changes, verdict, reason, attempts, open_rejections, usage_json, notify_context_json }`. `has_changes` means `loop-execute` wrote a bundle of the agent branch (commits not on the base branch); the agent job never pushes, and `loop-finalize` verifies the bundle and pushes the branch. Verification runs inside `loop-execute` (separate checker session); finalize and `loop-notify-pr` consume those outputs for all engines. A rejection decided by the deterministic `agent_report_check` is closed when that check passes on a later attempt (`rejections_resolve_open`): the checker session never receives the maker report, so it could not confirm the fix and would reject again.

**Worktree principles:**

- 1 item = 1 worktree
- If checker REJECTs, delete branch to discard all changes
- Delete worktree after task completion

**Procedure for adding a new engine:**

1. Add the engine to the `engine` input enum and install/run paths in `loop-install-cli` / `loop-agent-once` / `loop-execute`
2. Keep L2/L3 on the shared `agent-l2` job (`loop-worktree-setup` + `loop-execute`); do not add a separate Action-managed branch path

### Denylist / Least Privilege

MCP connectors and file modifications follow the principle of least privilege.

The platform default denylist is defined once, as `DEFAULT_EXECUTE_DENYLIST` in `.github/actions/lib/loop/edit_paths.sh`, and always applies: a caller's `agent_edit_denylist` is merged with it, so a caller adds repository paths (migrations, infrastructure, source trees) and can never remove an entry. It covers:

- secrets: `.env*`, `credentials*` and `secrets*` files and directories, private keys (`*.pem`, `*.key`, `*.p12`, `*.pfx`, `id_rsa*`, `id_ed25519*`, `id_ecdsa*`, `id_dsa*`);
- agent CLI configuration that executes code or grants tools: `.claude/settings*.json`, `.claude/hooks/**`, `.mcp.json`, `.github/mcp.json`, `.github/hooks/**`, `.github/copilot/settings.json`, `.cursor/hooks.json`, `.cursor/hooks/**`, `.cursor/cli.json`, `.cursor/mcp.json`, `.codex/**`, `.kiro/hooks/**`, `.kiro/settings/**`, and the `.kiro` and `.vscode` paths themselves (a symlink in their place);
- files a developer machine runs on its own: `.husky/**`, `.pre-commit-config*.yaml`, `.vscode/tasks.json`, `.vscode/settings.json`.

Judgement calls: `credentials*` and `secrets*` match any file name that starts so (`docs/secrets-policy.md`), an accepted fail-closed over-block. Instruction content (`CLAUDE.md`, `AGENTS.md`, `.claude/skills/**`, rules) is not on the list. Hook directories (`.claude/hooks/`, `.cursor/hooks/`, `.github/hooks/`) are on the list because the denied settings files execute the scripts in them; a hook script kept elsewhere stays the caller's job. The portable `detect_refactor.sh` skill script cannot source the platform library and keeps a hand-aligned scan-exclusion list of the same intent.

**Checker and agent configuration.** The checker runs in the maker's worktree with the project's agent configuration loaded (`claude --setting-sources project` with `enableAllProjectMcpServers`, `copilot --allow-all-tools`, `cursor --approve-mcps`, codex MCP servers rendered from `.mcp.json`), while it holds the agent token. A maker steered by untrusted input could otherwise commit a hook or MCP server that the checker then executes. The design is: the maker can never change those files (denylist above, which also names the `.claude` and `.cursor` directories themselves so a symlink in their place is refused), and `verifier_run` evaluates the denylist against the maker's branch diff before the checker process starts, so a denylisted change never reaches the checker. Configuration already on the base branch is trusted content and is loaded as before. The same list is re-checked by `loop-finalize` before any push. The checker's read-only rule holds for every engine: `verifier_run` records HEAD and a content hash of the working tree (tracked and untracked files, excluding `.loop/`, so a second edit of an already-dirty file is seen too) before and after the session, and the snapshot also covers `GITHUB_WORKSPACE` when it is another directory (cursor and other engines may write the default checkout). A snapshot that cannot be recorded fails closed: when the one before the session fails, `verifier_run` writes REJECT and does not start the checker; a tree that cannot be read after the session counts as changed. A difference is a failed run, not a retry: `verifier_run` writes REJECT, `denylist_blocked` and `checker_tampered`, and `loop.sh` stops without another attempt (a later attempt would commit the checker's edits as maker work and could approve them), so nothing is delivered. This matches a denylist hit, which also blocks delivery; the tree is not silently restored. Every claude session sets `REVIEW_GATE_DISABLED=1`, because the project's Stop hooks load with the settings and a review gate would end the session on a review hand-back instead of the report; the checker also gets `--add-dir` for the verifier skill directory, where its output contract lives outside the checker worktree.

Per-tier permissions:

| Tier | Allowed Scope                                                                                                                            |
| ---- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| L1   | Read-only. Write only to PR comments                                                                                                     |
| L2   | Limited write to approved paths. Branch creation permitted. Issue creation (`issue_create`) permitted, bounded by `finalize_issue_limit` |
| L3   | Write to paths within allowlist. Auto-merge requires allowlist                                                                           |

### Multi-loop Coordination

5 principles when multiple loops operate on the same repository:

1. **Shared workflow concurrency**: Scheduled and `workflow_run` `on-loop-*.yaml` callers and `on-loop-state-promote.yaml` share `loop-state-<state_branch>` so detect sees fresh state before execute; entity-event callers key the group per Issue / PR for responsiveness. The `schedule` runs of `on-loop-github-issue-autofix` and `on-loop-github-issue-triage` also use `loop-state-main`, so scheduled autofix and triage serialize with each other. Autofix runs from the schedule and from the Webhook use different concurrency groups but the same per-Issue state key, so the pending state blocks the second run only after the first run has written it (not yet confirmed on GitHub)
2. **State file separation**: Each loop has its own JSON state file (`.loop/state-<loop_name>.json`); metadata commits land on `state_branch`, not fix-PR heads
3. **Role separation**: Loops share platform actions but use distinct `loop_name`, budgets, and detect scripts — autonomy level (`L1`–`L3`) is per caller, not per loop category
4. **Unified denylist**: All loops share the one platform default denylist, merged with each caller's own entries
5. **Aggregated budget management**: Token consumption across loops is aggregated in `.loop/loop-run-log.md` against `.loop/loop-budget.json`

**Evolution:** Loops act on integration branches and PR heads via `target_matrix` and caller `with:` inputs (`detect_branch_match`, `detect_pr_enabled`, `level`). See [Multi-Branch Loops Design](multi-branch-loops-design.md) and [Loop Caller Workflows Design](loop-caller-workflows-design.md).

Cross-loop serialization uses shared workflow concurrency (`loop-state-<state_branch>`) on scheduled and `workflow_run` `on-loop-*.yaml` callers so detect runs on fresh state before execute. See [Multi-Branch Loops Design](multi-branch-loops-design.md#cross-loop-coordination-workflow-concurrency).

### Intake Gating (Self-Retrigger Prevention)

Event-driven callers mutate the very objects they listen to: triage applies labels and posts comments on Issues, revise comments on PRs. GitHub suppresses that cycle for `GITHUB_TOKEN` — events raised with it start no workflow run — but loops authenticate as the maintenance GitHub App, and an installation token **does** raise intake events. Self-retrigger prevention is therefore explicit in every caller, never inherited from the platform.

Four recurring shapes, all observed in this repository:

| Class             | Shape                                           | Example                                                            |
| ----------------- | ----------------------------------------------- | ------------------------------------------------------------------ |
| Self-retrigger    | A loop's own side effect matches its own intake | Triage applies `documentation`, re-entering `issues: labeled`      |
| Overlapping entry | One intent expressed by two events              | `opened` plus a hand-applied `needs-triage` on the same Issue      |
| Fan-out           | One upstream act raises N events                | One push completes 7 CI workflows, each raising `workflow_run`     |
| Layer drift       | `on:` / `if:` admit more than detect accepts    | Nine labels admitted at `if`, four accepted by `should_skip_issue` |

Layer drift is the one that hurts. Detect refusals are correct but late: workflow-level `concurrency` holds a run `pending` **before** job conditions are evaluated, so an event destined for refusal still queues ahead of real work. Refuse at the `if` layer (invariant 9) and the run is skipped without entering the queue.

| Caller                         | Intake                                                                          | `if` gate                                                                                                                                                                                                                                                                                                                                                                                                 |
| ------------------------------ | ------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `on-loop-github-issue-triage`  | `issues` opened/reopened/labeled, `issue_comment`, `schedule` (daily), dispatch | Webhook `issues`: non-bot sender; no `triage:failed`; no `loop:code-review`; labels limited to `needs-triage` / `triage:needs-info`. `issue_comment`: Issue (not a PR) with `triage:needs-info` and without `triage:failed`; non-bot sender and comment author; comment author is MEMBER / OWNER / COLLABORATOR on every repository. `schedule`: runs only when the `list` job returns at least one Issue |
| `on-loop-github-issue-autofix` | `issues` labeled, dispatch, `schedule` (daily)                                  | `loop` job: not `schedule`; `issues` only when `label.name == 'autofix'`. `loop-scheduled` job: `schedule` only                                                                                                                                                                                                                                                                                           |
| `on-loop-github-pr-revise`     | comment webhooks, dispatch                                                      | Non-bot comment author; `@loop` mention; PR-attached comments only                                                                                                                                                                                                                                                                                                                                        |
| `on-loop-ci-sweeper`           | `workflow_run` completed                                                        | Same-repository head; `failure` / `startup_failure` only                                                                                                                                                                                                                                                                                                                                                  |
| `on-loop-state-promote`        | `pull_request_target` closed                                                    | `loop-automation` label                                                                                                                                                                                                                                                                                                                                                                                   |
| `on-loop-code-review`          | `schedule`, dispatch (no Webhook intake)                                        | None needed; the created Issues carry only `loop:code-review`, which no loop listens to (invariant 10)                                                                                                                                                                                                                                                                                                    |

**Schedule path and Webhook path.** A caller that adds a `schedule` intake keeps the two paths on disjoint Issues: the `if` gate in the table above rejects `loop:code-review` Issues on the Webhook `issues` branch, so only the schedule path handles them. The `issue_comment` branch intentionally does not reject them, so a human answer on a `triage:needs-info` Issue still re-triages it. Schedule runs use the `loop-state-main` concurrency group because the run-log is pushed to `main`.

For autofix, the `autofix` label separates the paths: the scan mode of the autofix detect script excludes Issues that carry `autofix`, so the Webhook path handles them, and the `loop-scheduled` job (L2) handles the rest. The scan lists a set of Issues and decides nothing about a fix; each item is still checked by detect and by the platform (state, circuit breaker). See [Issue Autofix Workflow Design](workflows/loop-github-issue-autofix-workflow-design.md#intake-paths).

**Lister script (third layer).** The schedule path adds a layer between the `if` gate and detect: a lister script (`scripts/self/loop/list_triage_issues.sh`) that builds the set of candidate Issues for a matrix. The lister builds a set only. Detect still judges each Issue (see invariant 6). The `loop` job's `if` for `schedule` is gated by the lister count, not by a mirror of detect.

Classification labels a triage agent applies itself (`bug`, `feature`, `question`, `documentation`) must stay out of its own intake allowlist, and so must `triage:ready`: detect skips an Issue that carries it, so admitting the event only queues runs that end in a skip.

Fan-out has no `if`-layer remedy: `workflow_run` raises one event per upstream workflow, and `on-loop-ci-sweeper` shares the `loop-state-main` group with six other callers, so its group cannot be re-keyed per commit without giving up cross-loop state serialization. Duplicate runs are absorbed downstream instead, by the run ledger and the daily budget. Run count is not agent-execution count for this caller.

### Failure Mode Countermeasures

| Symptom                                         | Cause                                                      | Countermeasure                                                                                                                      |
| ----------------------------------------------- | ---------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| Same PR auto-fixed 5+ times                     | Weak checker (Infinite Fix Loop)                           | Retry limit of 3. Replace checker with a more powerful model                                                                        |
| CI fails but checker approves                   | Test execution skipped (Checker Theater)                   | "Look for reasons to reject" framing. Make test output mandatory                                                                    |
| Closed items accumulate in `.loop/state-*.json` | No pruning (State Rot)                                     | 30-day prune of aged `pull_request:*` keys (no `pending`, any outcome) and aged per-item `#` keys; one file per `loop_name`         |
| Team cannot understand change intent            | Auto-merge expansion (Comprehension Debt Spiral)           | Mandatory weekly digest. Route medium-risk to human gate                                                                            |
| Triage keeps retrying the same Issue            | Agent failures leave no label, so the Issue stays eligible | Retry limit of 3 for triage; see [Issue Triage Workflow Design](workflows/loop-github-issue-triage-workflow-design.md#intake-paths) |
| Quality degrades due to context bloat           | Unlimited conversation history accumulation (Context Rot)  | Reset at phase boundaries. Trim every 10-15 calls                                                                                   |

### Design Invariants

Absolute rules that must never be violated regardless of loop type, level, or engine. Use these as the primary checklist during design review.

1. **Agent never writes to integration branches directly during Execute** — Maker edits run in an isolated worktree. At **L2**, integration-branch changes reach `to.branch` only via a fix PR. At **L3** with `delivery: pr_create`, **Finalize** opens the fix PR with auto-merge enabled; direct push to an integration branch is not supported. `delivery: pr_push` pushes to an existing PR head only (see [Finalize strategy matrix](#finalize-strategy-matrix))
2. **Checker never modifies the repository** — Verify phase is strictly read-only
3. **Detect never writes state** — State changes only in Finalize
4. **Finalize never changes source under repair** — It persists outcomes (PR, push, state, `.loop/*` metadata). Application/documentation files being fixed are not edited in Finalize
5. **State advances only through Finalize** — No other phase may commit to the state file
6. **Each phase communicates only via outputs/inputs** — No implicit filesystem coupling between jobs; **no second detect script invocation in the caller**. A lister script builds the set of targets only; detect (each cell's `detect_issue.sh`) judges whether to run, and the lister output is not a detect result. See [Intake Gating](#intake-gating-self-retrigger-prevention) (Lister script)
7. **Checkout is the caller's responsibility** — Composite Actions must not perform the job checkout internally or switch it; a target branch or PR head goes into a separate worktree (Invariant 11)
8. **Every decision is traceable** — Each phase must produce structured output sufficient to reconstruct why a decision was made (skip reason, reject reason, outcome)
9. **Admission is judged in one place** — Whether a run may proceed (entity state, head origin (fork), actor trust, mention, pending, circuit breaker, budget) is decided by one gate, not by each layer. A detect script reports facts about its entity and does not re-implement a shared judgement. An event-driven caller's job `if` holds only static, cheap filters that stop self-retrigger or abuse (bot sender, event type, label name, and an author association or mention check that is a strict subset of what the gate refuses); it never bypasses a gate check, and never turns one off by repository visibility. A new skip condition is added to the gate with a test, never to a second layer. The gate lives in `.github/actions/loop-detect/lib/internal/admission.sh` (see the gate design spec); detect scripts hand it their facts as `result.gate`. See [Intake Gating](#intake-gating-self-retrigger-prevention)
10. **`issue_create` never creates a Webhook intake** — A caller with `delivery: issue_create` never puts a Webhook intake label (`autofix`, `needs-triage`, `triage:needs-info`) in `finalize_label_allowlist`, because the label would raise an event that starts another loop on the created Issue. A bats test checks every caller. See [Intake Gating](#intake-gating-self-retrigger-prevention)
11. **Each kind of data has one source** — Code that runs with a write token and the budget file come from the trusted checkout, state from `origin/<state_branch>` (`lib/loop/state_snapshot.sh`), and target content from a separate worktree (`lib/loop/target_tree.sh`); the trusted checkout never switches to a target, and a fork pull request head is never admitted. See [Trusted ref](multi-branch-loops-design.md#trusted-ref)
12. **Security decisions follow three classes** — A boundary violation (denylisted path, tampered tree, unsafe path name, untrusted text reaching an execution path) stops the run with no retry and nothing reaches a remote. A fact, checksum, signature, token or value that cannot be read or checked fails closed, with no silent fallback to a weaker path. A risk that cannot be fixed is kept only with a `NOTE: accepted: <risk>. Why: <reason>. Revisit: <condition>` in the file header. Ordinary quality or scope failures (checker REJECT, allowlist miss) keep their retry. The rule table lives in [CLAUDE.md § Security decisions](https://github.com/y-miyazaki/config/blob/main/CLAUDE.md#security-decisions-must)
13. **A loop that edits files and reads untrusted text runs no repository code** — A loop that lets its agent edit files and whose input includes text a non-maintainer can write (Issue body, PR comment, CI log) allows its agent no repository script or test (`validate.sh`, Bats, a linter with a repository config), because running one executes code that text's author can influence. Its Bash allowlist holds read-only commands, validation is left to CI, and the maker instructions and checker criteria say so. A loop with trusted input only (`refactor`) may allow validation scripts and denies `Edit(.claude/skills/**)`. Permission minimization is the layer this repository enforces; environment scrubbing and egress limits need a runner-level tool and are recorded in [Loop Engineering Risks](loop-engineering-risks.md)

### Agent Credential Isolation

The agent jobs (`agent-l1`, `agent-l2`) hold no GitHub write credential: they do not resolve an App or `GH_TOKEN` token and use the read-only job `github.token`. The agent branch is handed to `finalize-l2` as a git bundle artifact. `loop-finalize` (Push Agent Branch) validates the branch name, the bundle, and the changed paths (allowlist, denylist, `.github/workflows/`), then pushes with the resolved write token. Anything the agent job outputs (`verdict`, `has_changes`, `branch`) is untrusted input to finalize.

Residual risks that this design does not remove:

- **Self-reported values:** `verdict`, `has_changes`, and `finalize_outcome_override` come from the agent job. A forged `APPROVE` can reach a `pr_push` update of a human PR and an L3 auto-merge; the pushed content is bounded by the finalize path checks. There is no separate read-only checker job yet.
- **Artifact overwrite via the runtime token:** every job holds the Actions runtime token, which can write artifacts. The bundle name is predictable, so the agent could upload first under that name; the upload step does not set `overwrite: true`, and finalize still verifies whatever it downloads.
- **Caches written via the runtime token:** the runtime token can also write Actions caches. `loop-execute`, `loop-agent-once`, and `loop-install-cli` disable the `setup-node` and `setup-uv` caches so their post steps do not save agent-written content, but an agent can still write a cache directly with the runtime token.
- **Pushed workflows run with secrets:** a pushed `.github/workflows/` change (allowed for callers whose allowlist has a `.github/` pattern, such as ci-sweeper) runs on `on: push` with repository secrets.
- **`issue_create` writes Issues from agent output:** a forged `APPROVE` makes Deliver Message open Issues with the App token, with agent-written titles and bodies. The damage is bounded by the `finalize_script` re-verification, `finalize_issue_limit`, the fingerprint dedup, the sanitizing of forged markers and mentions, and the fixed `finalize_label_allowlist`. The agent job still holds no write credential.
- **Narrowed, not removed:** `on-ci-mise-update-lock.yaml` (and `on-ci-apm-update-lock.yaml`, which runs `apm install` and commits `apm.lock.yaml` and the synced agent files) run with the maintenance App secrets on the pushed tree, so their push triggers are limited to `main` and `renovate/**` (they commit `mise.lock` or the APM lockfile onto Renovate branches). An agent branch no longer reaches them. A person with write access can still create a `renovate/**` branch that touches `mise.toml` (or `apm.yml`); that exposure remains.
- **Engine credential:** `AGENT_TOKEN` stays in the agent job. For the copilot engine it is a GitHub PAT, see [GitHub Workflows Design](../github-workflows-design.md).

### Metrics

Key indicators for evaluating loop health. Measurement infrastructure is not required at L2, but these definitions guide L3 promotion decisions.

| Metric                    | Definition                                                                        | Target (L2)                                           |
| ------------------------- | --------------------------------------------------------------------------------- | ----------------------------------------------------- |
| Approval Rate             | APPROVE / (APPROVE + REJECT) per period                                           | > 70%                                                 |
| Skip Rate                 | skip=true / total executions                                                      | Context-dependent (high is fine for stable repos)     |
| Average Runtime           | Wall-clock time from trigger to finalize                                          | < 15 min                                              |
| Token Usage               | Total tokens consumed per execution (agent + checker), recorded in `loop-run-log` | Daily hard cap via `loop-detect` + `loop-budget.json` |
| PR Merge Rate             | Merged PRs / Created PRs                                                          | > 80%                                                 |
| Human Override Rate       | PRs closed or edited by humans / Created PRs                                      | < 30%                                                 |
| Consecutive Failure Count | Sequential rejected or errored runs                                               | Alert at 3+                                           |

**L3 promotion gate**: A loop may be promoted to L3 only when Approval Rate > 80%, PR Merge Rate > 90%, and Human Override Rate < 10% over a 2-week window.

### Retry Policy

Defines how a loop behaves when an execution fails or is rejected. This section covers **detect cursor** (`targets[key].last_sha`) and **outcome metadata** — not the merge-gated `pending` block written at L2 fix-PR creation (see [State cursor (general rule)](#state-cursor-general-rule) under Finalize).

**Retry scope**: Retry occurs across cron executions, not within a single Workflow run. A single run either succeeds or fails — it does not self-retry. The only exception is the state push race retry described under [STATE Files](#state-files).

**State Transition Diagram:**

```mermaid
stateDiagram-v2
    [*] --> Idle

    Idle --> Detecting : cron / workflow_dispatch

    Detecting --> Skipped : no actionable changes
    Detecting --> Detecting : detect script error\n(workflow fails, state unchanged)

    Skipped --> Idle : next cron

    Detecting --> Executing : changes found

    Executing --> NoChanges : agent produces nothing
    Executing --> Verifying : has_changes=true
    Executing --> Idle : cancelled\n(state unchanged)

    Verifying --> Approved : verdict=APPROVE
    Verifying --> Rejected : verdict=REJECT

    Approved --> PRCreated : finalize creates fix PR\n(pending; last_sha unchanged)
    Rejected --> BranchDeleted : finalize deletes branch\n(metadata; last_sha unchanged)

    NoChanges --> Idle : state: unchanged or rejected\n(metadata)
    PRCreated --> Idle : on-loop-state-promote\npending → last_sha on merge
    BranchDeleted --> Idle : same commits re-eligible\nuntil circuit_breaker
```

**Key invariant (multi-branch L2 `pr_create`):** `last_sha` advances when the **fix is accepted** (fix PR merged via `on-loop-state-promote`, or `pr_push` in the same finalize run) — not merely because Finalize ran. On REJECT, `state_write_mode=metadata`: outcome and `consecutive_failures` update, but **`last_sha` does not advance** so the same commit range stays eligible until humans land a fix or the circuit breaker pauses the loop.

**Why not advance `last_sha` on REJECT?** Advancing would skip the failing range permanently — the loop would never revisit commits that still need repair. That is worse for doc-drift and changelog loops where the underlying issue remains until someone merges a correct fix. Cost: the same range may be re-detected until `consecutive_failures` triggers `skip_reason=circuit_breaker` (default threshold 3). **ci-sweeper** adds run-ledger dedupe by `workflow_run_id` for CI-failure triggers.

**Policy by failure type:**

| Failure Type                                                                                                                                                            | Behavior                                                                                                                                                                                                                 | `last_sha`                         | State Record                                                    |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------- | --------------------------------------------------------------- |
| Detect failure (script error)                                                                                                                                           | Workflow fails. No state update. Next cron retries from same SHA                                                                                                                                                         | No change                          | No change                                                       |
| Agent produces no changes (actionable)                                                                                                                                  | Finalize records `rejected` when `agent_unchanged_verdict=REJECT`                                                                                                                                                        | No change (`metadata`)             | `outcome: rejected`                                             |
| Maker agent exits non-zero with no diff (engine or credential failure) with no tokens spent (measured for `claude` and `cursor`; `copilot` and `codex` stay `rejected`) | Finalize records `error`; not counted toward `consecutive_failures` (a bug is not wasted work). A non-zero exit after spending tokens (turn limit, timeout) stays `rejected`; a watch outcome or a diff takes precedence | No change (`metadata`)             | `outcome: error`                                                |
| Maker session hits its turn or spend cap (`claude` only)                                                                                                                | With a diff: rejected without a checker, retried from the partial work until `agent_loop_max_attempts`. Without a diff: `rejected` at once, whatever `agent_unchanged_verdict` says                                      | No change (`metadata`)             | `outcome: rejected` when the last attempt is capped             |
| Checker session hits its turn or spend cap (`claude` only)                                                                                                              | Its verdict is ignored and the run stops without another attempt; the branch is not delivered                                                                                                                            | No change (`metadata`)             | `outcome: rejected`                                             |
| Skill Watch (no code edit)                                                                                                                                              | Finalize records `watch`; ci-sweeper ledger may advance; no `consecutive_failures` increment                                                                                                                             | Loop-specific (ledger vs metadata) | `outcome: watch`                                                |
| Agent produces no changes (non-actionable)                                                                                                                              | Finalize records `unchanged`                                                                                                                                                                                             | No change (`metadata`)             | `outcome: unchanged`                                            |
| Checker REJECT                                                                                                                                                          | Finalize deletes branch, records rejection. Same commits re-eligible until circuit breaker                                                                                                                               | No change (`metadata`)             | `outcome: rejected`                                             |
| Checker APPROVE → L2 `pr_create`                                                                                                                                        | Fix PR created; `pending` written; `last_sha` advances on merge via `on-loop-state-promote`                                                                                                                              | Unchanged until merge              | `outcome: pr_created`                                           |
| Checker APPROVE → `pr_push`                                                                                                                                             | Push in same finalize run                                                                                                                                                                                                | Advances in same run               | `outcome: pr_pushed`                                            |
| Checker APPROVE → `issue_create`                                                                                                                                        | Deliver Message opens the new Issues (zero findings or only duplicates is valid); cursor advances in the same run, even when the report has no findings                                                                  | Advances in same run               | `outcome: issue_created` (`unchanged` when no Issue is created) |
| `finalize_script` or Deliver Message fails (`issue_create`)                                                                                                             | Issues already created remain. No state write; the next cron re-runs the same range. `consecutive_failures` does not change                                                                                              | No change                          | No change                                                       |
| Agent job cancelled (user/concurrency)                                                                                                                                  | Finalize does not run. No state update. Next cron retries from same SHA                                                                                                                                                  | No change                          | No change                                                       |

**Detect-script boundary (loop-detect ↔ skill):** loop-detect couples only on the **success-path interface** — exit 0, parseable JSON, `skip`, and fields used for matrix/prompt assembly. On **non-zero exit**, it echoes detect stdout verbatim and fails; it does **not** interpret skill error payloads (`status`, `message`, per-skill schema). Error shape is a skill/detect-script concern; the loop engine only observes the exit code.

**Design rationale**: Separating **detect cursor** (`last_sha`) from **outcome metadata** prevents silent skip of unfixed work while merge-gated `pending` prevents cursor races ahead of human review on L2 fix PRs. See [State delivery philosophy](multi-branch-loops-design.md#state-delivery-philosophy).

**Consecutive failure handling:**

| Consecutive Failures | Action                                                                                                                                                             |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 1                    | Normal — recorded in state                                                                                                                                         |
| 2                    | State records `consecutive_failures: 2`                                                                                                                            |
| 3+                   | Loop pauses (skip=true) until `last_run` is 30 days old, then one run is allowed through. No notification: the trip shows as run-log `skipped` (`circuit_breaker`) |

**Implementation**: The outcome mapping table (`lib/loop/outcome.sh`) decides how `consecutive_failures` changes per `target.key`: `rejected` and `pr_closed` (written by `on-loop-state-promote` when a loop PR closes without merge) add 1, `error` and `watch` leave it unchanged, anything else resets it. The breaker guards wasted cost (a rejected range is re-run until it trips), so a run that failed to run (`error`) does not count. `loop-detect` reads the per-target counter and sets `skip_reason=circuit_breaker` when it is 3 or more and `last_run` is inside the 30-day cooldown window. After that window one run is allowed through (half-open): `rejected` reopens the breaker for another 30 days, any other outcome closes it (the prune cooldown resets the counter). `loop-finalize` reads the stored count before that cooldown for a `rejected` run that was already at 3 or more, so the probe counts from 3 (to 4) rather than from 0. A missing or invalid `last_run` keeps the breaker open.

**State / ledger retention (30 days):** On each `loop-finalize` state write (`lib/write_state.sh`), prune `pull_request:*` keys older than 30 days (any outcome, no `pending`) and per-item `#` keys (`integration:<branch>#<key>`) with no `pending` and `last_run` older than 30 days, whatever the outcome. Watch keys (`integration:*`, …) are never deleted; aged reject metadata is cleared and `consecutive_failures` reset (cooldown), except for the key being written by a `rejected` or `pr_closed` run that was already at 3 or more (the run detect lets through after the breaker cooldown), which keeps counting. An `error` or `watch` run at that point gets the reset, so it closes the breaker. Keep `last_sha` / `pending`. CI sweeper run ledger (`update_run_ledger.sh`) drops `runs` entries with `updated_at` older than 30 days. Same window as `loop-run-log`. See [Loop State Targets Retention Design](../../superpowers/specs/2026-07-17-loop-state-targets-retention-design.md).

**Reject reason recording**: On REJECT, Finalize writes the checker's `reason` field to state. This enables future feedback loops where reject reasons are analyzed to improve prompts or detect systematic issues.

```json
{
  "targets": {
    "integration:main": {
      "last_sha": "abc123",
      "last_run": "2026-06-26T09:00:00Z",
      "outcome": "rejected",
      "consecutive_failures": 2,
      "last_reject_reason": "Changes included hallucinated API endpoint not present in codebase",
      "open_rejections": [
        {
          "files": ["docs/example.md"],
          "issue": "Hallucinated API endpoint not present in codebase",
          "fix": "Remove the invented endpoint or cite an existing one"
        }
      ]
    }
  }
}
```

**Relationship to Stop Conditions**: Retry policy operates below the Stop Conditions tier. If consecutive failures trigger a Kill-level stop condition, the loop is permanently disabled until manual intervention.

### Phase Contract

Defines the responsibilities, inputs, outputs, and boundaries for each phase of a loop execution. When creating a new loop, implement each phase according to this contract.

#### Detect

| Aspect              | Definition                                                                                                                                                                                                                                                                                                                                                         |
| ------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Responsibility**  | Determine whether actionable work exists. Output a structured description of what needs to be done                                                                                                                                                                                                                                                                 |
| **Input**           | Previous state (last_sha), repository contents                                                                                                                                                                                                                                                                                                                     |
| **Output**          | `should_run`, `skip_reason`, `target_matrix` (candidates with `target_json`, `prompt`, `verifier_context`, `result`), config passthrough                                                                                                                                                                                                                           |
| **May modify**      | Nothing. Read-only phase                                                                                                                                                                                                                                                                                                                                           |
| **Caller-specific** | Detection script path (omit `detect_script` for the built-in range detect: changed files between `last_sha` and `HEAD`, excluding `.loop/`, the state file, and the run-log file; no change skips the run, otherwise `verifier_context` holds `<since>..<head>` and up to 100 changed files), `agent_maker_instructions`, checker criteria, allowlist, PR metadata |
| **Generic**         | `loop-detect` (state read, guards including budget, detect invocation, prompt assembly via `.github/actions/loop-detect/lib/internal/build_constraints.sh`)                                                                                                                                                                                                        |

#### Agent (Execute)

| Aspect              | Definition                                                                                                                                                                                                  |
| ------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Responsibility**  | Produce code/content changes based on the prompt. Operate within the constraints defined by the Skill                                                                                                       |
| **Input**           | Prompt text, skill name, engine, model, level, `target_json` (Phase 1+)                                                                                                                                     |
| **Output (L1)**     | Read-only session result (no branch / verdict contract)                                                                                                                                                     |
| **Output (L2/L3)**  | Via `loop-execute` inside `ci-loop-agent`: `branch`, `has_changes`, `verdict`, `reason`, `attempts`, `open_rejections`, `usage_json`, `notify_context_json`                                                 |
| **May modify**      | Files within the Skill's allowed paths, on an isolated branch only (L2/L3)                                                                                                                                  |
| **Must not modify** | Files on denylist. Files outside allowed paths. Default branch directly. Holds no GitHub write credential and does not push (read-only `github.token`; the branch reaches the remote only through finalize) |
| **Contract**        | L2/L3 always outputs `{ branch, has_changes, verdict, reason, attempts, open_rejections, usage_json, notify_context_json }` regardless of engine strategy                                                   |

#### Verify

| Aspect             | Definition                                                                                                                                                                                                                                                                                    |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Responsibility** | Independently evaluate whether Agent output meets quality criteria. Default stance is reject                                                                                                                                                                                                  |
| **Input**          | Agent branch, base branch (from `target_json`), `agent_checker_skill_name`, `agent_checker_instructions`, denylist, allowlist, `verifier_context` (always wired; may be empty)                                                                                                                |
| **Output**         | `verdict` (APPROVE / REJECT), `reason` (string); on REJECT, structured `files` / `issue` / `fix` when possible (surfaced as `open_rejections`)                                                                                                                                                |
| **May modify**     | Nothing. Read-only phase                                                                                                                                                                                                                                                                      |
| **Must be**        | A separate agent session from the maker, run inside `loop-execute` (bounded Agent→Verify in `ci-loop-agent` L2/L3) — not a separate workflow such as a removed `ci-loop-verifier.yaml`                                                                                                        |
| **Evaluates**      | Semantic quality (factual accuracy, relevance, no hallucination). Does **not** re-run CI or linters. **May** evaluate whether the diff plausibly addresses caller-provided `verifier_context` (e.g. CI log excerpt) — required for [CI Sweeper](workflows/loop-ci-sweeper-workflow-design.md) |

#### Finalize

| Aspect             | Definition                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Responsibility** | Persist the outcome per `delivery`: push the verified agent branch from the agent job bundle (Push Agent Branch), open fix PR (`pr_create`), push to the PR head (`pr_push`), post the one Issue comment or PR review with allowlisted labels (`issue_comment`, `pr_review`; Deliver Message), open one Issue per new finding with the allowlisted labels (`issue_create`; Deliver Message), delete the agent branch on rejection and after `none` / `issue_comment` / `issue_create` / `pr_review`, update state, append run log, domain ledger (when applicable). **L2 `pr_create`:** write `pending` on fix PR creation; cursor advances only after merge via platform state promote — not at finalize success alone |
| **Input**          | `target_json`, execute outputs (`branch`, `has_changes`, `verdict`, …), `current_sha`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| **Output**         | PR URL and/or push result, updated state, run-log entry                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| **May modify**     | `.loop/*` persistence on `LOOP_STATE_PUSH_BRANCH`; PR/branch operations per strategy — not source files under repair                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| **Must not**       | Perform ad-hoc notifications outside `loop-notify-pr`; trigger downstream workflows; apply maker edits to application/doc source                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |

When `target_json.to.pr_number` is set, `ci-loop-agent` runs `loop-notify-pr` as a **sibling step** immediately after `loop-finalize` (not nested inside the finalize action).

##### Finalize strategy matrix

`DEFAULT_LEVEL` is one switch. **Finalize behavior** is `delivery` + level:

| `delivery`      | L2                                                                                                                                                                        | L3                                                          |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| `pr_create`     | Create fix PR to `to.branch`                                                                                                                                              | Create PR + `pr_auto_merge` (allowlist + branch protection) |
| `pr_push`       | Merge the latest head, then push to the PR head `to.branch`; no new PR                                                                                                    | Same                                                        |
| `none`          | No push, no PR; agent branch deleted after APPROVE; nothing is delivered (a `finalize_script` may still run)                                                              | Same                                                        |
| `issue_comment` | Deliver Message posts one Issue comment (and allowlisted labels) from `message.md`; agent branch deleted                                                                  | Same                                                        |
| `pr_review`     | Deliver Message posts one `COMMENT` review from `review.json`; agent branch deleted                                                                                       | Same                                                        |
| `issue_create`  | Deliver Message opens one Issue per new finding in `issues.json` (dedup by fingerprint, capped by `finalize_issue_limit`); agent branch deleted; integration targets only | Same                                                        |

At L1 only `none` and `issue_comment` are valid, and `finalize-l1` runs `loop-finalize` with the message the agent wrote (passed as `message_json`).

**Do not** map `L3` → auto-merge alone. `pr_push` never enables auto-merge.

**Merge-gated cursor (all L2 `pr_create` loops):** Fix PRs carry domain files only. `loop-finalize` writes `targets[key].pending` to `state_branch` without advancing `last_sha`. `on-loop-state-promote.yaml` (`pull_request_target` `closed`, label `loop-automation`) promotes `pending.sha` → `last_sha` on merge or clears `pending` when closed without merge. Writes land only on `state_branch` (never on fix-PR heads). **Required for every loop that opens review PRs** — dogfood target: unified across `changelog`, `docs-updater`, and `ci-sweeper`. See [State delivery philosophy](multi-branch-loops-design.md#state-delivery-philosophy).

**GitHub API deliverables (github-issue-triage, stale-pr, code-review):** For `issue_create`, `finalize_script` writes `issues.json` (an array of `{title, body, fingerprint}`) and Deliver Message opens one Issue per finding that has no existing Issue carrying the same fingerprint marker, up to `finalize_issue_limit`; see [Loop Code Review Workflow Design](workflows/loop-code-review-workflow-design.md). For `issue_comment` and `pr_review`, the agent or `finalize_script` writes message files (`message.md` or `review.json`, optional `message_labels.json`) to `LOOP_MESSAGE_DIR`, and Finalize posts them once through Deliver Message with Meta and the footer, adding or removing only labels in the caller's `finalize_label_allowlist`. The agent does not write to GitHub for these deliveries. Other API actions (close, stale handling) still run in Execute via the entry skill. Platform work for Tier 2 loops is **caller permissions** (`issues: write` on the finalize job, `pull-requests: write` as needed) plus checker rubric for API outcome fit.

#### State cursor (general rule)

| Loop shape                            | When `last_sha` / entity cursor advances                                                                                                                                                          |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| L2 `pr_create` (worktree + review PR) | On fix PR **merge** via `on-loop-state-promote` (`pending` → `last_sha`)                                                                                                                          |
| `pr_push`                             | Same finalize run as successful push                                                                                                                                                              |
| Checker REJECT / unchanged            | **Does not advance** `last_sha` (`metadata` mode); same range re-eligible until circuit breaker or new commits                                                                                    |
| API-only / `has_changes=false`        | Same finalize run on checker **APPROVE** (entity cursor e.g. `last_issue_number` in `targets[key]`)                                                                                               |
| `issue_create`                        | Same finalize run on checker **APPROVE** with a pushed agent branch, even with zero findings; REJECT writes `metadata`/`rejected`; a `finalize_script` or Deliver Message failure writes no state |
| L1 report-only                        | Run-log always; cursor advance optional per workflow design — default **APPROVE → finalize updates cursor**                                                                                       |

No separate finalize strategy enum for comments/labels.

See [Loop Caller Workflows — Finalize (inside ci-loop-agent)](loop-caller-workflows-design.md#finalize-inside-ci-loop-agent).

#### Skill

| Aspect                 | Definition                                                                                                                                                                                                                                                                                                                      |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Responsibility**     | Define behavioral constraints for the Agent: what it can do, what it must not do, and how it should approach the task                                                                                                                                                                                                           |
| **Composition**        | Prompt template + allowed paths + behavioral rules + tool constraints                                                                                                                                                                                                                                                           |
| **Guarantees**         | Agent operating under a Skill will not modify files outside the allowed paths (enforced by Checker + denylist). Agent will follow the approach defined in the Skill                                                                                                                                                             |
| **Does not guarantee** | Correctness of output (that is the Checker's job). CI passing (that is CI's job)                                                                                                                                                                                                                                                |
| **Repository-neutral** | Distributable entry skills describe generic orchestration only. **Do not** hardcode consumer domain skill names or paths in skill `references/`. Stack routing (A') and named defer skills belong in caller `agent_maker_instructions` / `agent_checker_instructions` — see [CONTEXT — Stack Routing (A')](CONTEXT.md#language) |

#### Phase Boundary Rules

1. Each phase communicates only via GitHub Actions outputs/inputs — no shared filesystem state between jobs
2. A phase must not assume the internal implementation of a prior phase (no implicit side effects)
3. Checkout is the caller's responsibility. Actions operate on an already checked-out workspace
4. Error in any phase halts the pipeline (except Finalize, which runs on `always()` to record state)
