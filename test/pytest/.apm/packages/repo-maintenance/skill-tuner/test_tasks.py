"""Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tasks.py

Exercised through `tally.py score`, which loads task fixtures via tasks.py.

- task assertions are counted per run and per assertion through tally.py score, for every deterministic type, with the
  per-run rows, the owning fixture of each item and the item counts (recall and rubric items; guard assertions)
- a failed guard assertion adds a negative finding instead of lowering a hit
- a run with a missing answer or work copy fails its assertions instead of aborting the score
- rubric items take the majority of the judge repeats per run and report the share of unanimous verdicts
- a rubric item below the agreement limit is reported as unstable and left out of the rubric recall; with one judge
  repeat, agreement is not measured (null) and no item is reported unstable
- unsafe paths, unknown types, bad regular expressions, duplicate ids and a missing judgment exit 2
"""

from __future__ import annotations

import json
import shutil
from pathlib import Path

import pytest
from helpers import run_script

TALLY = ".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py"


def base_fixture() -> dict:
    return {
        "id": "t1",
        "split": "dev",
        "kind": "task",
        "prompt": "do the task",
        "inputs": "dev/t1/in",
        "assertions": [
            {"id": "t1-A1", "type": "file_exists", "path": "made.txt"},
            {"id": "t1-A2", "type": "file_contains", "path": "made.txt", "pattern": "^answer=4$"},
            {"id": "t1-A3", "type": "file_absent", "path": "junk.txt"},
            {"id": "t1-A4", "type": "output_matches", "pattern": "parse_args"},
            {"id": "t1-A5", "type": "transcript_matches", "pattern": r"references/common-checklist\.md"},
            {"id": "t1-A6", "type": "command_exits", "argv": ["test", "-f", "made.txt"]},
            {"id": "t1-G1", "type": "output_absent", "pattern": "helper", "guard": True},
        ],
    }


def write_fixture(w: Path, fixture: dict) -> None:
    (w / "fix/fixtures.json").write_text(json.dumps({"fixtures": [fixture]}))


@pytest.fixture
def w(tmp_path: Path) -> Path:
    for d in ("fix/dev/t1/in", "runs/r1/t1", "runs/r2/t1"):
        (tmp_path / d).mkdir(parents=True)
    (tmp_path / "fix/dev/t1/in/seed.txt").write_text("seed\n")
    write_fixture(tmp_path, base_fixture())
    # run 1 satisfies everything; run 2 misses most
    (tmp_path / "runs/r1/t1/made.txt").write_text("answer=4\n")
    (tmp_path / "runs/r1/t1.answer.txt").write_text("it covers parse_args\n")
    (tmp_path / "runs/r1/t1.transcript.txt").write_text("Read references/common-checklist.md\n")
    (tmp_path / "runs/r2/t1/junk.txt").write_text("junk\n")
    (tmp_path / "runs/r2/t1.answer.txt").write_text("it covers helper only\n")
    (tmp_path / "runs/r2/t1.transcript.txt").write_text("")
    return tmp_path


def score(w: Path, *args: str):
    return run_script(
        TALLY,
        "score",
        "--fixtures",
        str(w / "fix/fixtures.json"),
        "--split",
        "dev",
        "--task-runs",
        str(w / "runs"),
        "--out",
        str(w / "m.json"),
        *args,
    )


def metrics(w: Path) -> dict:
    return json.loads((w / "m.json").read_text())


def write_judgments(w: Path, votes_by_run: dict[str, dict[str, list[dict]]]) -> None:
    """votes_by_run: run -> {"j1": items, ...}; writes judge/<run>/t1.<j>.json."""
    for run, files in votes_by_run.items():
        (w / "judge" / run).mkdir(parents=True, exist_ok=True)
        for name, items in files.items():
            (w / "judge" / run / f"t1.{name}.json").write_text(json.dumps({"items": items}))


def test_counts_assertions_per_run_and_failed_guard_is_negative_finding(w):
    r = score(w)
    assert r.returncode == 0, r.stderr
    m = metrics(w)
    assert m["defect_hits"] == {f"t1-A{i}": 1 for i in range(1, 7)}
    assert m["negative_findings"] == 1
    assert m["runs"] == 2
    assert m["recall"] == 0.5
    assert m["run_hits"] == {f"t1-A{i}": [1, 0] for i in range(1, 7)}
    assert m["run_negatives"] == [0, 1]
    assert m["fixture_of"] == {f"t1-A{i}": "t1" for i in range(1, 7)}
    assert m["item_counts"] == {"items": 6, "guards": 1, "fixtures": 1}


GUARD = {"id": "t2-G1", "type": "output_absent", "pattern": "helper", "guard": True}


@pytest.mark.parametrize(
    ("rubric", "counts"),
    [([], {"items": 6, "guards": 2, "fixtures": 2}), ([{"id": "t2-R1", "text": "x"}], {"items": 7, "guards": 2, "fixtures": 2})],
    ids=["guards_only", "guards_and_rubric"],
)
def test_counts_recall_and_rubric_items_as_items_and_guard_assertions_as_guards(w, rubric, counts):
    t2 = {**base_fixture(), "id": "t2", "assertions": [GUARD], "rubric": rubric}
    (w / "fix/fixtures.json").write_text(json.dumps({"fixtures": [base_fixture(), t2]}))
    for run in ("r1", "r2"):
        (w / "judge" / run).mkdir(parents=True)
        (w / "judge" / run / "t2.j1.json").write_text(json.dumps({"items": [{"id": "t2-R1", "pass": True}]}))
    r = score(w, "--judgments", str(w / "judge"))
    assert r.returncode == 0, r.stderr
    assert metrics(w)["item_counts"] == counts


def test_missing_answer_or_work_copy_fails_assertions_without_aborting(w):
    shutil.rmtree(w / "runs/r1/t1")
    (w / "runs/r1/t1.answer.txt").unlink()
    r = score(w)
    assert r.returncode == 0, r.stderr
    assert metrics(w)["defect_hits"]["t1-A1"] == 0


def test_rubric_takes_majority_of_repeats_and_reports_agreement(w):
    fx = base_fixture()
    fx["rubric"] = [{"id": "t1-R1", "text": "clear"}, {"id": "t1-R2", "text": "complete"}]
    write_fixture(w, fx)
    votes = {
        "r1": {"t1-R1": [True, True, True], "t1-R2": [True, False, True]},
        "r2": {"t1-R1": [True, True, True], "t1-R2": [False, True, False]},
    }
    write_judgments(
        w, {run: {f"j{k + 1}": [{"id": i, "pass": v[k]} for i, v in per.items()] for k in range(3)} for run, per in votes.items()}
    )
    r = score(w, "--judgments", str(w / "judge"))
    assert r.returncode == 0, r.stderr
    m = metrics(w)
    assert m["rubric_hits"] == {"t1-R1": 2, "t1-R2": 1}
    assert m["rubric_run_hits"] == {"t1-R1": [1, 1], "t1-R2": [1, 0]}
    assert m["rubric_agreement"] == {"t1-R1": 1.0, "t1-R2": 0.0}
    assert m["rubric_unstable"] == ["t1-R2"]
    assert m["rubric_recall"] == 1.0


def test_rubric_with_one_judge_repeat_reports_agreement_as_not_measured(w) -> None:
    fx = base_fixture()
    fx["rubric"] = [{"id": "t1-R1", "text": "clear"}]
    write_fixture(w, fx)
    write_judgments(w, {run: {"j1": [{"id": "t1-R1", "pass": run == "r1"}]} for run in ("r1", "r2")})
    r = score(w, "--judgments", str(w / "judge"))
    assert r.returncode == 0, r.stderr
    m = metrics(w)
    assert (m["rubric_run_hits"], m["rubric_agreement"], m["rubric_unstable"]) == ({"t1-R1": [1, 0]}, None, [])


@pytest.mark.parametrize(("names", "code"), [(["r1", "r2"], 0), (["r1", "r3"], 2)], ids=["same_runs", "other_runs"])
def test_score_pairs_seeded_and_task_runs_by_run_name_and_refuses_different_ones(w, names, code) -> None:
    seeded = {"id": "s1", "split": "dev", "kind": "seeded", "defects": [{"id": "s1-D1", "lines": [[1, 1]]}]}
    (w / "fix/fixtures.json").write_text(json.dumps({"fixtures": [base_fixture(), seeded]}))
    (w / "findings").mkdir()
    for name in names:
        (w / "findings" / f"{name}.json").write_text(json.dumps({"findings": []}))
    r = score(w, "--findings", str(w / "findings"))
    assert r.returncode == code, r.stderr
    assert ("seeded runs (r1, r3) and task runs (r1, r2) differ" in r.stderr) is (code == 2)


def test_rubric_without_judgments_exits_2(w):
    fx = base_fixture()
    fx["rubric"] = [{"id": "t1-R1", "text": "clear"}]
    write_fixture(w, fx)
    r = score(w)
    assert r.returncode == 2
    assert "--judgments" in r.stdout + r.stderr


def test_rubric_exits_2_when_the_judged_runs_differ_from_the_task_runs(w):
    fx = base_fixture()
    fx["rubric"] = [{"id": "t1-R1", "text": "clear"}]
    write_fixture(w, fx)
    write_judgments(w, {"r1": {"j1": [{"id": "t1-R1", "pass": True}]}})
    r = score(w, "--judgments", str(w / "judge"))
    assert r.returncode == 2
    assert "1 judged runs but the task runs are 2" in r.stderr


def _unsafe_path(a: dict) -> None:
    if a["id"] == "t1-A1":
        a["path"] = "../made.txt"


def _unknown_type(a: dict) -> None:
    if a["type"] == "file_absent":
        a["type"] = "file_gone"


def _bad_regex(a: dict) -> None:
    if a["id"] == "t1-A2":
        a["pattern"] = "("


def _duplicate_id(a: dict) -> None:
    if a["id"] == "t1-A2":
        a["id"] = "t1-A1"


@pytest.mark.parametrize(
    "mutate",
    [_unsafe_path, _unknown_type, _bad_regex, _duplicate_id],
    ids=["unsafe_path", "unknown_type", "bad_regex", "duplicate_id"],
)
def test_invalid_assertion_exits_2(w, mutate):
    fx = base_fixture()
    for a in fx["assertions"]:
        mutate(a)
    write_fixture(w, fx)
    assert score(w).returncode == 2


@pytest.mark.parametrize(
    ("field", "value", "message"),
    [
        ("id", "../victim", "one path component"),
        ("inputs", "dev/missing", "must be a directory"),
    ],
    ids=["path_like_task_id", "missing_inputs_directory"],
)
def test_bad_task_id_or_missing_inputs_exits_2(w, field, value, message):
    fx = base_fixture()
    fx[field] = value
    write_fixture(w, fx)
    r = score(w)
    assert r.returncode == 2
    assert message in r.stdout + r.stderr


def test_duplicated_id_in_one_judgment_file_counts_as_one_vote(w):
    fx = base_fixture()
    fx["rubric"] = [{"id": "t1-R1", "text": "clear"}]
    write_fixture(w, fx)
    files = {
        "j1": [{"id": "t1-R1", "pass": False}, {"id": "t1-R1", "pass": False}],
        "j2": [{"id": "t1-R1", "pass": True}],
        "j3": [{"id": "t1-R1", "pass": True}],
    }
    write_judgments(w, {"r1": files, "r2": files})
    r = score(w, "--judgments", str(w / "judge"))
    assert r.returncode == 0, r.stderr
    assert metrics(w)["rubric_hits"]["t1-R1"] == 2
