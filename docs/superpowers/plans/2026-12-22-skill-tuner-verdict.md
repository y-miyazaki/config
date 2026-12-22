# skill-tuner verdict Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every skill-tuner report shows a fixed bare / original / final table and a script-made verdict line, so a human only approves fixtures and reviews the diff.

**Architecture:** `tally.py` gains a `verdict` subcommand that owns the table, the labels and their thresholds (reusing `decide()` and the existing constants). `loop_state.py` measures `bare` in `baseline` and `finish`, keeps the original dev metrics, and gains a `report` command. The skill docs point the report at the `verdict` output.

**Tech Stack:** Python 3 standard library, pytest (`test/pytest/`, helpers `run_script`).

**Spec:** [skill-tuner: fixed three-arm comparison and automatic verdict](../specs/2026-12-22-skill-tuner-verdict-design.md)

## Global Constraints

- Edit only `.apm/packages/repo-maintenance/.apm/skills/skill-tuner/` and its tests; the `.agents/`, `.claude/` copies are synced by the Stop hook.
- No new thresholds: use `RECALL_GAIN`, `RUBRIC_GAIN` and `decide()` from `tally.py`.
- `bare` never changes keep/revert (`decide` in `round` and `finish` is unchanged).
- Package text stays portable (no repository paths in `references/` or `SKILL.md`).
- Do not commit; the user commits.

## Review Focus

- Rubric-only fixtures (`defect_hits` empty, `recall` 0.0): the ceiling check must ignore recall then, or `bare` never counts as saturated. Test in Task 1.
- Task fixtures have no `off_target` / `unanchored` keys: the table prints `n/a`, never crashes. Test in Task 1.
- Three metrics with different run counts or judge settings: exit 3 before writing anything, like `decide`. Test in Task 1.
- A loop where no round was kept: `report` must still work and say `no change`. Test in Task 2.
- `round` overwrites `metrics_kept_dev.json` on keep: the original dev metrics must survive as `metrics_original_dev.json`. Test in Task 2.

---

### Task 1: `tally.py verdict`

**Files:**

- Modify: `.apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py` (docstring usage, `cmd_decide` checks, parser, `main` dispatch)
- Test: `test/pytest/.apm/packages/repo-maintenance/skill-tuner/test_tally.py` (new `# --- verdict ---` section; update the module docstring bullets)

**Interfaces:**

- Produces: CLI `tally.py verdict --bare FILE --original FILE [--final FILE] [--original-bytes N --final-bytes N] --split dev|holdout --out FILE`; exit 0 / 2 / 3 like `decide`. Writes Markdown to `--out`, nothing to the ledger.
- Produces: `check_comparable(old: dict, new: dict) -> None` (raises `IntegrityViolation`), extracted from `cmd_decide` lines 314–324 and used by both commands.
- Produces: the Markdown's last line is exactly `**Verdict (<split>):** <value label>; <change label>`, where value label ∈ `inconclusive: fixtures too easy`, `skill does not help`, `skill helps` and change label ∈ `improved`, `no change`.

- [ ] **Step 1: Write the failing tests** (use the existing `metrics()` / `rubric_metrics()` helpers and a new `run_verdict(w, *extra)` helper that passes `--bare w/bare.json --original w/orig.json --split dev --out w/v.md`)
  - `test_verdict_says_skill_helps_when_original_beats_bare_and_no_change_without_final`: bare recall 0.0 (D1 0, D2 0), original recall 0.8 (4, 4) → last line `**Verdict (dev):** skill helps; no change`.
  - `test_verdict_says_skill_does_not_help_when_original_ties_bare`: both recall 0.4 (2, 2), negative 0 → `skill does not help`.
  - `test_verdict_says_fixtures_too_easy_when_bare_is_at_the_ceiling`: bare recall 0.95 (5, 5 with runs 5 → set recall 0.95 explicitly), negative 0 → `inconclusive: fixtures too easy`; with bare negative 1 → not inconclusive.
  - `test_verdict_ceiling_ignores_recall_for_rubric_only_metrics`: bare `defect_hits {}`, recall 0.0, `rubric_recall` 0.9, `rubric_hits` R1 5 → `inconclusive: fixtures too easy`; with `rubric_recall` 0.89 → not.
  - `test_verdict_says_improved_when_final_is_kept_against_original`: `--final` recall gain ≥ 0.05 over original → `; improved`; a shrink of ≥ 3 % via `--original-bytes 1000 --final-bytes 960` on a tie → `; improved`; same bytes on a tie → `; no change`.
  - `test_verdict_table_has_bare_original_final_rows_and_na_for_missing_columns`: Markdown has rows starting `| bare |`, `| original |`, `| final |` in that order; metrics without `off_target` print `n/a`; a defect hit by an arm in fewer than half of its runs gets a line `D1: bare hit 0/5`.
  - `test_verdict_exits_3_when_runs_or_judge_settings_differ_and_writes_nothing`: original runs 4 vs bare 5 → exit 3, `v.md` absent; judge_model differs → exit 3.
  - `test_verdict_writes_no_ledger`: after a run, no `ledger.jsonl` in `w`.

- [ ] **Step 2: Run to verify they fail**

Run: `pytest test/pytest/.apm/packages/repo-maintenance/skill-tuner/test_tally.py -k verdict`
Expected: FAIL (argparse exit 2, `invalid choice: 'verdict'`).

- [ ] **Step 3: Implement**
  - `check_comparable(old, new)`: move the run-count, defect-id, rubric-id and judge checks out of `cmd_decide` unchanged; `cmd_decide` calls it.
  - `at_ceiling(m: dict) -> bool`: `m["negative_findings"] == 0`, and recall ≥ `1 - RECALL_GAIN` when `m["defect_hits"]` is non-empty, and `m["rubric_recall"]` ≥ `1 - RUBRIC_GAIN` when `rubric_hits` is present. Round like `decide` does (`round(..., 4)`).
  - `cmd_verdict(args)`: load the three metrics with `load_metrics` (final defaults to original), `check_comparable(bare, original)` and `(original, final)`. Value label: `at_ceiling(bare)` → inconclusive; else `decide(bare, original, 0, 0)[0] == "keep"` → helps; else does not help. Change label: `--final` given and `decide(original, final, original_bytes, final_bytes)[0] == "keep"` → improved; else no change. Write the table (columns: Arm, Runs, Recall, Negative findings, Off-target findings, Unanchored, Rubric recall — last column only when any metrics has `rubric_hits`), then the missed lines, then the verdict line, via `write_text`.
  - Add the usage line to the module docstring.

- [ ] **Step 4: Run to verify they pass**

Run: `pytest test/pytest/.apm/packages/repo-maintenance/skill-tuner/test_tally.py`
Expected: all PASS (existing `decide` tests still pass after the extraction).

---

### Task 2: `loop_state.py` bare arm and `report`

**Files:**

- Modify: `.apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/loop_state.py` (docstring, `measure`, `cmd_baseline`, `cmd_finish`, new `cmd_report`, `main`)
- Test: `test/pytest/.apm/packages/repo-maintenance/skill-tuner/test_loop_state.py` (update module docstring bullets)

**Interfaces:**

- Consumes: `tally.py verdict` from Task 1.
- Produces: `measure(state, name, skill: Path | None, split, opts)` — `skill=None` passes `--arm bare`.
- Produces: state files `metrics_bare_dev.json`, `metrics_original_dev.json` (from `baseline`), `metrics_bare_holdout.json`, `verdict_holdout.md` (from `finish`), `verdict_dev.md` (from `report`).
- Produces: `loop_state.py report --state DIR` (no run options, no executor runs); prints `{"verdict": "<path>", "line": "<last line>"}`. `finish` adds `"verdict"` and `"line"` to its JSON.

- [ ] **Step 1: Write the failing tests** (the stub finds nothing without `GOOD`, so `bare` and `rule A` both score recall 0)
  - `test_baseline_also_measures_bare_and_keeps_the_original_dev_metrics`: after `ready()`, `metrics_bare_dev.json` and `metrics_original_dev.json` exist; after a kept round (`set_trial("rule A GOOD")`), `metrics_original_dev.json` still has recall 0.0 while `metrics_kept_dev.json` has 1.0.
  - `test_report_writes_the_dev_verdict_without_running_executors`: after `ready()` and a kept round, `report` exits 0, stdout `line` ends `skill does not help; improved`; with `STUB_FAIL_MATCH` set to `r1.json` it still exits 0 (no runs).
  - `test_report_says_no_change_when_no_round_was_kept`: after `ready()` only → `line` ends `; no change`.
  - `test_report_exits_2_before_a_baseline`.
  - `test_finish_measures_bare_on_holdout_and_writes_the_holdout_verdict`: after a kept round, `finish` JSON `line` starts `**Verdict (holdout):**`, `verdict_holdout.md` and `metrics_bare_holdout.json` exist.
  - Update `test_baseline_and_finish_exit_2_without_a_holdout_entry_when_a_run_failed_twice` only if the bare run's file name changes which run fails; keep its assertions.

- [ ] **Step 2: Run to verify they fail**

Run: `pytest test/pytest/.apm/packages/repo-maintenance/skill-tuner/test_loop_state.py`
Expected: new tests FAIL (missing files, `invalid choice: 'report'`).

- [ ] **Step 3: Implement**
  - `measure`: `--arm bare` when `skill is None`, else `name=skill` (metrics file is still `work/metrics_<name>.json`).
  - `cmd_baseline`: measure `bare` then `kept` on dev; copy `metrics_kept_dev.json` to `metrics_original_dev.json`.
  - `verdict(state, split, bare, original, final, original_bytes, final_bytes) -> dict`: runs `tally.py verdict` with `--out state/verdict_<split>.md`; on non-zero exit `Fail(stderr, returncode)`; returns `{"verdict": path, "line": last line}`.
  - `cmd_report`: `need_state`; fail with code 2 when `metrics_original_dev.json` or `metrics_bare_dev.json` is missing ("run baseline first"); call `verdict` for dev with `size(snapshot)` / `size(kept)`.
  - `cmd_finish`: also measure `bare` on holdout (before `original`), call `verdict` for holdout after `decide`, merge its dict into the result.
  - `main`: `add("report", False)`; docstring usage line `loop_state.py report --state DIR`.

- [ ] **Step 4: Run to verify they pass**

Run: `pytest test/pytest/.apm/packages/repo-maintenance/skill-tuner/`
Expected: all PASS.

---

### Task 3: Skill docs

**Files:**

- Modify: `.apm/packages/repo-maintenance/.apm/skills/skill-tuner/SKILL.md` (Workflow steps 3, 5, 6)
- Modify: `.apm/packages/repo-maintenance/.apm/skills/skill-tuner/references/common-output-format.md` (Metrics section)
- Modify: `.apm/packages/repo-maintenance/.apm/skills/skill-tuner/references/category-measurement.md` (Arms table and the sentence under it, Scoring block)

- [ ] **Step 1: `category-measurement.md`**: Arms rows `bare` (labels only: is the skill worth having, are the fixtures too easy), `original` (the skill before the run), `final` (the kept skill; equals `original` in survey mode), `trial` (candidate). State that `bare` is measured in both modes and never moves keep/revert. Add the `tally.py verdict` line to the Scoring block.
- [ ] **Step 2: `common-output-format.md`**: replace the Metrics tables and the missed-defect sentence with: "Paste the `tally.py verdict` output for dev and, when run, for holdout. Do not add arms, rows or columns, and do not restate the verdict in other words." Status mapping: `improved` only on a holdout `improved`; `no-change` otherwise; Findings starts with the verdict lines.
- [ ] **Step 3: `SKILL.md`**: step 3 survey mode ends with `tally.py verdict --bare <bare metrics> --original <current metrics> --split dev`; step 3 apply mode says `baseline` also measures `bare`; step 5 says `finish` also measures `bare` and writes the holdout verdict; step 6 says run `loop_state.py report` (apply) and paste the verdict output.
- [ ] **Step 4: Verify** — `grep -n "verdict" .apm/packages/repo-maintenance/.apm/skills/skill-tuner/SKILL.md .apm/packages/repo-maintenance/.apm/skills/skill-tuner/references/*.md` shows steps 3, 5, 6, the Metrics section and the Scoring block; no repository path appears in the edited lines.
