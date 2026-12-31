# Loop Daily Budget Inputs Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the caller workflow the only place for a loop's daily caps, in runs and USD, with one default.

**Architecture:** `ci-loop-caller.yaml` declares the two caps and their defaults and passes them to `loop-detect`. `admission_budget_exceeded` compares them with today's run log entries and fails closed. This plan covers rollout step 1 only; `.loop/loop-budget.json` stays.

**Tech Stack:** GitHub Actions, Bash, jq, Bats, Python (topology gate)

**Spec:** [Loop Daily Budget Inputs Design](../specs/2026-12-31-loop-daily-budget-inputs-design.md)

## Global Constraints

- Inputs: `budget_max_runs_per_day` and `budget_max_cost_usd_per_day`. Default `10` for both, declared only in `ci-loop-caller.yaml`.
- Remove `budget_file` and `budget_max_tokens_per_day` everywhere outside `docs/superpowers/` and `docs/report/`.
- Do not change a version pin, `.loop/loop-budget.json`, or the token fields of the run log.
- A caller does not repeat a reusable default.
- Do not commit or push. The user has not asked for it.
- Do not run linters or formatters by hand; hooks run them.

## Review Focus

- A cap of `0`: the loop never runs. This is how a consumer pauses a loop (Task 1).
- A cap with a leading zero such as `08`: refused, not read as octal (Task 1).
- An entry without `cost_usd` (an engine that reports none): counts as a run and as 0 USD (Task 1).
- Usage recorded as `"unknown"`: the run is skipped, not counted as 0 USD (Task 1).
- A direct user of `loop-detect` who passes no caps: the run is skipped with an error that names the inputs (Tasks 1 and 2).

---

### Task 1: Admission gate

**Files:**

- Modify: `.github/actions/loop-detect/lib/internal/admission.sh` (`admission_budget_exceeded`; delete `admission_read_budget_limits` and `admission_read_budget_cost_limit`)
- Test: `test/bats/.github/actions/loop-detect/lib/internal/admission.bats`

**Interfaces:**

- Produces: `admission_budget_exceeded <loop_name> <run_log_file> <max_runs> <max_cost_usd>`; returns 0 when the run must be skipped, 1 otherwise.

- [ ] **Step 1: Replace the budget tests.** Delete every `admission_read_budget_limits` and `admission_budget_exceeded` test and add these. `budget_log <json>...` is a new helper that writes one entry per argument to `${GUARDS_TMP}/log.md`, each merged over `{run_id: <now, UTC>, loop_name: "ci-sweeper", outcome: "unchanged", tokens_total: 10}`. Update `# Use cases:` to match.

| Test (`admission_budget_exceeded ...`)            | Log entries                                                                                                              | Caps (runs, USD)                                                                    | Status | Output contains                                |
| ------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------- | ------ | ---------------------------------------------- |
| `allows a run under both caps`                    | `{"cost_usd":1}`                                                                                                         | `2` `5`                                                                             | 1      |                                                |
| `allows a run when the log file is missing`       | no file                                                                                                                  | `1` `1`                                                                             | 1      |                                                |
| `trips when the run count reaches the cap`        | `{}`                                                                                                                     | `1` `5`                                                                             | 0      | `Daily run budget exceeded`                    |
| `trips when the summed cost reaches the cap`      | `{"cost_usd":3}`, `{"usage":{"cost_usd":2}}`                                                                             | `10` `5`                                                                            | 0      | `Daily cost budget exceeded`                   |
| `pauses the loop on a zero cap`                   | none                                                                                                                     | `0` `5`, then `5` `0`                                                               | 0      | `budget exceeded`                              |
| `refuses a missing or invalid cap`                | none                                                                                                                     | runs `""`, `-1`, `1.5`, `08`, `x` with cost `5`; cost `""`, `-1`, `x` with runs `5` | 0      | `::error::` and the name of the bad input      |
| `counts a run without a cost as zero USD`         | `{}`                                                                                                                     | `2` `1`                                                                             | 1      |                                                |
| `ignores skipped, other-loop and earlier entries` | `{"outcome":"skipped","cost_usd":9}`, `{"loop_name":"x","cost_usd":9}`, `{"run_id":"2020-01-01T00:00:00Z","cost_usd":9}` | `1` `1`                                                                             | 1      |                                                |
| `counts legacy pattern and target_key entries`    | `{"loop_name":null,"pattern":"ci-sweeper"}`, `{"target_key":"entity:issue:7"}`                                           | `2` `5`                                                                             | 0      | `Daily run budget exceeded`                    |
| `fails closed when usage or cost is unreadable`   | each alone: `{"tokens_total":"unknown"}`, `{"cost_usd":"x"}`, `{"usage":"x"}`, `{"cost_usd":"a[$(touch <tmp>/ran)]"}`    | `10` `5`                                                                            | 0      | `usage is unknown`; `<tmp>/ran` does not exist |
| `reads a cost in exponent notation`               | raw line with `"cost_usd":1e-7`                                                                                          | `10` `1`                                                                            | 1      |                                                |

- [ ] **Step 2: Run** `bats test/bats/.github/actions/loop-detect/lib/internal/admission.bats`. Expected: the new tests fail.

- [ ] **Step 3: Implement the signature above.** Validate the caps before reading the log: runs match `^(0|[1-9][0-9]*)$`, cost matches the existing cost regex. An entry's cost comes from one jq filter; a result that is not a cost, or a jq failure, is unknown:

```jq
if ((.usage // {}) | type) != "object" or ((.tokens_total // 0) | type) != "number"
then "unknown" else (.cost_usd // .usage.cost_usd // 0) end
```

- [ ] **Step 4: Run the suite again.** Expected: all pass.

### Task 2: Inputs, call sites and callers

**Files:**

- Modify: `.github/actions/loop-detect/action.yml`, `lib/detect.sh`, `lib/entity.sh`, `lib/internal/defaults.sh`
- Modify: `.github/workflows/ci-loop-caller.yaml`, the 11 `on-loop-*.yaml` that pass `budget_max_*`, both `example/on-ci-loop-caller*.yaml`
- Modify: `scripts/self/ci/loop_input_topology.py` (`budget_*` entries)
- Test: `test/bats/.github/actions/loop-detect/lib/{entity,detect}.bats`, `test/bats/github-actions/{loop-detect-delivery,loop-caller-parity}.bats`

**Interfaces:**

- Consumes: `admission_budget_exceeded` from Task 1.
- Produces: env `BUDGET_MAX_RUNS_PER_DAY` and `BUDGET_MAX_COST_USD_PER_DAY`, set by `action.yml` from the inputs of the same names. Both action inputs keep `default: ""`.

- [ ] **Step 1: Write the failing tests.**
  - Replace the three `budget_*` names in both expected input lists with `budget_max_cost_usd_per_day` and `budget_max_runs_per_day`.
  - `entity.bats` and `detect.bats`: drop `BUDGET_FILE` and `budget.json`; the shared setup passes `BUDGET_MAX_RUNS_PER_DAY=100` and `BUDGET_MAX_COST_USD_PER_DAY=100`. In each suite, one test sets the cost cap to `""` and expects `skip_reason=budget`.
  - `loop-caller-parity.bats`: a new test `ci-loop-caller is the only place that defaults the daily caps` asserts `default: 10` in both `input_block`s of the reusable, and `default: ""` in `action.yml`. Add both `budget_max_*: 10` lines to the repeated-default list, and `budget_file:*` and `budget_max_tokens_per_day:*` to the removed-input list. Delete `loop-budget has a code-review entry with every cap`. Keep the `.loop` file allowlist.

- [ ] **Step 2: Run** the four suites in parallel. Expected: the changed tests fail.

- [ ] **Step 3: Implement.** Pass the caps as `${{ inputs.<name> }}` in `ci-loop-caller.yaml`. Callers and examples lose `budget_max_tokens_per_day` and carry these runs values:

| Value                | Callers                                                                            |
| -------------------- | ---------------------------------------------------------------------------------- |
| omitted (default 10) | `docs-updater`, `github-issue-autofix` (both jobs), `github-pr-revise`             |
| `1`                  | `refactor`                                                                         |
| `2`                  | `code-review`, `tech-debt`, `test-gap`, `example/on-ci-loop-caller.yaml`           |
| `5`                  | `changelog`                                                                        |
| `20`                 | `github-issue-triage`, `github-pr-review`, `example/on-ci-loop-caller-entity.yaml` |
| `50`                 | `ci-sweeper`                                                                       |

- [ ] **Step 4: Run** the four suites, `pytest test/pytest/scripts/self/ci/test_loop_input_topology.py` and `python3 -I scripts/self/ci/loop_input_topology.py .` in parallel. Expected: all pass, exit 0.

### Task 3: Documentation

**Files:**

- Modify: `.github/actions/CLAUDE.md` (gate map: one row, daily run and cost budget)
- Modify: `docs/explanation/loop-engineering/`: `CONTEXT.md`, `loop-engineering-design.md`, `loop-caller-reusable-design.md`, `loop-caller-workflows-design.md`, `workflows/loop-caller-inputs-reference.md`, and the 11 `workflows/loop-*-workflow-design.md`

- [ ] **Step 1: Update the text.**
  - `loop-engineering-design.md`: the caps are caller inputs with a default in `ci-loop-caller`; replace the JSON example with a `with:` example; state that an engine without a reported cost is limited per day only by the run cap. Describe `loop-budget.json` as read only by releases before this change and removed in rollout step 2, with a link to the spec.
  - Inputs reference: the two inputs with type, default and meaning; `budget_file` and `budget_max_tokens_per_day` listed as removed.
  - Per-loop docs: the runs value from Task 2, the default 10 USD, and "raise the cap in the caller workflow by PR" wherever the JSON was named.

- [ ] **Step 2: Verify.** Run `grep -rnE "budget_file|budget_max_tokens|max_tokens_per_day|loop-budget" docs/explanation README.md .github scripts test`. Expected: only the removal notes, the transition note, the removed-input test and the `.loop` allowlist.

- [ ] **Step 3: Run** all `test/bats/github-actions/` suites with `bats --jobs "$(nproc)" --no-parallelize-within-files`. Expected: all pass.

## After this plan

Rollout step 2 (add the USD values, delete the JSON) waits for a release whose `ci-loop-caller` pins the new `loop-detect`. The breaking change goes in the release notes.
