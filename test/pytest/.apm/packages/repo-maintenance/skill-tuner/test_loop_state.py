"""Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/loop_state.py

- init copies the whole skill directory (minus --skill-ignore patterns, __pycache__ and the target's evals/ and
  eval.yaml) into snapshot, kept and trial,
  and refuses a missing skill, a non-empty state directory or a state directory inside the target
- round keeps a trial that gains fixture score, restores trial from kept on a revert, and stops after a second consecutive revert
- round numbers rounds from the ledger and refuses to run before init, before a baseline or after a stop
- round refuses a trial that changed a file outside SKILL.md and references/, and records nothing when fewer runs
  finished than requested
- a run_arms summary that is missing or unreadable exits 2; a short run count quotes the dropped-run lines, or the
  run_arms output when there are none
- baseline measures kept on dev, passes the judge options to run_arms and measures task fixtures with rubric items;
  without --judge-cmd it reports the missing judge command, and a fixtures file unreadable at measure time exits 2
- baseline and finish exit 2 without a ledger entry when a run is still missing, naming the dropped run and why it was
  not retried
- retries a failed run only while the command's --max-launches has room left over all its arms, so the launches of
  a command never exceed it; a --judge-repeats below 1 is refused with exit 2 before anything runs
- finish without a kept round launches nothing, leaves the holdout unused and the target unchanged (exit 0)
- finish requires an explicit --runs (exit 2 before measuring when omitted), refuses a second holdout with exit 3
  before measuring, writes the holdout verdict right after the decision
  (so a failed apply still leaves it), applies the kept skill only when the holdout decision is keep, and keeps target files that --skill-ignore left out of the copies
- baseline also measures bare and keeps the original dev metrics after a kept round; finish also measures bare on the
  holdout and writes the holdout verdict; report writes the dev verdict without running executors
- baseline, round and finish report their executor launches (2, 1 and 3 arms), refuse a count above --max-launches
  (default MAX_LAUNCHES, also 0 and negative budgets, naming the count) or a split below MIN_ITEMS before running
  anything, and accept a count equal to the budget; --max-launches 0 prints only the estimate, also right after init
- once finish has started on the holdout, round and baseline refuse; a re-run finish stops with exit 3 when snapshot/
  or kept/ changed (ignoring __pycache__), and writes the verdict only after deciding
"""

from __future__ import annotations

import json
import shutil
from pathlib import Path
from types import SimpleNamespace

import pytest
from helpers import load_module, run_script

LOOP = ".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/loop_state.py"
MAX_LAUNCHES = load_module(".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py").MAX_LAUNCHES
LOOP_MODULE = load_module(LOOP)

# Stub executor: finds every seeded defect when the arm's SKILL.md contains GOOD, none otherwise. STUB_LOG records each
# launch, STUB_FAIL_MATCH fails the runs writing a matching path, STUB_FAIL_FIRST=1 fails each run's first launch.
STUB = """#!/usr/bin/env bash
skill_dir="$1"; prompt="$2"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
[[ -n "${STUB_LOG:-}" ]] && echo "${out}" >> "${STUB_LOG}"
if [[ -n "${STUB_FAIL_MATCH:-}" && "${out}" == *"${STUB_FAIL_MATCH}" ]]; then exit 1; fi
if [[ "${STUB_FAIL_FIRST:-}" == 1 && ! -e "${out}.seen" ]]; then touch "${out}.seen"; exit 1; fi
items=()
if grep -q GOOD "${skill_dir}/SKILL.md" 2> /dev/null; then
    for id in a a2 c c2; do
        for line in 1 2 3 4 5 6 7 8 9 10; do items+=("{\\"fixture\\":\\"${id}\\",\\"line\\":${line},\\"summary\\":\\"x\\"}"); done
    done
fi
(IFS=,; echo "{\\"findings\\":[${items[*]}]}") > "${out}"
"""

# The smallest set that decide accepts (MIN_ITEMS) within MAX_FIXTURES (3 per split): dev 2 fixtures x 10 defects
# and one negative fixture with 10 guards, holdout 2 fixtures x 6 defects and one negative fixture with 6 guards.
SPLITS = {
    "dev": (dict.fromkeys(("a", "a2"), 10), {"n1": 10}),
    "holdout": (dict.fromkeys(("c", "c2"), 6), {"m1": 6}),
}
SOURCE = "".join(f"var v{k} = {k}\n" for k in range(1, 11))  # 10 lines, one per possible defect or guard


def fixture(split: str, fid: str, defects: int, guards: int = 0) -> dict:
    kind = "seeded" if defects else "negative"
    ids = [{"id": f"{fid}-D{k}", "lines": [[k, k]]} for k in range(1, defects + 1)]
    fx = {"id": fid, "split": split, "kind": kind, "file": f"{split}/{fid}/{fid}.go.txt", "length": 10, "defects": ids}
    return {**fx, "guards": [{"id": f"{fid}-G{k}", "lines": [[k, k]]} for k in range(1, guards + 1)]}


FIXTURES = {
    "fixtures": [
        fixture(split, fid, seeded.get(fid, 0), negative.get(fid, 0))
        for split, (seeded, negative) in SPLITS.items()
        for fid in [*seeded, *negative]
    ]
}


def without(item: str) -> dict:
    """FIXTURES without the fixture, or the guard, that has this id."""
    kept = [{**fx, "guards": [g for g in fx["guards"] if g["id"] != item]} for fx in FIXTURES["fixtures"] if fx["id"] != item]
    return {"fixtures": kept}


class Loop:
    """Workspace with a fixture set, a target skill, a stub executor and a state directory under tmp_path."""

    def __init__(self, w: Path) -> None:
        self.w = w
        self.target = w / "target"
        self.state = w / "state"
        (self.target / "references").mkdir(parents=True)
        for fx in FIXTURES["fixtures"]:
            (w / "fix" / fx["file"]).parent.mkdir(parents=True)
            (w / "fix" / fx["file"]).write_text(SOURCE)
        (w / "fix/fixtures.json").write_text(json.dumps(FIXTURES))
        (self.target / "SKILL.md").write_text("rule A\n")
        (self.target / "references/r.md").write_text("ref\n")
        stub = w / "stub.sh"
        stub.write_text(STUB)
        stub.chmod(0o755)
        self.opts = [
            "--fixtures",
            str(w / "fix/fixtures.json"),
            "--executor-cmd",
            f"{stub} {{skill_dir}} {{prompt}}",
        ]

    def __call__(self, cmd: str, *args: str, fail_match: str = "", omit_runs: bool = False, **env: str):
        """Run a command; finish gets an explicit --runs 1 (it has no default) unless args or omit_runs say otherwise."""
        env = {"STUB_FAIL_MATCH": fail_match, **env}
        if cmd == "finish" and "--runs" not in args and not omit_runs:
            args = (*args, "--runs", "1")
        return run_script(LOOP, cmd, "--state", str(self.state), *args, env=env)

    def ok(self, cmd: str, *args: str) -> None:
        result = self(cmd, *args)
        assert result.returncode == 0, result.stderr

    def init(self, *args: str) -> None:
        self.ok("init", "--target", str(self.target), *args)

    def ready(self) -> None:
        self.init()
        self.ok("baseline", *self.opts)

    def kept(self, *opts: str) -> None:
        """Init (unless done), baseline and one round that keeps the trial, so finish has a kept change to measure."""
        if not self.state.exists():
            self.init()
        self.ok("baseline", *self.opts, *opts)
        self.set_trial("rule A GOOD")
        self.ok("round", *self.opts, *opts)

    def set_trial(self, text: str) -> None:
        (self.state / "trial/SKILL.md").write_text(text + "\n")

    def ledger_empty(self) -> bool:
        ledger = self.state / "ledger.jsonl"
        return not ledger.exists() or ledger.stat().st_size == 0


def decision(result) -> dict:
    return json.loads(result.stdout.splitlines()[-1])


@pytest.fixture
def loop(tmp_path: Path) -> Loop:
    return Loop(tmp_path)


def test_baseline_and_finish_exit_2_without_a_holdout_entry_when_a_run_failed_twice(loop: Loop) -> None:
    loop.init()
    assert loop("baseline", *loop.opts, fail_match="r1.json").returncode == 2
    loop.kept()
    assert loop("finish", *loop.opts, fail_match="r1.json").returncode == 2
    assert all(e["phase"] == "dev" for e in LOOP_MODULE.read_ledger(loop.state))
    assert (loop.target / "SKILL.md").read_text() == "rule A\n"


def test_a_missing_run_names_the_dropped_run_and_why_it_was_not_retried(loop: Loop) -> None:
    loop.init()
    result = loop("baseline", *loop.opts, "--max-launches", "2", STUB_FAIL_FIRST="1")
    assert result.returncode == 2
    assert "bare run 1 dropped, not retried: --max-launches left no room" in result.stderr


@pytest.mark.parametrize(
    ("budget", "code", "launched"),
    [("2", 2, 1), ("3", 2, 3), ("4", 0, 4)],  # with no retry, bare has no run left and the command stops there
    ids=["budget_equal_to_count_no_retry", "room_for_one_retry_over_both_arms", "room_for_every_retry"],
)
def test_baseline_retries_failed_runs_only_while_the_command_budget_has_room(loop, budget, code, launched):
    loop.init()
    log = loop.w / "launches.log"
    result = loop("baseline", *loop.opts, "--max-launches", budget, STUB_FAIL_FIRST="1", STUB_LOG=str(log))
    assert (result.returncode, len(log.read_text().splitlines())) == (code, launched), result.stderr


@pytest.mark.parametrize(("repeats", "code"), [("0", 2), ("-1", 2), ("1", 0)])
def test_baseline_refuses_judge_repeats_below_one_before_running_anything(loop, repeats, code):
    loop.init()
    log = loop.w / "launches.log"
    result = loop("baseline", *loop.opts, "--judge-repeats", repeats, STUB_LOG=str(log))
    assert result.returncode == code, result.stderr
    assert ("--judge-repeats must be at least 1" in result.stderr) is (code == 2)
    assert log.exists() is (code == 0)


def test_baseline_measures_kept_on_dev_and_exits_2_before_init(loop: Loop) -> None:
    assert loop("baseline", *loop.opts).returncode == 2
    loop.init()
    assert loop("baseline", *loop.opts).returncode == 0
    assert (loop.state / "metrics_kept_dev.json").is_file()


def test_baseline_also_measures_bare_and_keeps_the_original_dev_metrics(loop: Loop) -> None:
    loop.ready()
    assert (loop.state / "metrics_bare_dev.json").is_file()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    assert json.loads((loop.state / "metrics_original_dev.json").read_text())["recall"] == 0.0
    assert json.loads((loop.state / "metrics_kept_dev.json").read_text())["recall"] == 1.0


def test_report_writes_the_dev_verdict_without_running_executors(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    result = loop("report", fail_match="r1.json")
    assert result.returncode == 0, result.stderr
    assert decision(result)["line"] == (
        "**Verdict (dev):** skill does not help (it did not do clearly better than the bare model); improved (the changed"
        " skill did clearly better than the original); low confidence (one run, no significance test)"
    )
    assert (loop.state / "verdict_dev.md").is_file()


def test_report_says_no_change_when_no_round_was_kept(loop: Loop) -> None:
    loop.ready()
    result = loop("report")
    assert result.returncode == 0, result.stderr
    assert decision(result)["line"].endswith("; low confidence (one run, no significance test)")
    assert "; no change (" in decision(result)["line"]


def test_report_shows_each_rounds_trial_effect_from_its_decision_file(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)  # keep: the trial hits every item
    loop.set_trial("rule A GOOD again")
    loop.ok("round", *loop.opts)  # revert: same hits, not shorter
    result = loop("report")
    assert result.returncode == 0, result.stderr
    rounds = decision(result)["rounds"]
    assert rounds[0].startswith("- round 1: keep; fixture score +1.00; negative findings +0; gained a-D1 0->1/1, ")
    assert rounds[0].endswith("; lost none; fixture score gained 1.00")
    assert rounds[1].startswith(
        "- round 2: revert; fixture score +0.00; negative findings +0; gained none; lost none; no change reached its"
        " minimum: fixture score +0.00 (keep at +0.05, revert at -0.05)"
    )
    text = (loop.state / "verdict_dev.md").read_text().splitlines()
    assert text[-1] == decision(result)["line"]  # the verdict line stays last
    assert text[-len(rounds) - 2 : -2] == rounds


@pytest.mark.parametrize(
    ("effect", "code"),
    [(None, 0), ({"fixture_score": 0.1}, 2), ({"fixture_score": "x", "negative_findings": 0, "gained": [], "lost": []}, 2)],
    ids=["older_file_without_effect", "partial_effect", "malformed_effect"],
)
def test_report_reads_an_older_decision_file_and_refuses_a_malformed_one(loop: Loop, effect, code) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    path = loop.state / "decision_dev_1.json"
    data = json.loads(path.read_text())
    data.pop("effect")
    path.write_text(json.dumps({**data, **({"effect": effect} if effect else {})}))
    result = loop("report")
    assert result.returncode == code, result.stderr
    if code:
        assert "ERROR: cannot read decision_dev_1.json" in result.stderr
    else:
        assert decision(result)["rounds"] == ["- round 1: keep; fixture score gained 1.00"]


def test_baseline_run_again_after_a_kept_round_keeps_the_original_dev_metrics(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    loop.ok("baseline", *loop.opts)
    assert json.loads((loop.state / "metrics_original_dev.json").read_text())["recall"] == 0.0
    line = decision(loop("report"))["line"]
    assert "; improved (" in line and line.endswith("; low confidence (one run, no significance test)")


def test_finish_records_no_holdout_when_the_verdict_cannot_be_written(loop: Loop) -> None:
    loop.kept()
    (loop.state / "verdict_holdout.md").mkdir()
    assert loop("finish", *loop.opts).returncode == 2
    assert all(e["phase"] == "dev" for e in LOOP_MODULE.read_ledger(loop.state))
    (loop.state / "verdict_holdout.md").rmdir()
    loop.ok("finish", *loop.opts)


def test_report_exits_2_before_a_baseline(loop: Loop) -> None:
    loop.init()
    assert loop("report").returncode == 2


def test_finish_measures_bare_on_holdout_and_writes_the_holdout_verdict(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    result = loop("finish", *loop.opts)
    assert result.returncode == 0, result.stderr
    assert decision(result)["line"].startswith("**Verdict (holdout):**")
    assert (loop.state / "verdict_holdout.md").is_file()
    assert (loop.state / "metrics_bare_holdout.json").is_file()


def rubric_tasks(loop: Loop) -> tuple[Path, Path]:
    """Write dev fixtures of 3 task fixtures x 7 assertions and 4 guards (t1 with a rubric item); return the stubs."""
    w = loop.w
    (w / "fix/dev/t1/in").mkdir(parents=True)
    (w / "fix/dev/t1/in/seed.txt").write_text("seed\n")

    def task(fid: str) -> dict:
        assertions = [{"id": f"{fid}-A{k}", "type": "file_exists", "path": "seed.txt"} for k in range(1, 8)]
        guards = [{"id": f"{fid}-G{k}", "type": "output_absent", "pattern": "zzz", "guard": True} for k in range(1, 5)]
        rubric = [{"id": "t1-R1", "text": "clear"}] if fid == "t1" else []
        return {
            "id": fid,
            "split": "dev",
            "kind": "task",
            "prompt": "make the file",
            "inputs": "dev/t1/in",
            "assertions": assertions + guards,
            "rubric": rubric,
        }

    tasks = [task(f"t{i}") for i in range(1, 4)]
    holdout = [fx for fx in FIXTURES["fixtures"] if fx["split"] == "holdout"]  # counted only: baseline measures dev
    (w / "fix/fixtures.json").write_text(json.dumps({"fixtures": tasks + holdout}))
    task_stub = w / "task_stub.sh"
    task_stub.write_text('#!/usr/bin/env bash\nout="$(grep -A1 \'to this file:\' <<< "$1" | tail -1)"\necho done > "${out}"\n')
    judge_stub = w / "judge_stub.sh"
    judge_stub.write_text(
        "#!/usr/bin/env bash\nout=\"$(grep -o 'JSON file to [^ ]*' <<< \"$1\" | cut -d' ' -f4)\"\n"
        'echo \'{"items":[{"id":"t1-R1","pass":true}]}\' > "${out}"\n'
    )
    task_stub.chmod(0o755)
    judge_stub.chmod(0o755)
    return task_stub, judge_stub


@pytest.mark.parametrize(("repeats", "launches"), [([], 2 * (3 + 1)), (["--judge-repeats", "3"], 2 * (3 + 3))])
def test_baseline_passes_the_judge_options_and_measures_task_fixtures_with_rubric_items(loop, repeats, launches):
    task_stub, judge_stub = rubric_tasks(loop)
    w = loop.w
    loop.init()
    result = loop(
        "baseline",
        "--fixtures",
        str(w / "fix/fixtures.json"),
        "--model",
        "exec-m",
        "--executor-cmd",
        f"{task_stub} {{prompt}} {{model}}",
        "--judge-cmd",
        f"{judge_stub} {{prompt}} {{model}}",
        "--judge-model",
        "judge-m",
        *repeats,
    )
    assert result.returncode == 0, result.stderr
    metrics = json.loads((loop.state / "metrics_kept_dev.json").read_text())
    assert metrics["rubric_hits"]["t1-R1"] == 1
    assert metrics["defect_hits"]["t1-A1"] == 1
    assert decision(result)["launches"] == launches  # 3 task fixtures plus the rubric one's judge repeats, 2 arms
    assert metrics["judge_repeats"] == launches // 2 - 3  # the repeats reached run_arms and judge.py
    assert (loop.state / f"work/judge_kept/r1/t1.j{launches // 2 - 3}.json").is_file()


def test_baseline_reports_a_missing_judge_command_rather_than_a_budget_refusal(loop: Loop) -> None:
    task_stub, _ = rubric_tasks(loop)
    loop.init()
    fixtures = ["--fixtures", str(loop.w / "fix/fixtures.json"), "--model", "exec-m"]
    budget = ["--judge-repeats", "2", "--max-launches", str(2 * (3 + 2))]
    result = loop("baseline", *fixtures, "--executor-cmd", f"{task_stub} {{prompt}} {{model}}", *budget)
    assert result.returncode == 2
    assert "rubric items need --judge-cmd" in result.stderr


def test_measure_turns_an_unreadable_fixtures_file_into_exit_2(loop: Loop) -> None:
    loop.init()
    opts = SimpleNamespace(fixtures=str(loop.w / "gone.json"), runs=1, judge_repeats=3, room=0)
    with pytest.raises(LOOP_MODULE.Fail) as exc:
        LOOP_MODULE.measure(loop.state, "bare", None, "dev", opts)
    assert exc.value.code == 2


def test_finish_applies_the_kept_skill_to_the_target_when_the_holdout_decision_is_keep(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    result = loop("finish", *loop.opts)
    assert result.returncode == 0
    assert decision(result)["decision"] == "keep"
    assert decision(result)["applied"] is True
    assert "GOOD" in (loop.target / "SKILL.md").read_text()
    assert (loop.target / "references/r.md").is_file()


def test_finish_writes_the_holdout_verdict_even_when_applying_the_kept_skill_fails(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    shutil.rmtree(loop.target / "references")
    (loop.target / "references").write_text("a file where the kept references/ directory goes\n")
    result = loop("finish", *loop.opts)
    assert result.returncode == 2
    assert "holdout decision recorded" in result.stderr
    assert (loop.state / "verdict_holdout.md").is_file()


def test_measure_exits_2_when_run_arms_prints_no_summary(loop: Loop, monkeypatch) -> None:
    loop.init()
    done = SimpleNamespace(returncode=0, stdout="", stderr="")
    monkeypatch.setattr(LOOP_MODULE, "run", lambda cmd: done)
    opts = SimpleNamespace(
        fixtures=str(loop.w / "fix/fixtures.json"), runs=1, judge_repeats=1, room=0, judge_cmd="", max_fixtures=3
    )
    opts.__dict__.update(executor_cmd="x", model="", parallel=1, timeout=1)
    with pytest.raises(LOOP_MODULE.Fail, match="no usable summary") as exc:
        LOOP_MODULE.measure(loop.state, "bare", None, "dev", opts)
    assert exc.value.code == 2


def test_a_short_run_count_without_a_dropped_line_quotes_the_run_arms_output(loop: Loop, monkeypatch) -> None:
    loop.init()
    (loop.state / "work").mkdir()
    (loop.state / "work/metrics_bare.json").write_text(json.dumps({"runs": 1}))
    done = SimpleNamespace(returncode=0, stdout=json.dumps({"retries": 0}), stderr="WARN: something else happened")
    monkeypatch.setattr(LOOP_MODULE, "run", lambda cmd: done)
    opts = SimpleNamespace(
        fixtures=str(loop.w / "fix/fixtures.json"), runs=2, judge_repeats=1, room=0, judge_cmd="", max_fixtures=3
    )
    opts.__dict__.update(executor_cmd="x", model="", parallel=1, timeout=1)
    with pytest.raises(LOOP_MODULE.Fail, match="1 of 2 runs finished \\(WARN: something else happened\\)"):
        LOOP_MODULE.measure(loop.state, "bare", None, "dev", opts)


@pytest.mark.parametrize(("runs", "code"), [(None, 2), ("1", 0), ("2", 0)], ids=["omitted", "explicit_1", "explicit_2"])
def test_finish_requires_an_explicit_runs_before_measuring(loop: Loop, runs, code) -> None:
    loop.kept(*(["--runs", runs] if runs else []))
    result = loop("finish", *loop.opts, *(["--runs", runs] if runs else []), omit_runs=True)
    assert result.returncode == code, result.stderr
    assert ("finish needs an explicit --runs" in result.stderr) is (code == 2)
    assert (loop.state / "holdout_started.json").exists() is (code == 0)


def test_finish_exits_3_before_measuring_when_the_holdout_was_already_used(loop: Loop) -> None:
    loop.kept()
    assert loop("finish", *loop.opts).returncode == 0
    before = (loop.state / "metrics_final_holdout.json").read_bytes()
    (loop.state / "kept/SKILL.md").write_text("rule A GOOD\n")
    assert loop("finish", *loop.opts).returncode == 3
    assert (loop.state / "metrics_final_holdout.json").read_bytes() == before


def test_finish_keeps_target_files_that_skill_ignore_left_out_of_the_copies(loop: Loop) -> None:
    (loop.target / "references/fig.png").write_text("png\n")
    loop.init("--skill-ignore", "*.png")
    loop.ok("baseline", *loop.opts)
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    result = loop("finish", *loop.opts)
    assert result.returncode == 0
    assert decision(result)["applied"] is True
    assert (loop.target / "references/fig.png").is_file()
    assert "GOOD" in (loop.target / "SKILL.md").read_text()


def test_finish_leaves_the_target_untouched_when_the_holdout_decision_is_not_keep(loop: Loop) -> None:
    loop.ready()
    result = loop("finish", *loop.opts)
    assert result.returncode == 0
    assert decision(result)["applied"] is False
    assert (loop.target / "SKILL.md").read_text() == "rule A\n"


def test_init_copies_scripts_and_leaves_out_skill_ignore_patterns_pycache_and_eval_tasks(loop: Loop) -> None:
    (loop.target / "evals/tasks").mkdir(parents=True)
    (loop.target / "evals/tasks/t.yaml").write_text("x\n")
    (loop.target / "eval.yaml").write_text("x\n")
    (loop.target / "scripts/__pycache__").mkdir(parents=True)
    (loop.target / "assets").mkdir()
    (loop.target / "scripts/t.py").write_text("x\n")
    (loop.target / "scripts/__pycache__/t.pyc").write_text("x\n")
    (loop.target / "assets/a.md").write_text("x\n")
    loop.init("--skill-ignore", "assets")
    for d in ("snapshot", "kept", "trial"):
        assert (loop.state / d / "scripts/t.py").is_file()
        assert not (loop.state / d / "scripts/__pycache__").exists()
        assert not (loop.state / d / "assets").exists()
        assert not (loop.state / d / "evals").exists()
        assert not (loop.state / d / "eval.yaml").exists()


def test_init_copies_the_skill_into_snapshot_kept_and_trial(loop: Loop) -> None:
    loop.init()
    for d in ("snapshot", "kept", "trial"):
        assert (loop.state / d / "SKILL.md").read_text() == "rule A\n"
        assert (loop.state / d / "references/r.md").is_file()


def test_init_exits_2_for_a_missing_skill_and_for_a_non_empty_state_directory(loop: Loop) -> None:
    assert loop("init", "--target", str(loop.w / "nope")).returncode == 2
    loop.state.mkdir()
    (loop.state / "file").write_text("x\n")
    assert loop("init", "--target", str(loop.target)).returncode == 2


def test_init_exits_2_when_the_state_directory_is_inside_the_target(loop: Loop) -> None:
    inner = loop.target / "references/st"
    # A later --state overrides the default one the helper passes.
    assert loop("init", "--target", str(loop.target), "--state", str(inner)).returncode == 2
    assert not inner.exists()


def test_round_exits_2_and_records_nothing_when_a_different_number_of_runs_finished_than_requested(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    result = loop("round", *loop.opts, "--runs", "2", fail_match="r2.json")
    assert result.returncode == 2
    assert "1 of 2 runs finished" in result.stdout + result.stderr
    assert loop.ledger_empty()


def test_round_exits_2_before_init_and_before_a_baseline(loop: Loop) -> None:
    assert loop("round", *loop.opts).returncode == 2
    loop.init()
    assert loop("round", *loop.opts).returncode == 2


def test_round_exits_2_once_the_loop_has_stopped(loop: Loop) -> None:
    loop.ready()
    for _ in range(3):
        loop.set_trial("rule A")
        result = loop("round", *loop.opts)
    assert result.returncode == 2
    assert "already stopped" in result.stdout + result.stderr


def test_round_exits_2_when_the_trial_changed_a_file_outside_skill_md_and_references(loop: Loop) -> None:
    loop.ready()
    (loop.state / "trial/scripts").mkdir()
    (loop.state / "trial/scripts/t.py").write_text("x\n")
    assert loop("round", *loop.opts).returncode == 2
    assert loop.ledger_empty()


def test_round_keeps_a_trial_that_gains_recall_and_makes_it_the_new_kept_state(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    result = loop("round", *loop.opts)
    assert result.returncode == 0
    assert decision(result)["decision"] == "keep"
    assert decision(result)["round"] == 1
    assert "GOOD" in (loop.state / "kept/SKILL.md").read_text()


def test_round_restores_trial_from_kept_on_a_revert_and_numbers_the_next_round_from_the_ledger(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    loop.set_trial("rule A")
    result = loop("round", *loop.opts)
    assert result.returncode == 0
    assert decision(result)["decision"] == "revert"
    assert decision(result)["round"] == 2
    assert "GOOD" in (loop.state / "trial/SKILL.md").read_text()
    assert "GOOD" in (loop.state / "kept/SKILL.md").read_text()


def test_round_stops_after_a_second_consecutive_revert_and_restores_trial_from_kept(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    for _ in range(2):
        loop.set_trial("rule A")
        result = loop("round", *loop.opts)
    assert decision(result)["decision"] == "stop"
    assert "GOOD" in (loop.state / "trial/SKILL.md").read_text()


@pytest.mark.parametrize(
    ("cmd", "drop", "message"),
    [
        ("baseline", "a2", "split dev has 10 items and 10 guards"),
        ("baseline", "m1-G6", "split holdout has 12 items and 5 guards"),
        ("round", "n1-G10", "split dev has 20 items and 9 guards"),
        ("finish", "c2", "split holdout has 6 items and 6 guards"),
    ],
    ids=["baseline-dev-items", "baseline-holdout-guards", "round-dev-guards", "finish-holdout-items"],
)
def test_measuring_commands_refuse_a_split_below_the_minimum_items_before_running_anything(loop, cmd, drop, message):
    loop.kept() if cmd == "finish" else loop.ready()  # finish without a kept round returns before the checks
    before = LOOP_MODULE.read_ledger(loop.state)
    (loop.w / "fix/fixtures.json").write_text(json.dumps(without(drop)))
    result = loop(cmd, *loop.opts, fail_match="r1.json")  # r1.json fails any run that starts
    assert result.returncode == 2
    assert message in result.stderr
    assert LOOP_MODULE.read_ledger(loop.state) == before


@pytest.mark.parametrize(
    ("cmd", "split"), [("baseline", "dev"), ("baseline", "holdout"), ("round", "dev"), ("finish", "holdout")]
)
@pytest.mark.parametrize(
    ("count", "limit"), [(3, None), (4, None), (4, "4"), (3, "0")], ids=["at_cap", "one_over", "raised", "below_1"]
)
def test_measuring_commands_refuse_more_fixtures_than_max_fixtures_before_running_anything(loop, cmd, split, count, limit):
    loop.init()
    extra = [fixture(split, f"x{k}", 1) for k in range(count - len(SPLITS[split][0]) - len(SPLITS[split][1]))]
    fixtures = FIXTURES["fixtures"] + extra
    for fx in extra:
        (loop.w / "fix" / fx["file"]).parent.mkdir(parents=True, exist_ok=True)
        (loop.w / "fix" / fx["file"]).write_text(SOURCE)
    (loop.w / "fix/fixtures.json").write_text(json.dumps({"fixtures": fixtures}))
    loop.kept("--max-fixtures", "9") if cmd == "finish" else loop.ok("baseline", *loop.opts, "--max-fixtures", "9")
    before = sorted(p.name for p in loop.state.iterdir())
    result = loop(cmd, *loop.opts, *(["--max-fixtures", limit] if limit else []))
    refused = limit == "0" or (count > 3 and limit is None)
    assert result.returncode == (2 if refused else 0), result.stderr
    if refused:
        message = (
            "--max-fixtures must be at least 1" if limit == "0" else f"split {split} has {count} fixtures, above the limit of 3"
        )
        assert message in result.stderr
        assert sorted(p.name for p in loop.state.iterdir()) == before


def test_report_passes_max_fixtures_to_the_verdict(loop: Loop) -> None:
    loop.ready()
    assert loop("report", "--max-fixtures", "2").returncode == 2  # dev has 3 fixtures
    assert loop("report", "--max-fixtures", "3").returncode == 0


@pytest.mark.parametrize(("cmd", "launches"), [("baseline", 2), ("round", 1), ("finish", 3)])
def test_measuring_commands_report_their_launches_and_accept_a_count_equal_to_the_budget(loop, cmd, launches):
    loop.kept() if cmd == "finish" else loop.ready()
    result = loop(cmd, *loop.opts, "--max-launches", str(launches))
    assert result.returncode == 0, result.stderr
    assert decision(result)["launches"] == launches


@pytest.mark.parametrize(("cmd", "launches"), [("baseline", 2), ("round", 1), ("finish", 3)])
@pytest.mark.parametrize("budget", ["one_below", "0", "-1"], ids=["one_below_the_count", "zero_estimate_only", "negative"])
def test_measuring_commands_refuse_a_count_above_the_budget_before_running_anything(loop, cmd, launches, budget):
    loop.kept() if cmd == "finish" else loop.ready()
    budget = str(launches - 1) if budget == "one_below" else budget
    before = sorted(p.name for p in loop.state.iterdir())
    result = loop(cmd, *loop.opts, "--max-launches", budget)
    assert result.returncode == 2
    if budget == "0":
        assert result.stderr == f"launches: {launches} (estimate; --max-launches 0 asked for no run)\n"
    else:
        assert (
            f"ERROR: this measurement needs {launches} executor and judge launches, above the budget of {budget}" in result.stderr
        )
    assert sorted(p.name for p in loop.state.iterdir()) == before  # no metrics, ledger or holdout marker written


@pytest.mark.parametrize(("cmd", "launches"), [("baseline", 2), ("round", 1), ("finish", 3)])
def test_measuring_commands_give_the_launch_estimate_right_after_init(loop, cmd, launches):
    loop.init()
    result = loop(cmd, *loop.opts, "--max-launches", "0")
    assert (result.returncode, result.stderr) == (2, f"launches: {launches} (estimate; --max-launches 0 asked for no run)\n")


def test_finish_without_a_kept_round_is_not_refused_for_a_budget_it_does_not_use(loop):
    loop.ready()
    result = loop("finish", *loop.opts, "--max-launches", "1")  # finish would need 3
    assert result.returncode == 0, result.stderr
    assert decision(result)["decision"] == "not run"


def test_finish_without_a_kept_round_launches_nothing_and_leaves_the_holdout_unused(loop):
    loop.ready()
    loop.set_trial("rule B")  # no gain: reverted
    loop.ok("round", *loop.opts)
    log = loop.w / "launches.log"
    result = loop("finish", *loop.opts, STUB_LOG=str(log))
    assert result.returncode == 0, result.stderr
    assert (decision(result)["decision"], decision(result)["applied"], decision(result)["launches"]) == ("not run", False, 0)
    assert not log.exists()
    assert not (loop.state / "holdout_started.json").exists()
    assert not any(e["phase"] == "holdout" for e in LOOP_MODULE.read_ledger(loop.state))
    assert (loop.target / "SKILL.md").read_text() == "rule A\n"
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    result = loop("finish", *loop.opts, STUB_LOG=str(log))  # with a kept round the holdout runs as before
    assert result.returncode == 0, result.stderr
    assert (decision(result)["applied"], len(log.read_text().splitlines())) == (True, 3)


def test_baseline_refuses_more_launches_than_the_default_budget_unless_overridden(loop):
    loop.init()
    runs = str(MAX_LAUNCHES // 2 + 1)  # 2 arms x runs > MAX_LAUNCHES
    refused = loop("baseline", *loop.opts, "--runs", runs)
    assert refused.returncode == 2
    assert f"above the budget of {MAX_LAUNCHES}" in refused.stderr
    assert not (loop.state / "metrics_kept_dev.json").exists()
    result = loop("baseline", *loop.opts, "--runs", runs, "--max-launches", str(2 * int(runs)))
    assert result.returncode == 0, result.stderr
    assert decision(result)["launches"] == 2 * int(runs)


def ledger_decisions(loop: Loop) -> list:
    return [json.loads(line)["decision"] for line in (loop.state / "ledger.jsonl").read_text().splitlines()]


@pytest.mark.parametrize("copy", ["kept", "snapshot"])
def test_finish_resume_stops_when_snapshot_or_kept_changed(loop: Loop, copy: str) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    before = ledger_decisions(loop)
    assert loop("finish", *loop.opts, fail_match="out_final/r1.json").returncode == 2
    (loop.state / copy / "SKILL.md").write_text("rule A GOOD edited\n")
    result = loop("finish", *loop.opts, fail_match="r1.json")  # r1.json fails any run that starts
    assert result.returncode == 3
    assert f"state/{copy}" in result.stderr
    assert ledger_decisions(loop)[: len(before)] == before
    assert (loop.target / "SKILL.md").read_text() == "rule A\n"


def test_finish_failed_in_its_first_holdout_measurement_ends_the_loop_and_resumes_on_the_same_skills(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    assert loop("finish", *loop.opts, fail_match="out_final/r1.json").returncode == 2
    assert ledger_decisions(loop) == ["keep"]  # no holdout entry
    assert not (loop.state / "verdict_holdout.md").exists()
    for cmd in ("round", "baseline"):
        blocked = loop(cmd, *loop.opts, fail_match="r1.json")
        assert blocked.returncode == 2
        assert "finish has started on the holdout" in blocked.stderr
    result = loop("finish", *loop.opts)
    assert result.returncode == 0, result.stderr
    assert (decision(result)["decision"], decision(result)["applied"]) == ("keep", True)
    assert (loop.state / "verdict_holdout.md").read_text().splitlines()[-1] == decision(result)["line"]


def test_finish_resume_ignores_pycache_in_the_state_copies(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    assert loop("finish", *loop.opts, fail_match="out_final/r1.json").returncode == 2
    for copy in ("snapshot", "kept"):
        (loop.state / copy / "__pycache__").mkdir()
        (loop.state / copy / "__pycache__" / "x.cpython.pyc").write_bytes(b"\0")
    result = loop("finish", *loop.opts)
    assert result.returncode == 0, result.stderr
    assert decision(result)["decision"] == "keep"
