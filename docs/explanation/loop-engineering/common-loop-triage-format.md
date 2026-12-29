# Loop Automation Report Format

> **Superseded layout:** Loop automation skills no longer sync shared `common-loop-*.md` into `references/`. Each skill owns its contract locally.

## Where rules live now

| Concern                                | Location                                                                                           | When loaded                                                                     |
| -------------------------------------- | -------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| Survey/apply report shapes             | `references/common-output-format.md` (+ `common-output-format-automation.md` when split)           | Every run                                                                       |
| Automation constraints + PR body rules | `references/category-automation-envelope.md`                                                       | Automation path only (`## Constraints` with `agent_edit_allowed`)               |
| PR synthesis templates                 | `assets/pr-body-template-survey.md`, `assets/pr-body-template.md`                                  | Automation synthesis                                                            |
| PR body link rules                     | `references/category-pr-body-links.md` per skill                                                   | Synthesis; see [loop-pr-body-skill-contract.md](loop-pr-body-skill-contract.md) |
| Loop PR body drift checks              | `bash scripts/self/apm/check_loop_pr_body_contract.sh` (via `sync_apm_artifacts.sh loop-contract`) | After editing loop skill templates/envelopes/link rules                         |
| Loop engineering doc placement         | [documentation-maintenance.md](documentation-maintenance.md) (repo canonical map)                  | When editing loop workflows/actions                                             |
| Platform PR composition                | [loop-pr-body-skill-contract.md](loop-pr-body-skill-contract.md)                                   | Workflow / maintainers                                                          |

## Edit gate

Automation runs branch on **`agent_edit_allowed`** from `## Constraints` (derived by `loop-detect` from `level` — L1 `false`, L2/L3 `true` — and injected during prompt assembly):

| `agent_edit_allowed` | Behavior                                                                          |
| -------------------- | --------------------------------------------------------------------------------- |
| `false`              | Survey — emit `### Candidates`; no file edits                                     |
| `true`               | Apply — edit within allowlist; emit `### Changes` / deferrals + `## Verification` |

Interactive runs resolve `agent_edit_allowed` from the request's intent: default survey (look, check, triage, survey, or only names the skill); a request that asks for changes to be made (for example fix, apply, update) → apply; unclear intent → survey and offer to apply. See each skill's `SKILL.md` Workflow.

## Four-plane contract (caller vs skill)

Loop callers configure four independent planes: autonomy, edit gate, artifact, and delivery ([Loop PR Body Skill Contract](loop-pr-body-skill-contract.md#four-plane-vs-validation-matrix)). Skills branch only on the edit gate and the artifact from `## Constraints`; they **must not** read `level` or `delivery`.

Spec: [Loop write target & delivery design](../../superpowers/specs/2026-07-23-loop-write-target-delivery-design.md). Caller reference: [loop-caller-inputs-reference.md](workflows/loop-caller-inputs-reference.md).

When `agent_edit_allowed: true`:

| `agent_edit_target` | Agent persists                                          |
| ------------------- | ------------------------------------------------------- |
| `fix`               | Source/docs/manifests within allowlist                  |
| `report`            | Structured file at `agent_report_file` within allowlist |

## Skills using this pattern

| Skill                | Survey primary   | Apply primary | Skip / defer subsection                  |
| -------------------- | ---------------- | ------------- | ---------------------------------------- |
| changelog            | `### Candidates` | `### Changes` | `### Skipped`                            |
| ci-sweeper           | `### Candidates` | `### Changes` | `### Deferred` (+ `### Watch` on survey) |
| docs-updater         | `### Candidates` | `### Changes` | `### Deferred`                           |
| github-issue-autofix | `### Candidates` | `### Changes` | `### Deferred` (+ `### Watch` on survey) |
| github-pr-revise     | `### Candidates` | `### Changes` | `### Deferred` (+ `### Watch` on survey) |
| refactor             | `### Candidates` | `### Changes` | `### Deferred`                           |
| tech-debt            | `### Candidates` | `### Changes` | `### Deferred`                           |
| test-gap             | `### Candidates` | `### Changes` | `### Deferred`                           |

## Overview and session metrics

Every run emits `## Overview` first, and automation runs append `## Session Metrics`. Rules: [Loop PR Body Skill Contract](loop-pr-body-skill-contract.md#what-the-skill-owns).
