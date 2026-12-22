# Output Format

## Overview

- Target: `<skill path>`
- Mode: `survey` or `apply`
- Executor: `<model or CLI>`; runs per arm: `<N>`
- Models: one line naming every model other than the executor that produced fixtures, proposals, or reviews (fixture author, proposer, reviewer); write `unknown` for a model the harness did not expose
- Judge: the model that graded rubric items and its repeats per verdict, or `none` when the fixtures have no rubric items
- Status: `measured` | `improved` | `no-change` | `failed`

## Metrics

One `### dev` and, when the holdout ran, one `### holdout` subsection. Paste the `tally.py verdict` output for that split as it is: the `bare` / `original` / `final` table, the lines for items an arm hit in fewer than half of its runs, and the verdict line. Do not add arms, rows or columns, and do not restate the verdict in other words. For task fixtures, "Recall" counts assertion hits and "Negative findings" counts failed guard assertions; `n/a` marks a column the fixtures do not produce.

The verdict line reads `**Verdict (<split>):** <value>; <change>`: `<value>` is `skill helps`, `skill does not help` or `inconclusive: fixtures too easy` (the skill's worth cannot be measured with these fixtures; add harder ones); `<change>` is `improved` or `no change`. Only the holdout `improved` means the skill got better.

When the fixtures have rubric items, list each id in `rubric_unstable` with its `rubric_agreement` below the table.

## Rounds

Apply mode only. One row per round, in order.

| Round | Change (one line) | Evidence run | Decision | Reason |
| ----- | ----------------- | ------------ | -------- | ------ |

## Holdout

Apply mode only: the `decide --phase holdout` result for the original and the final skill, or `not run` with the reason.

## Findings

Numbered list of what the measurement showed, starting with the verdict line of the last split measured: rules that changed no result, a rule that produced false positives in a negative fixture, a defect no arm found.

## Limits

State the fixture bias, the run count, and any run that was scored without a findings file or answer. List what the fixtures cannot measure for this skill (see "What a fixture can measure" in category-fixtures.md). Mark every verdict that rests on rubric items as judged by a model, and say so when most items were unstable.

## Diff

Apply mode only: the final diff of the target skill for the user to review.

## Rules

- Report numbers copied from `tally.py` output; do not recompute them.
- A `keep` on a small gain is reported as low confidence.
- Do not claim the skill is better than before unless the holdout decision confirms it.
