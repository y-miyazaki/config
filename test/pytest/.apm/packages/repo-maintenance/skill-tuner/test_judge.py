"""Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/judge.py

- judges all rubric items of every fixture of a run in one call per repeat (default DEFAULT_JUDGE_REPEATS of
  tally.py, one) and writes one verdict file per fixture and repeat; no call when no fixture has rubric items
- requests an incomplete verdict (an item id missing) again like a malformed one; when it still fails, the run loses
  every rubric verdict of that call
- refuses a judge model that is unnamed or equal to the executor model, with exit 2
- never names the arm and sends the task, the answer, the transcript tail, the files and the rubric to the judge
- requests a missing or malformed verdict once more and reports verdicts that still fail under missing
- with --max-retries N, requests at most N verdicts once more over all jobs and reports the retries used
- rejects a command that cannot pass {prompt} or holds an unknown placeholder with exit 2
- refuses a judge command without {model} and compares the judge and executor models ignoring case
"""

from __future__ import annotations

import json
import re
from pathlib import Path

import pytest
from helpers import load_module, run_script

SCRIPT = ".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/judge.py"
TALLY = load_module(".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py")

# Stub judge: records each prompt, then answers every rubric id listed in it (`- <id>: <text>`), R2 items false.
# STUB_FAIL_MATCH fails calls for that out path, STUB_BAD_FIRST=1 writes malformed JSON on each first call, and
# STUB_DROP_ID leaves that id out of the verdict.
STUB = """#!/usr/bin/env bash
prompt="$1"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
[[ -n "${STUB_LOG:-}" ]] && printf '%s\\n<<<END>>>\\n' "${prompt}" >> "${STUB_LOG}"
if [[ -n "${STUB_FAIL_MATCH:-}" && "${out}" == *"${STUB_FAIL_MATCH}" ]]; then exit 1; fi
if [[ "${STUB_BAD_FIRST:-}" == 1 && ! -e "${out}.seen" ]]; then touch "${out}.seen"; echo 'not json' > "${out}"; exit 0; fi
items=()
for id in $(grep -oE '^- [A-Za-z0-9]+-R[0-9]+:' <<< "${prompt}" | cut -c3- | tr -d :); do
    [[ "${id}" == "${STUB_DROP_ID:-}" ]] && continue
    [[ "${id}" == *R2 ]] && pass=false || pass=true
    items+=("{\\"id\\":\\"${id}\\",\\"pass\\":${pass}}")
done
(IFS=,; echo "{\\"items\\":[${items[*]}]}") > "${out}"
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
    r = judge(w, "--repeats", "3")
    assert r.returncode == 0, r.stderr
    assert (w / "judge/r1/t1.j1.json").is_file()
    assert (w / "judge/r2/t1.j3.json").is_file()
    assert not (w / "judge/r1/t2.j1.json").exists()
    assert '"judgments": 6' in r.stdout  # one call per run and repeat
    assert '"missing": 0' in r.stdout


def add_rubric_fixture(w: Path) -> None:
    """Give t2 a rubric item and evidence, so two fixtures of the split have rubric items."""
    data = json.loads((w / "fix/fixtures.json").read_text())
    data["fixtures"][1]["rubric"] = [{"id": "t2-R1", "text": "names the file"}]
    (w / "fix/fixtures.json").write_text(json.dumps(data))
    for run in ("r1", "r2"):
        (w / "runs" / run / "t2.answer.txt").write_text(f"answer of t2 in {run}\n")


def test_judges_the_rubric_items_of_every_fixture_of_a_run_in_one_call(w) -> None:
    add_rubric_fixture(w)
    log = w / "prompts.log"
    r = judge(w, "--parallel", "1", env={"STUB_LOG": str(log)})  # one call at a time keeps the log lines apart
    assert r.returncode == 0, r.stderr
    prompts = log.read_text().split("<<<END>>>\n")[:-1]
    assert len(prompts) == 2  # one call per run, not per fixture
    assert all("do the task" in p and "no rubric" in p and "answer of t2" in p for p in prompts)
    verdicts = {f: json.loads((w / "judge/r1" / f).read_text())["items"] for f in ("t1.j1.json", "t2.j1.json")}
    assert verdicts == {
        "t1.j1.json": [{"id": "t1-R1", "pass": True}, {"id": "t1-R2", "pass": False}],
        "t2.j1.json": [{"id": "t2-R1", "pass": True}],
    }


@pytest.mark.parametrize(("max_retries", "missing"), [("0", 2), ("2", 2)])
def test_requests_an_incomplete_verdict_again_and_reports_it_missing_when_still_incomplete(w, max_retries, missing):
    add_rubric_fixture(w)
    r = judge(w, "--max-retries", max_retries, env={"STUB_DROP_ID": "t2-R1"})
    assert r.returncode == 0, r.stderr
    out = json.loads(r.stdout.splitlines()[-1])
    assert (out["missing"], out["retries"]) == (missing, int(max_retries))
    assert not list((w / "judge").rglob("t1.j*.json"))  # one failed call loses every rubric verdict of its run


def test_makes_no_call_when_no_fixture_has_rubric_items(w) -> None:
    data = json.loads((w / "fix/fixtures.json").read_text())
    data["fixtures"] = data["fixtures"][1:]
    (w / "fix/fixtures.json").write_text(json.dumps(data))
    log = w / "prompts.log"
    r = judge(w, env={"STUB_LOG": str(log)})
    assert (r.returncode, json.loads(r.stdout.splitlines()[-1])["judgments"], log.exists()) == (0, 0, False)


def test_judges_once_per_run_and_fixture_by_default(w) -> None:
    r = judge(w)
    assert r.returncode == 0, r.stderr
    assert (w / "judge/r1/t1.j1.json").is_file()
    assert not (w / "judge/r1/t1.j2.json").exists()
    assert json.loads(r.stdout.splitlines()[-1])["repeats"] == TALLY.DEFAULT_JUDGE_REPEATS == 1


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
    r = judge(w, "--repeats", "1", env={"STUB_FAIL_MATCH": "r2/+all.j1.json"})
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


@pytest.mark.parametrize(("max_retries", "missing", "retries"), [("0", 2, 0), ("1", 1, 1), ("2", 0, 2)])
def test_retries_no_more_verdicts_than_max_retries_over_all_jobs(w, max_retries, missing, retries):
    r = judge(w, "--repeats", "1", "--max-retries", max_retries, env={"STUB_BAD_FIRST": "1"})
    assert r.returncode == 0, r.stderr
    out = json.loads(r.stdout.splitlines()[-1])
    assert (out["missing"], out["retries"]) == (missing, retries)


def test_removes_verdicts_of_an_earlier_call_with_more_repeats(w) -> None:
    assert judge(w, "--repeats", "3").returncode == 0
    r = judge(w, "--repeats", "1")
    assert r.returncode == 0, r.stderr
    for run in ("r1", "r2"):
        assert sorted(p.name for p in (w / "judge" / run).glob("t1.j*.json")) == ["t1.j1.json"]


def test_rejects_negative_max_retries(w) -> None:
    r = judge(w, "--max-retries", "-1")
    assert r.returncode == 2
    assert "--max-retries must not be negative" in r.stderr
    assert not (w / "judge").exists()


def test_keeps_the_verdict_of_a_fixture_whose_id_is_rubric(w) -> None:
    data = json.loads((w / "fix/fixtures.json").read_text())
    data["fixtures"][0] = {**data["fixtures"][0], "id": "rubric", "rubric": [{"id": "rubric-R1", "text": "is clear"}]}
    (w / "fix/fixtures.json").write_text(json.dumps(data))
    for run in ("r1", "r2"):
        (w / "runs" / run / "t1").rename(w / "runs" / run / "rubric")
        (w / "runs" / run / "t1.answer.txt").rename(w / "runs" / run / "rubric.answer.txt")
    r = judge(w)
    assert r.returncode == 0, r.stderr
    for run in ("r1", "r2"):
        assert sorted(p.name for p in (w / "judge" / run).iterdir()) == ["rubric.j1.json"]
        assert json.loads((w / "judge" / run / "rubric.j1.json").read_text()) == {"items": [{"id": "rubric-R1", "pass": True}]}
