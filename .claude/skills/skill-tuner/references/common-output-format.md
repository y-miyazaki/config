# Output Format

## Overview

- Target: `<skill path>`
- Mode: `survey` or `apply`
- Executor: `<model or CLI>`; runs per arm: `<N>`
- Models: one line naming every model other than the executor that produced fixtures, proposals, or reviews (fixture author, proposer, reviewer); write `unknown` for a model the harness did not expose
- Judge: the model that graded rubric items and its repeats per verdict, or `none` when the fixtures have no rubric items
- Status: `measured` | `improved` | `no-change` | `failed`

## Metrics

One row per arm and split.

| Arm     | Split | Runs | Recall | Negative findings | Off-target findings | Unanchored |
| ------- | ----- | ---- | ------ | ----------------- | ------------------- | ---------- |
| bare    | dev   | 5    | 0.00   | 0                 | 0                   | 0          |
| current | dev   | 5    | 0.00   | 0                 | 0                   | 0          |

Follow with one line per defect or assertion that any arm missed in more than half of its runs: `<id>: <arm> hit <n>/<runs>`. For task fixtures a row counts assertion hits as "Recall" and failed guard assertions under "Negative findings".

When the fixtures have rubric items, add a second table, kept apart from the deterministic one because a judge is noisier than a scorer.

| Arm     | Split | Rubric recall | Unstable items | Items |
| ------- | ----- | ------------- | -------------- | ----- |
| current | dev   | 0.00          | 0              | 0     |

`Rubric recall` and `Unstable items` come from `rubric_recall` and `rubric_unstable` of `tally.py`; list each unstable id with its `rubric_agreement`.

## Rounds

Apply mode only. One row per round, in order.

| Round | Change (one line) | Evidence run | Decision | Reason |
| ----- | ----------------- | ------------ | -------- | ------ |

## Holdout

Apply mode only: the `decide --phase holdout` result for the original and the final skill, or `not run` with the reason.

## Findings

Numbered list of what the measurement showed: rules that changed no result, a rule that produced false positives in a negative fixture, a defect no arm found.

## Limits

State the fixture bias, the run count, and any run that was scored without a findings file or answer. List what the fixtures cannot measure for this skill (see "What a fixture can measure" in category-fixtures.md). Mark every verdict that rests on rubric items as judged by a model, and say so when most items were unstable.

## Diff

Apply mode only: the final diff of the target skill for the user to review.

## Rules

- Report numbers copied from `tally.py` output; do not recompute them.
- A `keep` on a small gain is reported as low confidence.
- Do not claim the skill is better than before unless the holdout decision confirms it.
