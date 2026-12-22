# skill-tuner: fixed three-arm comparison and automatic verdict

## Intent

A skill-tuner report must say, without human interpretation, whether the skill helps and whether a change improved it. Today the report lists whatever arms were run, `bare` is never measured in apply mode, and a saturated baseline (every arm at the ceiling) has no rule, so a human has to read the numbers and guess. The only human gates left should be fixture approval and the final diff review.

## Goals

- Every report shows the same comparison: `bare` (no skill), `original` (skill before the run) and `final` (skill after the run; equals `original` in survey mode or when no round was kept), for dev and, when run, holdout.
- One verdict line per split, produced by a script from fixed rules, never by the agent reading the table.
- No new thresholds: the verdict reuses the constants `tally.py` already owns.

## Non-goals

- `bare` does not change keep/revert. `decide` still compares `original`/`kept` with the trial (user choice O-a: bare only labels).
- No change to fixtures, the scorer, or the judge.

## Approaches

| Approach                                                           | Trade-off                                                               | Picked |
| ------------------------------------------------------------------ | ----------------------------------------------------------------------- | ------ |
| `tally.py verdict` subcommand owns the table and the label         | one owner for thresholds and labels; agent pastes output                | yes    |
| Rules written in `common-output-format.md`, the agent applies them | interpretation drifts run to run; breaks "numbers come from `tally.py`" | no     |
| New standalone script                                              | thresholds would live in two places                                     | no     |

## Design

### `tally.py verdict`

```text
tally.py verdict --bare <metrics> --original <metrics> [--final <metrics>] --split dev|holdout [--out FILE]
```

Prints a Markdown table (rows `bare`, `original`, `final`; columns Runs, Recall, Negative findings, Off-target findings, Unanchored, and Rubric recall when present) and one verdict line. All three metrics must come from the same split, run count and judge settings (exit 3 otherwise, as `decide` does). `--final` defaults to `--original`.

Labels, first match wins:

1. `inconclusive: fixtures too easy` — `bare` is at the ceiling: recall ≥ 1 − `RECALL_GAIN`, no negative findings, and rubric recall (when present) ≥ 1 − `RUBRIC_GAIN`. The fixtures cannot show what the skill adds; add harder fixtures.
2. `skill does not help` — `decide(old=bare, new=original)` is not `keep` (the size tie-break is skipped because `bare` has no bytes).
3. `skill helps` — otherwise.

Then the change part, from `decide(old=original, new=final)`: `improved` on `keep`, `no change` when `final` equals `original` or on `revert`. On dev this is informational; only the holdout `improved` lets `finish` write the target (unchanged rule).

### `loop_state.py`

- `baseline` also measures `bare` on dev (`metrics_bare_dev.json`).
- `finish` also measures `bare` on holdout and writes `verdict_holdout.md`.
- New `report` command (no executor runs): writes `verdict_dev.md` from bare / snapshot baseline / kept dev metrics, so the report can be built after any round, including when `finish` is skipped.

### Docs

- `common-output-format.md`: Metrics section becomes "paste `verdict` output per split"; the free-form arm rows go away.
- `category-measurement.md`: the Arms table names `original`/`final`, states that `bare` is measured in both modes and labels only.
- `SKILL.md` workflow steps 3–6 mention `bare` in baseline/finish and `verdict` in the report step.

### Tests

pytest for `verdict` (each label, the ceiling boundary, mismatched runs → exit 3) and for `loop_state` `baseline`/`finish`/`report` with a stub executor, alongside the existing `test/pytest/.apm/packages/repo-maintenance/skill-tuner/` suites.

## Left to the builder

Exact Markdown column formatting; file names under the state directory beyond those listed.
