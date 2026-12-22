# Troubleshooting

| Symptom                               | Cause                                             | Action                                                                                                                    |
| ------------------------------------- | ------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `score` exit 2, "no findings files"   | executors wrote to another path                   | check the `--findings` directory and the out path in the prompt                                                           |
| `score` exit 2, "must be an object"   | an executor wrote prose instead of the JSON shape | re-run that run once with the same prompt                                                                                 |
| `decide` exit 3, "runs" differ        | arms were scored with different run counts        | score both arms again with the same number of runs                                                                        |
| `decide` exit 3, holdout already used | the ledger already holds a holdout decision       | do not retry; report the earlier decision; use a new ledger only for a new fixture set                                    |
| every arm hits every defect           | fixtures are too easy for the model               | add fixtures from [category-fixtures.md](category-fixtures.md); do not delete rules on this result                        |
| a correct finding scores as a miss    | the finding's line is outside the defect range    | widen the range in `fixtures.json`; re-score all arms                                                                     |
| a skill arm behaves like `bare`       | the executor did not load the skill               | confirm the executor read `SKILL.md`; for the CLI, confirm the skill is under `<agent-root>/skills/` of the run directory |

- **Judge model equals the executor model, or rubric items without a judge:** `run_arms.py` and `judge.py` exit 2. Name a different `--judge-model` and pass `--judge-cmd`; do not reuse the executor model.
- **Many rubric items unstable:** the verdicts split across the repeats, so the item text is ambiguous or the evidence is too thin. Rewrite the item (one observable criterion) and approve the rubric again; do not lower the agreement limit.
- **A task run has no answer file:** `run_arms.py` retries once, then drops the whole run directory and `tally.py` scores fewer runs. Re-run the command when the run count is below the requested one.
- `tally.py decide` exits 3 with "judged with different judge_model", "judge_repeats" or "different rubric items": the baseline and the trial must use the same judge model, repeat count and rubric items; re-measure both with the same options.
