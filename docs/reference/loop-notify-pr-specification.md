# loop-notify-pr Specification

Platform specification for the comment that a loop posts on a pull request (PR) or Issue after finalize. The common policy is in [Loop Engineering Design](../explanation/loop-engineering/loop-engineering-design.md#external-triggers-and-comments).
Status: **implemented** — `loop-notify-pr`, `notify_context_json` in `.github/actions/`.

| Layer                          | Document                                                                                                   |
| ------------------------------ | ---------------------------------------------------------------------------------------------------------- |
| Invariants                     | [Loop Engineering Design](../explanation/loop-engineering/loop-engineering-design.md)                      |
| Targets / `detect_pr_denylist` | [Multi-Branch Loops Design](../explanation/loop-engineering/multi-branch-loops-design.md)                  |
| CI sweeper dogfood             | [CI Sweeper Workflow Design](../explanation/loop-engineering/workflows/loop-ci-sweeper-workflow-design.md) |

## Problem

When CI fails on a **human open PR**, the loop opens a separate **bot fix PR** targeting the PR head branch (`pr_create`). The human PR author has no in-thread signal unless the platform posts on the human PR.

When an Issue or a PR starts a run (`target_scope: entity`) and the run delivers nothing (agent error, checker REJECT, no change), the person who started it sees no result either.

## Goals

1. Post or update a single marker comment on the **human PR** (`target_json.to.pr_number`) when finalize runs for a `pull_request` target.
2. Include fix summary and **link to the bot fix PR** when finalize creates one (`pr_create`).
3. Prompt the author to merge or close the bot fix PR (L2) or note that it was auto-merged (L3).
4. Keep notification content platform-owned (Layers 1–2). Skill output is optional appendix only.
5. Post or update the same marker comment on the **Issue or PR that started the run** (`target_json.entity.number`) when the run delivered nothing.
6. Implement via shared `loop-notify-pr` action as a sibling step after `loop-finalize` in `ci-loop-agent` (not per-caller shell logic).

`loop-notify-pr` uses `notify_context_json` for its comments only. PR description composition is owned by `loop-finalize` (`render_pr_body.sh`).

## Non-Goals (v1)

- A comment for a run that was not admitted (untrusted actor, Bot, budget, circuit breaker, pending PR); the run log records it.
- Notifications for `integration` + `pr_create` (fix PR body is sufficient; no human PR in scope).
- Per-PR opt-in labels (`pr_require` / `ci-sweeper-ok`) — removed; use `detect_pr_denylist` only.
- Auto-merge of the **human PR** (only the **bot fix PR** is auto-merged at L3).
- Inline review comments per changed line (reviewdog-style).
- External channels (Slack, email, PagerDuty).

## Repository Prerequisites

| Prerequisite                                                                    | Owner           | Failure mode                         |
| ------------------------------------------------------------------------------- | --------------- | ------------------------------------ |
| `detect_pr_enabled: true` on ci-sweeper caller                                  | Loop maintainer | PR-head targets not enumerated       |
| `pull-requests: write` on finalize job, and `issues: write` for an Issue target | Caller workflow | `loop-notify-pr` cannot post comment |

## PR watch filters (`detect_pr_denylist`)

Comma-separated deny tokens processed by `loop-detect`. Fork heads are not a token: the admission gate always refuses them (`head_untrusted`).

| Token          | Behavior                                                                                 |
| -------------- | ---------------------------------------------------------------------------------------- |
| `draft`        | Exclude draft PRs                                                                        |
| `label:<name>` | Exclude PRs with label                                                                   |
| `wip_title`    | Exclude titles starting with `wip` or `[wip]` as a word, any case (`Wipe cache` is kept) |

**Dogfood default (ci-sweeper):**

```text
detect_pr_denylist: draft,label:no-loop
detect_pr_enabled: true
```

Bots excluded unless `detect_pr_bot_allowlist` lists them. No `pr_require` gate.

## When `loop-notify-pr` Runs

| Condition                                                                                              | Notify                                   |
| ------------------------------------------------------------------------------------------------------ | ---------------------------------------- |
| `target_json.to.pr_number` present (PR target)                                                         | Yes — all outcomes                       |
| `target_json.entity.number` present (entity target) and nothing was delivered (`outcome_is_delivered`) | Yes                                      |
| Entity target and the run delivered its result                                                         | Only to update an earlier marker comment |
| Neither number present (integration targets)                                                           | No                                       |
| Detect `should_run == false`                                                                           | No                                       |
| Execute skipped (budget, etc.)                                                                         | No                                       |

Invocation: **sibling step** in `ci-loop-agent.yaml` immediately after `loop-finalize`. Both finalize jobs run it with `if: always()`: `finalize-l1` (L1) when `target_json.entity.number` is set, and `finalize-l2` (L2/L3) when `target_json.to.pr_number` or `target_json.entity.number` is set.

## Notification Content Layers

### Layer 1 — Platform (required, machine-sourced)

| Field                         | Source                                                                                                                   |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------ |
| Loop name                     | `loop_name` input                                                                                                        |
| Actor (Meta `actor` row)      | GitHub App / bot login from token (`GET /user`); fallback `github-actions` on failure                                    |
| Outcome                       | finalize outcome enum                                                                                                    |
| Verdict                       | `APPROVE` / `REJECT` / empty                                                                                             |
| Reason                        | Finalize or agent failure message, else the execute `reason` (checker reject reason or unchanged reason); `—` when empty |
| Bot fix PR                    | URL/number from finalize when `pr_create` succeeded; row omitted otherwise                                               |
| Branch (Meta `branch` row)    | `target_json.to.branch` (PR head)                                                                                        |
| Target number                 | `target_json.to.pr_number`, else `target_json.entity.number` (Issue or PR per `entity.kind`)                             |
| Failed workflow               | `target_json.workflow_name` and `target_json.workflow_run_id` (URL built from the run ID); row omitted without a run ID  |
| Failing job                   | detect `failures[0].job_name`, shown only inside `fix_summary`                                                           |
| Loop run URL (Meta `run` row) | `${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}`                                    |
| Attempt (Meta `attempt` row)  | `attempts` / `agent_loop_max_attempts`                                                                                   |
| Level                         | L2 vs L3 (merge guidance vs auto-merge note)                                                                             |

### Layer 2 — Mechanical fix context (required when `has_changes == true`)

| Field           | Source                                                                             |
| --------------- | ---------------------------------------------------------------------------------- |
| `changed_files` | `git diff --name-only` vs checker baseline ref                                     |
| `diff_stat`     | `git diff --stat` (truncated)                                                      |
| `fix_summary`   | Template: `"Address CI failure in <job_name> (<workflow_name>)"` from detect facts |

Reject / unchanged explanations belong in the Layer 1 **Reason** row, not under Fix context.

Omit `### Fix context` when there is no mechanical diff and outcome is not `watch`.

L2 success messaging must include **merge or close the bot fix PR** guidance.

### Appendix — Skill (optional)

When `agent_report_overview` / `agent_report_summary` are present in `notify_context_json` (from agent `## Overview` / `## Summary`), render the overview before the platform table and the summary after it — same narrative density as the bot fix PR body.

Legacy `<!-- loop-agent-summary:v1 -->` block via `notify_context_json.agent_summary` is used only when `agent_report_summary` is empty.

## Comment Format

Marker: `<!-- loop-notify-pr:v1:{loop_name} -->`

### Template (normative structure)

```markdown
<!-- loop-notify-pr:v1:{loop_name} -->

## Loop notification: {loop_name}

### Overview

{agent_report_overview when present}

| Field      | Value                                  |
| ---------- | -------------------------------------- |
| Reason     | `{reason}` or —                        |
| Bot fix PR | [#{fix_pr}]({fix_pr_url})              |
| Failed run | [{workflow_name} #{run_id}]({run_url}) |

### Summary

{agent_report_summary when present}

### Changes

{changed_files + diff_stat when agent narrative present}

### Fix context

{Layer 2 bullets when agent narrative absent}

**Next step (L2):** Merge or close the bot fix PR above, then re-run CI on this PR.
**Next step (L3):** Bot fix PR will auto-merge when checks pass. Wait for CI on this PR after merge.
**Next step:** This run delivered nothing. Open the run in Meta for the details; to retry, repeat the action that started it or start `workflow_dispatch`.

{Meta block: Actor, Branch, Commit, Attempt rows and the shared footer}
```

The `Bot fix PR` and `Failed run` rows appear only when they have a value. The `Next step` lines are alternatives.

## Execute Output Extension

| Output                | Type          | Required | Description                          |
| --------------------- | ------------- | -------- | ------------------------------------ |
| `notify_context_json` | string (JSON) | always   | Machine context for `loop-notify-pr` |

Fields: `changed_files`, `diff_stat`, `fix_summary`, `agent_report_overview`, `agent_report_summary`, `agent_report_verification`, `agent_summary`, `baseline_ref`. The bot fix PR is not in this JSON; it reaches the action through the `fix_pr_number` and `fix_pr_url` inputs.

## `loop-notify-pr` Action Contract

Inputs and outputs are listed in `.github/actions/loop-notify-pr/action.yml`. Notes:

- `commit_sha` — set only after a successful `pr_push`; empty for `pr_create`
- Comment body includes bot fix PR link for `pr_create` finalize

**Failure policy:** `continue-on-error: true` on notify step.

## Resolved decisions

| Topic              | Decision                                                                       |
| ------------------ | ------------------------------------------------------------------------------ |
| Opt-in             | `detect_pr_denylist` deny list only; no label opt-in                           |
| Human PR automerge | Never — L3 auto-merge applies to **bot fix PR** only                           |
| Delivery           | ci-sweeper: `pr_create` to the PR head branch; pr-revise: `pr_push` by default |
| Marker scope       | `<!-- loop-notify-pr:v1:{loop_name} -->`                                       |

## Trigger thread UX (pr-revise)

When the workflow event carries `github.event.comment.id` (comment webhooks):

1. **Start ACK** — `ci-loop-caller` adds an `eyes` reaction on every gathered comment (fallback: the triggering comment) after detect `should_run=true`, when `trigger_comment_ack` is true (issue_comment, pull_request_review and pull_request_review_comment only; a review summary has no reactions, so only its inline comments get one).
2. **Done reply** — on a PR target, `loop-notify-pr` posts a short result reply after the marker upsert:
   - `pull_request_review_comment` → REST thread reply (`.../comments/{id}/replies`)
   - `issue_comment` → follow-up PR conversation comment (REST has no issue-comment thread)
   - `pull_request_review` → no reply (a review has no comment ID); the marker comment is the answer
3. **Marker comment** remains the run-level summary (`<!-- loop-notify-pr:v1:{loop_name} -->`).
4. Auto-resolve of review threads stays out of scope.

Helpers: `.github/actions/loop-notify-pr/lib/internal/trigger_thread.sh`.

## References

- [cobusgreyling ci-sweeper — comment on existing PR](https://github.com/cobusgreyling/loop-engineering/blob/main/patterns/ci-sweeper.md)
- [CI Sweeper Workflow Design](../explanation/loop-engineering/workflows/loop-ci-sweeper-workflow-design.md)
