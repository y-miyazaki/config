"""Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/judge.py

- judges every run and rubric fixture the requested number of times and writes one verdict file per repeat
- refuses a judge model that is unnamed or equal to the executor model, with exit 2
- never names the arm and sends the task, the answer, the transcript tail, the files and the rubric to the judge
- requests a missing or malformed verdict once more and reports verdicts that still fail under missing
- rejects a command that cannot pass {prompt} or holds an unknown placeholder with exit 2
- refuses a judge command without {model} and compares the judge and executor models ignoring case
"""

from __future__ import annotations

import json
import re
from pathlib import Path

import pytest
from helpers import run_script

SCRIPT = ".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/judge.py"

# Stub judge: records the prompt, then passes every rubric id (STUB_FAIL_MATCH makes calls for that path fail).
STUB = """#!/usr/bin/env bash
prompt="$1"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
[[ -n "${STUB_LOG:-}" ]] && printf '%s\\n' "${prompt}" >> "${STUB_LOG}"
if [[ -n "${STUB_FAIL_MATCH:-}" && "${out}" == *"${STUB_FAIL_MATCH}" ]]; then exit 1; fi
if [[ "${STUB_BAD_FIRST:-}" == 1 && ! -e "${out}.seen" ]]; then touch "${out}.seen"; echo 'not json' > "${out}"; exit 0; fi
echo '{"items":[{"id":"t1-R1","pass":true},{"id":"t1-R2","pass":false}]}' > "${out}"
"""


@pytest.fixture
def w(tmp_path: Path) -> Path:
    for d in ("fix", "runs/r1/t1", "runs/r2/t1"):
        (tmp_path / d).mkdir(parents=True)
    (tmp_path / "runs/r1/t1/made.txt").write_text("made\n")
    (tmp_path / "runs/r1/t1.answer.txt").write_text("final answer text\n")
    (tmp_path / "runs/r1/t1.transcript.txt").write_text("transcript text\n")
    (tmp_path / "runs/r2/t1.answer.txt").write_text("second answer\n")
    (tmp_path / "fix/fixtures.json").write_text(
        json.dumps(
            {
                "fixtures": [
                    {
                        "id": "t1",
                        "split": "dev",
                        "kind": "task",
                        "prompt": "do the task",
                        "rubric": [{"id": "t1-R1", "text": "is clear"}, {"id": "t1-R2", "text": "is complete"}],
                    },
                    {
                        "id": "t2",
                        "split": "dev",
                        "kind": "task",
                        "prompt": "no rubric",
                        "assertions": [{"id": "t2-A1", "type": "file_exists", "path": "x"}],
                    },
                ]
            }
        )
    )
    stub = tmp_path / "stub.sh"
    stub.write_text(STUB)
    stub.chmod(0o755)
    return tmp_path


def judge_raw(w: Path, judge_cmd: str, judge_model: str, *args: str, env: dict[str, str] | None = None):
    return run_script(
        SCRIPT,
        "--fixtures",
        str(w / "fix/fixtures.json"),
        "--split",
        "dev",
        "--task-runs",
        str(w / "runs"),
        "--out",
        str(w / "judge"),
        "--judge-cmd",
        judge_cmd,
        "--judge-model",
        judge_model,
        "--executor-model",
        "exec-m",
        *args,
        env=env,
    )


def judge(w: Path, *args: str, judge_model: str = "judge-m", env: dict[str, str] | None = None):
    return judge_raw(w, f"{w}/stub.sh {{prompt}} {{model}}", judge_model, *args, env=env)


def test_writes_one_verdict_file_per_run_fixture_and_repeat(w):
    r = judge(w)
    assert r.returncode == 0, r.stderr
    assert (w / "judge/r1/t1.j1.json").is_file()
    assert (w / "judge/r2/t1.j3.json").is_file()
    assert not (w / "judge/r1/t2.j1.json").exists()
    assert '"judgments": 6' in r.stdout
    assert '"missing": 0' in r.stdout


def test_honors_repeats(w):
    r = judge(w, "--repeats", "1")
    assert r.returncode == 0, r.stderr
    assert (w / "judge/r1/t1.j1.json").is_file()
    assert not (w / "judge/r1/t1.j2.json").exists()


def test_refuses_judge_model_equal_to_executor_or_unnamed(w):
    r = judge(w, judge_model="exec-m")
    assert r.returncode == 2
    assert "must differ" in r.stdout + r.stderr
    unnamed = judge_raw(w, f"{w}/stub.sh {{model}} {{prompt}}", " ")
    assert unnamed.returncode == 2
    assert "must differ" in unnamed.stdout + unnamed.stderr or "model" in unnamed.stdout + unnamed.stderr


def test_prompt_carries_evidence_and_rubric_but_no_arm_name(w):
    log = w / "prompts.log"
    r = judge(w, "--repeats", "1", env={"STUB_LOG": str(log)})
    assert r.returncode == 0, r.stderr
    text = log.read_text()
    for needle in ("do the task", "final answer text", "transcript text", "made.txt", "t1-R2: is complete"):
        assert needle in text
    assert not re.search(r"bare|current|trial", text, re.IGNORECASE)


def test_retries_malformed_verdict_once_and_reports_still_failing(w):
    r = judge(w, "--repeats", "1", env={"STUB_BAD_FIRST": "1"})
    assert r.returncode == 0, r.stderr
    assert '"missing": 0' in r.stdout
    r = judge(w, "--repeats", "1", env={"STUB_FAIL_MATCH": "r2/t1.j1.json"})
    assert r.returncode == 0, r.stderr
    assert '"missing": 1' in r.stdout
    assert not (w / "judge/r2/t1.j1.json").exists()


@pytest.mark.parametrize("suffix", ["", " {prompt} {nope}"], ids=["no_prompt", "unknown_placeholder"])
def test_rejects_command_without_prompt_or_with_unknown_placeholder(w, suffix):
    assert judge_raw(w, f"{w}/stub.sh{suffix}", "judge-m").returncode == 2


def test_refuses_command_without_model_and_compares_models_ignoring_case(w):
    r = judge_raw(w, f"{w}/stub.sh {{prompt}}", "judge-m")
    assert r.returncode == 2
    assert "{model}" in r.stdout + r.stderr
    r = judge(w, judge_model=" Exec-M")
    assert r.returncode == 2
    assert "differ" in r.stdout + r.stderr
