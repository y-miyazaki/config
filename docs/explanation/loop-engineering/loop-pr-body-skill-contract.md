# Loop PR Body Skill Contract

Platform design for human-readable loop PR bodies. Skill-owned narrative; finalize-owned mechanical sections.

| Layer                       | Document                                                                                            |
| --------------------------- | --------------------------------------------------------------------------------------------------- |
| Readable PR body spec       | [Loop PR Body Readable Design](../../superpowers/specs/2026-07-21-loop-pr-body-readable-design.md)  |
| Automation PR rules         | Per-skill `references/category-automation-envelope.md` (load on automation path only)               |
| Report shapes               | Per-skill `references/common-output-format.md` (+ `common-output-format-automation.md` where split) |
| Hybrid composition (legacy) | [Loop PR Body Hybrid Design](../../superpowers/specs/2026-07-17-loop-pr-body-hybrid-design.md)      |
| Notify on human PR          | [loop-notify-pr Specification](../../reference/loop-notify-pr-specification.md)                     |

## Reference: APM Triage Panel

Loop PR bodies follow the same separation as [microsoft/apm `triage-panel`](https://github.com/microsoft/apm/blob/main/.github/workflows/triage-panel.md) and [`apm-triage-panel`](https://github.com/microsoft/apm/tree/main/.agents/skills/apm-triage-panel):

| Triage Panel                                   | Loop engineering                                                                 |
| ---------------------------------------------- | -------------------------------------------------------------------------------- |
| Workflow (`triage-panel.md`)                   | Caller workflow + `loop-finalize` (`render_pr_body.sh`)                          |
| Skill (`apm-triage-panel/SKILL.md`)            | `loop-*` skill (`SKILL.md` + references)                                         |
| Verdict template (`assets/triage-template.md`) | `assets/pr-body-template.md` per loop skill                                      |
| Workflow posts comment                         | `loop-finalize` composes PR body; `loop-notify-pr` posts the Issue or PR comment |
| Mechanical footer (ratification)               | `LOOP_META_FOOTER` via `loop_meta_build_block()`                                 |

### What the skill owns

- **Overview** — synthesized plain-language lead (trigger → problem → action). See [Overview contract](#overview-contract) below.
- **Summary** — `### Changes`, `### Deferred` (or domain equivalent), and optional domain subsections only. No Outcome line, no Suggested next action, no duplicate file lists.
- **Verification** — checks the agent already ran (pass/fail/skip/blocked). Interactive: agent obligation; loop PR: extracted as top-level `## Verification`.
- **Session report** — checker/logs only (`## Session Metrics`, domain bullets). Not copied into PR body.

Load `assets/pr-body-template.md` **at synthesis time only** (after triage/fix work), mirroring triage-panel step 7.

### Overview contract

`## Overview` is the first thing a human reads. Finalize passthrough only — the skill MUST emit review-ready prose.

| Rule        | Requirement                                                                                   |
| ----------- | --------------------------------------------------------------------------------------------- |
| Length      | As long as needed for a useful summary — prefer completeness over brevity                     |
| Structure   | **Trigger** → **Substance** → **Action** in plain language                                    |
| Audience    | Reviewer who has not read detect JSON, logs, or session report                                |
| Substance   | Name dominant categories, files, or failure types — add scope when many items                 |
| Links       | Link commit ranges and SHAs to compare or commit URLs when detect JSON supplies `compare_url` |
| Specificity | Name workflows/files/failure types when ≤3 items; otherwise category + scope                  |
| Omit        | Level, Target, run URLs, boilerplate, "see Summary below"                                     |
| Tone        | Factual, past tense for completed work; no emoji; ASCII in code spans                         |

**Passes** when the reviewer can state _why this PR exists_ without opening the diff.

**Fails** when Overview is automation boilerplate, metadata only, or defers all substance to Summary.

Per-skill required elements and examples live in each skill's `references/common-output-format.md`, `references/category-automation-envelope.md` (automation path), `references/category-pr-body-links.md`, and `assets/pr-body-template.md`. **Same filename under each loop skill does not mean same content** — templates, envelopes, and link rules are per-skill.

### What the platform owns

| Section              | Source                                                                                                                                                                                                                                                                                   |
| -------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `## Failure context` | `detect_result_json.failures[]` (ci-sweeper) — Workflow/Job/Run as Markdown links when URLs are present                                                                                                                                                                                  |
| `## Changes`         | git diff paths — **omitted** when agent Summary contains `### Changes` or `### Fixes Applied`; paths link to `blob/{branch}` when repository and branch are known                                                                                                                        |
| `<details>Meta`      | Collapsed key/value table: outcome, level, target, skip_reason, engine, model, tokens (with cache counts), rounds (maker, checker, rejected)                                                                                                                                             |
| Loop footer          | `LOOP_META_FOOTER` — the one fixed `<sub>Written by Loop Engineering (LE)…</sub>` line that closes every loop surface (PR body, PR comment, trigger reply, Issue comment, review), always present, always the same text; Meta is likewise unconditional on every surface and author type |

Finalize **passthrough** agent `## Overview`, `## Summary`, and `## Verification` with redact, truncate, and link only (links: [Source of truth](#source-of-truth)) — no table regeneration.

## Canonical result shape (interactive + loop PR)

Interactive runs and loop PR bodies share the same reader-facing sections (Meta and the footer are loop PR only):

```markdown
## Overview

<trigger → problem → action; plain-language summary for a reviewer>

## Summary

### Changes

<what was fixed — see list vs table rule>

### Deferred

<what was not fixed and why — omit subsection when empty>

### <Optional domain>

Architecture Proposal / Skipped / …

## Verification

<checks agent ran — see list vs table rule>

<details>
<summary>Meta</summary>

<loop PR only — finalize-owned key/value table>

</details>

<sub>Written by Loop Engineering (LE), an automation — not by a person. Review before acting.</sub>
```

### List vs table

| Case                                                           | Format                                                      |
| -------------------------------------------------------------- | ----------------------------------------------------------- |
| One item, one fact (e.g. single file path, one check)          | Bullet list                                                 |
| Two or more rows, or multiple columns (path + reason + change) | Markdown table                                              |
| Empty subsection                                               | Omit the `###` heading entirely (do not emit `_None_` rows) |

### Summary content to omit

Do **not** put these in **Summary** — they duplicate **Changes** / **Deferred** or belong elsewhere:

- `**Outcome:**` one-liners (exception: the `Outcome: watch` line of a run that changed no file, defined as the Watch marker in the output format of each skill that uses it)
- `### Suggested next action` (merge into Overview when a reviewer hint is needed)
- Top-level `## Changes` file bullets (agent uses `### Changes` table under Summary; finalize adds path list only as fallback)
- `### Validation` inside Summary (use top-level `## Verification` instead)

## PR body composition order

1. Caller `pr_body` prefix (when set)
2. `## Overview` (agent)
3. `## Failure context` (detect, when present)
4. `## Summary` (agent — `### Changes`, `### Deferred`, optional domain)
5. `## Verification` (agent)
6. `## Changes` (finalize — only when Summary lacks `### Changes` / `### Fixes Applied`)
7. `<details>` Meta (finalize)
8. Loop footer (finalize — the same `LOOP_META_FOOTER` line on every surface)
9. `Fixes #N` (finalize — only for an Issue target whose body has no closing keyword for that Issue)

## Skill checklist

Every loop automation skill MUST:

1. Define survey/apply report shapes in `references/common-output-format.md` (and `common-output-format-automation.md` when split).
2. Ship `references/category-automation-envelope.md` with `agent_edit_allowed` Constraints, PR body rules, and Session Metrics (automation path only).
3. Ship `assets/pr-body-template.md` and `assets/pr-body-template-survey.md` with fixed top-level headings and per-skill Overview examples (good/bad).
4. Branch on `agent_edit_allowed` from `## Constraints` only — do not branch agent behavior on caller `level`.
5. Instruct the agent to load the PR template at synthesis time when `agent_edit_allowed` is true in Constraints.
6. Keep `## Session Metrics` separate from PR-facing `## Summary` (no duplicate headings).
7. Overview MUST satisfy the [Overview contract](#overview-contract) — trigger, problem, action in plain language.
8. Ship `references/category-pr-body-links.md` with per-skill link rules — see each skill's file; enforced for presence and placeholder patterns by `check_loop_pr_body_contract.sh`.
9. List `references/category-pr-body-links.md`, `assets/pr-body-template.md`, and `assets/pr-body-template-survey.md` in the `SKILL.md` reference guide (an agent follows only what `SKILL.md` names); enforced by `check_loop_pr_body_contract.sh`.
10. Mark linkable items in templates with `<linked path>`, `<linked sha>`, `<linked workflow>`, or `<linked job>`, and state `Keep the table columns as written` in each template's rules block. Link and column drift is steered by these rules, not by a `check_agent_report.sh` REJECT.

Skills that write comments or reviews instead of a PR body (`github-issue-triage`, `github-pr-review`) ship `references/category-pr-body-links.md` for that text and list it in `SKILL.md`; `check_loop_pr_body_contract.sh` enforces both. The skill or its `finalize_script` writes only the text; `loop-finalize` (Deliver Message) posts the comment or review once and appends the marker, Meta and the footer.

## Source of truth

`check_loop_pr_body_contract.sh` checks **structure** (required files, headings, forbidden patterns) for all loop skills.

| Artifact                                                                            | Source of truth                                                 | Cross-skill content sync?                                                      |
| ----------------------------------------------------------------------------------- | --------------------------------------------------------------- | ------------------------------------------------------------------------------ |
| `assets/pr-body-template.md`, `assets/pr-body-template-survey.md`                   | per skill under `.apm/packages/<pkg>/.apm/skills/<loop-skill>/` | **No** — per-skill tables/examples                                             |
| `references/category-automation-envelope.md`, `references/common-output-format*.md` | per skill                                                       | **No**                                                                         |
| `references/category-pr-body-links.md`                                              | per skill                                                       | **No** — shared file-path rules may overlap; ci-sweeper adds workflow/job rows |
| `scripts/self/apm/check_loop_pr_body_contract.sh`                                   | `scripts/self/apm/`                                             | one script                                                                     |
| `.github/actions/loop-finalize/lib/internal/render_pr_body.sh`                      | `.github/actions/`                                              | one composer                                                                   |

`loop-finalize` also links what the agent left as a code span: a changed file path or a commit SHA found in the detect result becomes a markdown link in Overview, Summary, and Verification (`render_pr_body_linkify_agent_text` in `render_pr_body.sh`). Unknown paths, example paths, existing links, and fenced code stay as written. Agents should still follow the link rules; this is a safety net, not a substitute.

Edit link rules in the affected skill's `references/category-pr-body-links.md` directly. Templates mark linkable items with angle-bracket placeholders (`<linked path>`) only — not `https://github.com/org/repo/...` example links (markdown-link-check 404).

## Fixes / Deferred consistency

**Deferred** means the agent did **not** leave a fix in the final working tree for that path. Platform `## Changes` is mechanical (`git diff` paths from `loop-finalize`) — agent narrative MUST match git truth.

| Rule                  | Requirement                                                                                           |
| --------------------- | ----------------------------------------------------------------------------------------------------- |
| Mutual exclusion      | A path MUST NOT appear in both **Changes** and **Deferred**                                           |
| Git alignment         | Every path in `git diff` MUST appear in **Changes**                                                   |
| Deferred = no edit    | Do not leave modifications for deferred paths — revert stray edits before the final report            |
| Multi-attempt cleanup | If an earlier attempt edited a file later classified as deferred, revert those edits before synthesis |
| Platform **Changes**  | Omitted when Summary has `### Changes`; otherwise finalize adds git-diff path list                    |

**Passes** when Deferred paths are absent from platform `## Changes` and every changed file has a `### Changes` row with reason and change summary.

**Fails** when Deferred lists paths that still appear in `## Changes` (see [PR #454](https://github.com/y-miyazaki/config/pull/454): deferred docs still in git diff).

Before emitting PR `## Summary`, run `git diff --name-only` (or `git diff --cached --name-only` when staged) and reconcile **Changes** and **Deferred**.

## Mechanical validation (loop-execute)

Loops whose caller sets `agent_report_check` (`paths`: `ci-sweeper`, `docs-updater`, `refactor`, `tech-debt`, `test-gap`; `commits`: `changelog`) run mechanical format checks (`check_agent_report.sh`) before the LLM checker. Failures produce structured REJECT (no APPROVE until fixed).

### Four-plane vs validation matrix

| Plane     | Caller input                                                                                                                                    | Skill reads? | `check_agent_report.sh`                                                                                 |
| --------- | ----------------------------------------------------------------------------------------------------------------------------------------------- | ------------ | ------------------------------------------------------------------------------------------------------- |
| Autonomy  | `level`                                                                                                                                         | No           | No                                                                                                      |
| Edit gate | `agent_edit_allowed`                                                                                                                            | Yes          | Survey vs apply shape                                                                                   |
| Artifact  | `agent_edit_target`, `agent_report_file`                                                                                                        | Yes          | All listed skills use `### Changes` in apply shape (tech-debt lists the `agent_report_file` path there) |
| Delivery  | `delivery` (`pr_create`, `pr_push`, `none`, `issue_comment`, `issue_create`, `pr_review`; `issue_create` is L2/L3 and integration targets only) | No           | No                                                                                                      |

Checks include: required `## Overview` / `## Summary`, and `## Verification` in the apply shape only (the survey shape must not have it); `### Changes` when diff is non-empty; forbidden legacy sections (`Fixes Applied`, `Outcome`, top-level `## Changes`); **Deferred vs git diff** consistency (catches [PR #454](https://github.com/y-miyazaki/config/pull/454)-class bugs).

The LLM checker gets no rubric about the report, because it never receives the report. Interactive/chat runs skip this gate.

## Quality bar

A PR body passes when a reviewer can answer without opening the diff:

- What triggered this run?
- What was wrong (root cause / drift)?
- What changed (per file or per failure)?
- What was deferred and why?
- What should the human do next?

This matches the information density of [APM #2321 Triage Panel verdict](https://github.com/microsoft/apm/issues/2321#issuecomment-5022508143).
