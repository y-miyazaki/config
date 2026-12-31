# Loop Daily Budget Inputs Design

Status: approved 2026-12-31.

## Intent

The daily caps of a loop live in two places: the caller inputs (`budget_max_*`) and `.loop/loop-budget.json`. The JSON silently wins per key, and a loop with neither runs without a cap. A consumer has to know both files. After this change the caller workflow is the only place, and an omitted value gets a safe default.

## Goals

- A consumer edits one file: the caller workflow.
- An omitted cap falls back to a default that is written once.
- A cap that is empty or invalid stops the run (`skip_reason=budget`).

## Non-goals

- Moving `.loop/state-*.json` and the run log to a dedicated branch. That is a separate design.
- Changing the per-session caps (`agent_maker_max_budget_usd`, `agent_checker_max_budget_usd`).

## Approaches

| Approach                         | Trade-off                                                   | Decision                                                                                         |
| -------------------------------- | ----------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| Caller inputs with a default     | One file for the consumer. No single table of all caps      | Chosen. The caps are configuration that people write, and the session caps already work this way |
| JSON only, no default            | One table of all caps. The consumer maintains a second file | Rejected                                                                                         |
| Keep both with a precedence rule | No migration. The double management stays                   | Rejected                                                                                         |

## Design

- **Inputs:** `budget_max_runs_per_day` and `budget_max_cost_usd_per_day` (new), both numbers.
- **Default:** 10 runs and 10 USD, declared only in `ci-loop-caller.yaml`. Basis: from 2026-12-02 to 2026-12-31 no loop spent more than 4.69 USD in a day, and only `ci-sweeper` ran more than 10 times (15).
- **Decision:** `admission_budget_exceeded` in `loop-detect` stays the only gate. `loop-detect` declares no default: a missing, non-numeric or negative cap, or a fractional run cap, is reported as an error and skips the run.
- **Unreadable usage:** a logged run of today whose usage or cost cannot be read skips the run, as it does under a cost cap today.
- **Removed:** `budget_file`, `budget_max_tokens_per_day`, `.loop/loop-budget.json` and its unused `max_attempts_per_run`. The logged token count leaves out cache tokens, so the token cap never came close to firing. The run log keeps recording tokens.
- **Accepted limit:** an engine that reports no cost is limited per day only by the run cap.

## Rollout

`git_commit.py` moves the pins of the callers to the latest release, so a caller that still passes a removed input breaks at that moment. The change is split:

1. Change `loop-detect`, `ci-loop-caller`, tests and docs. In the same change, remove `budget_max_tokens_per_day` from the callers and `example/`, and set `budget_max_runs_per_day` to the value the JSON enforces today. A caller whose value equals the default omits the input, because callers do not repeat a reusable default (`loop-caller-parity.bats`). The callers then work with the old and the new release. The JSON stays, because the old release still reads it.
2. When the released `ci-loop-caller` pins a `loop-detect` that has the new input, add `budget_max_cost_usd_per_day` to the callers and delete the JSON.

| Loop                   | Runs per day | USD per day (step 2) |
| ---------------------- | ------------ | -------------------- |
| `changelog`            | 5            | 25                   |
| `ci-sweeper`           | 50           | 50                   |
| `code-review`          | 2            | 15                   |
| `docs-updater`         | 10 (default) | 50                   |
| `github-issue-autofix` | 10 (default) | 35                   |
| `github-issue-triage`  | 20           | 20                   |
| `github-pr-review`     | 20           | 30                   |
| `github-pr-revise`     | 10 (default) | 35                   |
| `refactor`             | 1            | 10 (default)         |
| `tech-debt`            | 2            | 15                   |
| `test-gap`             | 2            | 15                   |

The first release after step 1 still pins the old `loop-detect`, so the cost input has no effect until the pin inside `ci-loop-caller` moves. Until then only the JSON caps cost. Step 1 therefore adds the missing JSON entries for `test-gap` and `github-pr-review` with the values in the table. After the pin moves and before step 2, the default of 10 USD applies to every loop. That is above the highest daily spend measured.

This is a breaking change for consumers that pass a removed input or rely on the JSON. The release notes must say so, and must tell consumers to keep the JSON until the release whose `ci-loop-caller` pins the new `loop-detect`.

## Left to the builder

- Wording of the error and warning messages.
- Structure of the Bats cases. They cover both caps at, under and over the limit, each invalid cap, and the declared defaults.
