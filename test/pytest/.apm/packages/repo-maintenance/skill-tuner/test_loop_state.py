"""Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/loop_state.py

- init copies the whole skill directory (minus --skill-ignore patterns and __pycache__) into snapshot, kept and trial,
  and refuses a missing skill, a non-empty state directory or a state directory inside the target
- round keeps a trial that gains recall, restores trial from kept on a revert, and stops after a second consecutive revert
- round numbers rounds from the ledger and refuses to run before init, before a baseline or after a stop
- round refuses a trial that changed a file outside SKILL.md and references/, and records nothing when fewer runs
  finished than requested
- baseline measures kept on dev, passes the judge options to run_arms and measures task fixtures with rubric items
- baseline and finish exit 2 without a ledger entry when a run failed twice
- finish refuses a second holdout with exit 3 before measuring, applies the kept skill only when the holdout decision
  is keep, and keeps target files that --skill-ignore left out of the copies
- baseline also measures bare and keeps the original dev metrics after a kept round; finish also measures bare on the
  holdout and writes the holdout verdict; report writes the dev verdict without running executors
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest
from helpers import run_script

LOOP = ".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/loop_state.py"

# Stub executor: finds the defects only when the arm's SKILL.md contains the word GOOD.
STUB = """#!/usr/bin/env bash
skill_dir="$1"; prompt="$2"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
if [[ -n "${STUB_FAIL_MATCH:-}" && "${out}" == *"${STUB_FAIL_MATCH}" ]]; then exit 1; fi
if grep -q GOOD "${skill_dir}/SKILL.md" 2> /dev/null; then
    echo '{"findings":[{"fixture":"a","line":3,"snippet":"var x = 1","summary":"x"},\
{"fixture":"c","line":3,"snippet":"var y = 1","summary":"y"}]}' > "${out}"
else
    echo '{"findings":[]}' > "${out}"
fi
"""

FIXTURES = {
    "fixtures": [
        {
            "id": "a",
            "split": "dev",
            "kind": "seeded",
            "file": "dev/a/a.go.txt",
            "length": 3,
            "defects": [{"id": "D1", "lines": [[3, 3]]}],
        },
        {
            "id": "c",
            "split": "holdout",
            "kind": "seeded",
            "file": "holdout/c/c.go.txt",
            "length": 3,
            "defects": [{"id": "D2", "lines": [[3, 3]]}],
        },
    ]
}


class Loop:
    """Workspace with a fixture set, a target skill, a stub executor and a state directory under tmp_path."""

    def __init__(self, w: Path) -> None:
        self.w = w
        self.target = w / "target"
        self.state = w / "state"
        (w / "fix/dev/a").mkdir(parents=True)
        (w / "fix/holdout/c").mkdir(parents=True)
        (self.target / "references").mkdir(parents=True)
        (w / "fix/dev/a/a.go.txt").write_text("package a\n\nvar x = 1\n")
        (w / "fix/holdout/c/c.go.txt").write_text("package c\n\nvar y = 1\n")
        (w / "fix/fixtures.json").write_text(json.dumps(FIXTURES))
        (self.target / "SKILL.md").write_text("rule A\n")
        (self.target / "references/r.md").write_text("ref\n")
        stub = w / "stub.sh"
        stub.write_text(STUB)
        stub.chmod(0o755)
        self.opts = [
            "--fixtures",
            str(w / "fix/fixtures.json"),
            "--runs",
            "2",
            "--executor-cmd",
            f"{stub} {{skill_dir}} {{prompt}}",
        ]

    def __call__(self, cmd: str, *args: str, fail_match: str = ""):
        return run_script(LOOP, cmd, "--state", str(self.state), *args, env={"STUB_FAIL_MATCH": fail_match})

    def ok(self, cmd: str, *args: str) -> None:
        result = self(cmd, *args)
        assert result.returncode == 0, result.stderr

    def init(self, *args: str) -> None:
        self.ok("init", "--target", str(self.target), *args)

    def ready(self) -> None:
        self.init()
        self.ok("baseline", *self.opts)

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
    assert loop("baseline", *loop.opts, fail_match="r2.json").returncode == 2
    loop.ok("baseline", *loop.opts)
    assert loop("finish", *loop.opts, fail_match="r2.json").returncode == 2
    assert loop.ledger_empty()
    assert (loop.target / "SKILL.md").read_text() == "rule A\n"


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
    assert decision(result)["line"] == "**Verdict (dev):** skill does not help; improved"
    assert (loop.state / "verdict_dev.md").is_file()


def test_report_says_no_change_when_no_round_was_kept(loop: Loop) -> None:
    loop.ready()
    result = loop("report")
    assert result.returncode == 0, result.stderr
    assert decision(result)["line"].endswith("; no change")


def test_baseline_run_again_after_a_kept_round_keeps_the_original_dev_metrics(loop: Loop) -> None:
    loop.ready()
    loop.set_trial("rule A GOOD")
    loop.ok("round", *loop.opts)
    loop.ok("baseline", *loop.opts)
    assert json.loads((loop.state / "metrics_original_dev.json").read_text())["recall"] == 0.0
    assert decision(loop("report"))["line"].endswith("; improved")


def test_finish_records_no_holdout_when_the_verdict_cannot_be_written(loop: Loop) -> None:
    loop.ready()
    (loop.state / "verdict_holdout.md").mkdir()
    assert loop("finish", *loop.opts).returncode == 2
    assert loop.ledger_empty()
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


def test_baseline_passes_the_judge_options_and_measures_task_fixtures_with_rubric_items(loop: Loop) -> None:
    w = loop.w
    (w / "fix/dev/t1/in").mkdir(parents=True)
    (w / "fix/dev/t1/in/seed.txt").write_text("seed\n")
    (w / "fix/fixtures.json").write_text(
        json.dumps(
            {
                "fixtures": [
                    {
                        "id": "t1",
                        "split": "dev",
                        "kind": "task",
                        "prompt": "make the file",
                        "inputs": "dev/t1/in",
                        "assertions": [{"id": "t1-A1", "type": "file_exists", "path": "seed.txt"}],
                        "rubric": [{"id": "t1-R1", "text": "clear"}],
                    },
                ]
            }
        )
    )
    task_stub = w / "task_stub.sh"
    task_stub.write_text('#!/usr/bin/env bash\nout="$(grep -A1 \'to this file:\' <<< "$1" | tail -1)"\necho done > "${out}"\n')
    judge_stub = w / "judge_stub.sh"
    judge_stub.write_text(
        "#!/usr/bin/env bash\nout=\"$(grep -o 'JSON file to [^ ]*' <<< \"$1\" | cut -d' ' -f4)\"\n"
        'echo \'{"items":[{"id":"t1-R1","pass":true}]}\' > "${out}"\n'
    )
    task_stub.chmod(0o755)
    judge_stub.chmod(0o755)
    loop.init()
    result = loop(
        "baseline",
        "--fixtures",
        str(w / "fix/fixtures.json"),
        "--runs",
        "2",
        "--model",
        "exec-m",
        "--executor-cmd",
        f"{task_stub} {{prompt}} {{model}}",
        "--judge-cmd",
        f"{judge_stub} {{prompt}} {{model}}",
        "--judge-model",
        "judge-m",
    )
    assert result.returncode == 0, result.stderr
    metrics = json.loads((loop.state / "metrics_kept_dev.json").read_text())
    assert metrics["rubric_hits"]["t1-R1"] == 2
    assert metrics["defect_hits"]["t1-A1"] == 2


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


def test_finish_exits_3_before_measuring_when_the_holdout_was_already_used(loop: Loop) -> None:
    loop.ready()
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


def test_init_copies_scripts_and_leaves_out_skill_ignore_patterns_and_pycache(loop: Loop) -> None:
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
    result = loop("round", *loop.opts, fail_match="r2.json")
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
