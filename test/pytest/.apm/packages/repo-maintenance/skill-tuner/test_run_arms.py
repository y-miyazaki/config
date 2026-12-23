"""Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/run_arms.py

- runs every arm the requested number of times on one split and writes one metrics file per arm
- exits 2 when no run produces any findings file
- copies only the requested split's fixture sources, without the .txt suffix, and the whole skill directory
  (scripts and assets included) minus --skill-ignore patterns, __pycache__ and the skill's evals/ and eval.yaml
- runs a run whose findings file is missing once more and reports runs that still fail under missing
- starts each invocation with empty findings directories so earlier runs are never scored again
- rejects a missing skill directory, a duplicate or unnamed arm, an empty split, a non-positive run count, a duplicate or
  path-like fixture id, a missing id or file, a path-like arm name and a fixture path outside the fixtures directory with exit 2
- fills the model and path placeholders of the executor command and rejects a command that cannot pass {prompt} or holds an
  unknown placeholder or an unescaped brace with exit 2
- prints a WARN line on stderr when an executor fails without writing its findings file
- runs task fixtures once per arm, run and fixture in a fresh work copy of the inputs, with the fixture prompt, and scores them
- drops a task run whose answer is still missing after one more attempt and exits 2 when no run is left
- judges rubric items with a separate model and refuses rubric fixtures without a judge command or with a judge model equal
  to the executor model
- copies task inputs with the .txt suffix removed from name.ext.txt files only
- runs once per arm by default, reports its launches, and refuses more executor and judge launches than --max-launches
  (also negative budgets, naming the count; 0 prints only the estimate) or a --judge-repeats below 1 before preparing anything (exit 2); a
  count equal to the budget runs
- spreads the retry room round-robin over the arms and exits 2 when arms finish different run counts
- retries failed executor runs and judgments of all arms only while --max-launches has room (one room shared by
  them), reports the retries it used, and names
  every dropped run and whether it was retried
- refuses a split with more fixtures than --max-fixtures (default MAX_FIXTURES) or a limit below 1 before preparing
  anything (exit 2)
- requires {model} in the executor and judge commands, keeps dotfile names and existing files when stripping .txt from task inputs
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest
from helpers import run_script

SCRIPT = ".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/run_arms.py"

# Stub executor: writes one finding to the path named in the prompt; STUB_FAIL_FIRST=1 fails each run's first call.
STUB = """#!/usr/bin/env bash
prompt="${*: -1}"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
if [[ "${STUB_FAIL_ALWAYS:-}" == 1 || ( -n "${STUB_FAIL_MATCH:-}" && "${out}" == *"${STUB_FAIL_MATCH}" ) ]]; then exit 1; fi
if [[ "${STUB_FAIL_FIRST:-}" == 1 && ! -e "${out}.seen" ]]; then touch "${out}.seen"; exit 1; fi
echo '{"findings":[{"fixture":"a","line":1,"snippet":"var x = 1","summary":"x"}]}' > "${out}"
"""

# Stub task executor: creates made.txt in the work directory named in the prompt and writes the answer file;
# STUB_FAIL_FIRST=1 fails each run's first call.
TASK_STUB = """#!/usr/bin/env bash
prompt="${*: -1}"
dir="$(grep -A1 'Work only inside this directory' <<< "${prompt}" | tail -1)"
out="$(grep -A1 'to this file:' <<< "${prompt}" | tail -1)"
if [[ "${STUB_FAIL_ALWAYS:-}" == 1 ]]; then exit 1; fi
if [[ "${STUB_FAIL_FIRST:-}" == 1 && ! -e "${out}.seen" ]]; then touch "${out}.seen"; exit 1; fi
touch "${dir}/made.txt"
echo "answer for ${dir}" > "${out}"
"""

# Stub judge: passes the rubric item; STUB_JUDGE_BAD_FIRST=1 fails each verdict's first request.
JUDGE_STUB = """#!/usr/bin/env bash
out="$(grep -o 'JSON file to [^ ]*' <<< "$1" | cut -d' ' -f4)"
if [[ "${STUB_JUDGE_BAD_FIRST:-}" == 1 && ! -e "${out}.seen" ]]; then touch "${out}.seen"; exit 1; fi
echo '{"items":[{"id":"t1-R1","pass":true}]}' > "${out}"
"""


def write_exec(path: Path, body: str) -> Path:
    path.write_text(body)
    path.chmod(0o755)
    return path


@pytest.fixture
def w(tmp_path: Path) -> Path:
    (tmp_path / "fix/dev/a").mkdir(parents=True)
    (tmp_path / "fix/holdout/b").mkdir(parents=True)
    (tmp_path / "skill/references").mkdir(parents=True)
    (tmp_path / "fix/dev/a/a.go.txt").write_text("package a\n\nvar x = 1\n")
    (tmp_path / "fix/holdout/b/b.go.txt").write_text("package b\n")
    (tmp_path / "skill/SKILL.md").write_text("# skill\n")
    (tmp_path / "skill/references/r.md").write_text("# ref\n")
    write_fixtures(
        tmp_path,
        [
            {"id": "a", "split": "dev", "kind": "seeded", "file": "dev/a/a.go.txt", "defects": [{"id": "D1", "lines": [[3, 3]]}]},
            {"id": "b", "split": "holdout", "kind": "negative", "file": "holdout/b/b.go.txt", "defects": []},
        ],
    )
    write_exec(tmp_path / "stub.sh", STUB)
    return tmp_path


def write_fixtures(w: Path, fixtures: list[dict]) -> None:
    (w / "fix/fixtures.json").write_text(json.dumps({"fixtures": fixtures}))


def run_raw(w: Path, executor_cmd: str, *args: str, env: dict[str, str] | None = None):
    return run_script(
        SCRIPT,
        "--fixtures",
        str(w / "fix/fixtures.json"),
        "--work",
        str(w / "work"),
        "--executor-cmd",
        executor_cmd,
        *args,
        env=env,
    )


def run_arms(w: Path, *args: str, env: dict[str, str] | None = None):
    return run_raw(w, f"{w}/stub.sh {{prompt}}", *args, env=env)


def summary(result) -> dict:
    return json.loads(result.stdout.splitlines()[-1])


def setup_task(w: Path, rubric: bool = False) -> None:
    """A dev task fixture with one input file and the task executor stub; rubric adds one rubric item."""
    (w / "fix/dev/t1/in").mkdir(parents=True)
    (w / "fix/dev/t1/in/seed.txt").write_text("seed\n")
    fixture = {
        "id": "t1",
        "split": "dev",
        "kind": "task",
        "prompt": "make the file",
        "inputs": "dev/t1/in",
        "assertions": [
            {"id": "t1-A1", "type": "file_exists", "path": "made.txt"},
            {"id": "t1-A2", "type": "file_exists", "path": "seed.txt"},
        ],
    }
    if rubric:
        fixture["rubric"] = [{"id": "t1-R1", "text": "clear"}]
    write_fixtures(w, [fixture])
    write_exec(w / "task_stub.sh", TASK_STUB)


def task_run_arms(w: Path, *args: str, env: dict[str, str] | None = None):
    return run_raw(w, f"{w}/task_stub.sh {{model}} {{prompt}}", *args, env=env)


def test_copies_only_requested_split_and_skill_files(w):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--arm", f"s={w}/skill", "--runs", "1")
    assert r.returncode == 0, r.stderr
    assert (w / "work/fx/a/a.go").is_file()
    assert not (w / "work/fx/b").exists()
    assert (w / "work/skill_s/SKILL.md").is_file()
    assert (w / "work/skill_s/references/r.md").is_file()
    assert not (w / "work/skill_bare").exists()


def test_copies_whole_skill_directory_minus_skill_ignore_pycache_and_eval_tasks(w):
    (w / "skill/evals/tasks").mkdir(parents=True)
    (w / "skill/evals/tasks/t.yaml").write_text("x\n")
    (w / "skill/eval.yaml").write_text("x\n")
    (w / "skill/scripts/__pycache__").mkdir(parents=True)
    (w / "skill/assets").mkdir()
    (w / "skill/scripts/tool.py").write_text("x\n")
    (w / "skill/scripts/__pycache__/tool.pyc").write_text("x\n")
    (w / "skill/assets/t.md").write_text("x\n")
    r = run_arms(w, "--split", "dev", "--arm", f"s={w}/skill", "--runs", "1", "--skill-ignore", "assets")
    assert r.returncode == 0, r.stderr
    assert (w / "work/skill_s/scripts/tool.py").is_file()
    assert not (w / "work/skill_s/scripts/__pycache__").exists()
    assert not (w / "work/skill_s/assets").exists()
    assert not (w / "work/skill_s/evals").exists()
    assert not (w / "work/skill_s/eval.yaml").exists()
    assert (w / "work/skill_s/references/r.md").is_file()


@pytest.mark.parametrize(
    "arms",
    [["bare", "bare"], ["other"], ["s={w}/nope"]],
    ids=["duplicate_arm", "skill_arm_without_directory", "missing_skill_directory"],
)
def test_rejects_bad_arm_definitions(w, arms):
    arm_args = [a for arm in arms for a in ("--arm", arm.format(w=w))]
    assert run_arms(w, "--split", "dev", *arm_args, "--runs", "1").returncode == 2


def test_rejects_duplicate_fixture_id(w):
    fx = {"id": "a", "split": "dev", "file": "dev/a/a.go.txt", "defects": []}
    write_fixtures(w, [fx, dict(fx)])
    assert run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "1").returncode == 2


@pytest.mark.parametrize(
    "fixture",
    [
        {"id": "a", "split": "dev", "file": "../outside.txt", "defects": []},
        {"id": "../a", "split": "dev", "file": "dev/a/a.go.txt", "defects": []},
        {"split": "dev", "file": "dev/a/a.go.txt", "defects": []},
    ],
    ids=["file_outside_fixtures_dir", "path_like_id", "missing_id"],
)
def test_rejects_fixture_escaping_directory_or_lacking_id(w, fixture):
    (w / "outside.txt").write_text("secret\n")
    write_fixtures(w, [fixture])
    assert run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "1").returncode == 2


def test_rejects_non_positive_run_count(w):
    assert run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "0").returncode == 2


@pytest.mark.parametrize("arm", ["={w}/skill", "../x={w}/skill"], ids=["empty_name", "path_like_name"])
def test_rejects_empty_or_path_like_arm_name(w, arm):
    assert run_arms(w, "--split", "dev", "--arm", arm.format(w=w), "--runs", "1").returncode == 2


@pytest.mark.parametrize(
    "suffix",
    ["{prompt} {foo}", '{prompt} {"a":1}', "{prompt} {}", "{{prompt}}"],
    ids=["unknown_placeholder", "literal_brace", "empty_brace", "escaped_prompt"],
)
def test_rejects_bad_executor_template_without_traceback(w, suffix):
    r = run_raw(w, f"{w}/stub.sh {suffix}", "--split", "dev", "--arm", "bare", "--runs", "1")
    assert r.returncode == 2
    assert "Traceback" not in r.stdout + r.stderr


def test_exits_2_when_no_run_produces_findings(w):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "2", env={"STUB_FAIL_ALWAYS": "1"})
    assert r.returncode == 2


def test_exits_2_when_executor_command_has_no_prompt_placeholder(w):
    assert run_raw(w, f"{w}/stub.sh", "--split", "dev", "--arm", "bare", "--runs", "1").returncode == 2


def test_exits_2_when_split_has_no_fixtures(w):
    write_fixtures(w, [])
    assert run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "1").returncode == 2


def test_fills_model_and_path_placeholders(w):
    write_exec(
        w / "echo.sh",
        """#!/usr/bin/env bash
# args: model out_dir skill_dir prompt
printf '%s|%s\\n' "$1" "$3" > "$2/args.txt"
out="$(grep -o 'JSON file to [^ ]*' <<< "$4" | cut -d' ' -f4)"
echo '{"findings":[]}' > "${out}"
""",
    )
    r = run_raw(
        w,
        f"{w}/echo.sh {{model}} {{out_dir}} {{skill_dir}} {{prompt}}",
        "--split",
        "dev",
        "--arm",
        "bare",
        "--arm",
        f"s={w}/skill",
        "--runs",
        "1",
        "--model",
        "m1",
    )
    assert r.returncode == 0, r.stderr
    assert (w / "work/out_s/args.txt").read_text().strip() == f"m1|{w}/work/skill_s"
    assert (w / "work/out_bare/args.txt").read_text().strip() == f"m1|{w}/work/fx"


def test_passes_escaped_literal_brace_to_executor(w):
    write_exec(
        w / "brace.sh",
        """#!/usr/bin/env bash
# args: literal prompt
[[ "$1" == '{"a":1}' ]] || exit 1
out="$(grep -o 'JSON file to [^ ]*' <<< "$2" | cut -d' ' -f4)"
echo '{"findings":[]}' > "${out}"
""",
    )
    r = run_raw(w, f"{w}/brace.sh '{{{{\"a\":1}}}}' {{prompt}}", "--split", "dev", "--arm", "bare", "--runs", "1")
    assert r.returncode == 0, r.stderr
    assert summary(r)["missing"] == {}


def test_reports_still_failing_runs_under_missing_and_scores_the_rest(w):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "2", env={"STUB_FAIL_MATCH": "r2.json"})
    assert r.returncode == 0, r.stderr
    s = summary(r)
    assert s["missing"] == {"bare": 1}
    assert s["arms"]["bare"]["runs"] == 1


def test_retries_failed_run_once(w):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "2", env={"STUB_FAIL_FIRST": "1"})
    assert r.returncode == 0, r.stderr
    s = summary(r)
    assert s["missing"] == {}
    assert s["arms"]["bare"]["runs"] == 2


@pytest.mark.parametrize(
    ("budget", "missing", "runs"), [("3", {"bare": 1}, 1), ("4", {}, 2)], ids=["room_for_one", "room_for_all"]
)
def test_retries_only_as_many_failed_runs_as_the_launch_budget_has_room_for(w, budget, missing, runs):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "2", "--max-launches", budget, env={"STUB_FAIL_FIRST": "1"})
    s = summary(r)
    assert (s["missing"], s["arms"]["bare"]["runs"], s["retries"]) == (missing, runs, int(budget) - 2), r.stderr
    assert ("bare run 2 dropped, not retried: --max-launches left no room" in r.stderr) is bool(missing)


@pytest.mark.parametrize(
    ("budget", "code", "missing"),
    [("6", 0, {"bare": 1, "s": 1}), ("5", 2, None)],
    ids=["room_for_one_retry_per_arm", "room_for_one_arm_only"],
)
def test_spreads_a_tight_retry_room_across_arms_and_refuses_lopsided_run_counts(w, budget, code, missing):
    args = ["--split", "dev", "--arm", "bare", "--arm", f"s={w}/skill", "--runs", "2", "--max-launches", budget]
    r = run_arms(w, *args, env={"STUB_FAIL_FIRST": "1"})  # all 4 first launches fail; the retry room is 2 or 1
    assert r.returncode == code, r.stderr
    if missing:
        assert (summary(r)["missing"], summary(r)["arms"]["s"]["runs"]) == (missing, 1)
    else:
        assert "arms finished different run counts (bare 1, s 0)" in r.stderr


@pytest.mark.parametrize(
    ("count", "limit", "code"), [(3, [], 0), (4, [], 2), (4, ["--max-fixtures", "4"], 0), (1, ["--max-fixtures", "0"], 2)]
)
def test_refuses_more_fixtures_than_max_fixtures_before_preparing_anything(w, count, limit, code) -> None:
    fixtures = [
        {
            "id": f"a{k}",
            "split": "dev",
            "kind": "seeded",
            "file": "dev/a/a.go.txt",
            "defects": [{"id": f"D{k}", "lines": [[3, 3]]}],
        }
        for k in range(count)
    ]
    write_fixtures(w, fixtures)
    r = run_arms(w, "--split", "dev", "--arm", "bare", *limit)
    assert r.returncode == code, r.stderr
    assert ("fixtures, above the limit of" in r.stderr or "--max-fixtures must be at least 1" in r.stderr) is (code == 2)
    assert (w / "work").exists() is (code == 0)


# Stub for a split with seeded and task fixtures: seeded run 1 and task run 2 always fail.
MIXED_STUB = """#!/usr/bin/env bash
prompt="${*: -1}"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
if [[ -n "${out}" ]]; then
    [[ "${out}" == *r1.json ]] && exit 1
    echo '{"findings":[{"fixture":"a","line":3,"summary":"x"}]}' > "${out}"
    exit 0
fi
dir="$(grep -A1 'Work only inside this directory' <<< "${prompt}" | tail -1)"
answer="$(grep -A1 'to this file:' <<< "${prompt}" | tail -1)"
[[ "${dir}" == */r2/* ]] && exit 1
touch "${dir}/made.txt"
echo done > "${answer}"
"""


def test_drops_a_run_on_both_seeded_and_task_fixtures_when_either_side_lost_it(w) -> None:
    setup_task(w)
    write_fixtures(
        w,
        [
            {"id": "a", "split": "dev", "kind": "seeded", "file": "dev/a/a.go.txt", "defects": [{"id": "D1", "lines": [[3, 3]]}]},
            json.loads((w / "fix/fixtures.json").read_text())["fixtures"][0],
        ],
    )
    write_exec(w / "mixed.sh", MIXED_STUB)
    r = run_raw(w, f"{w}/mixed.sh {{model}} {{prompt}}", "--split", "dev", "--arm", "bare", "--runs", "3", "--model", "m")
    assert r.returncode == 0, r.stderr
    assert summary(r)["arms"]["bare"]["runs"] == 1  # r1 lost its findings and r2 its answer, so only r3 is whole
    assert sorted(p.name for p in (w / "work/out_bare").iterdir()) == ["r3.json"]
    assert sorted(p.name for p in (w / "work/task_bare").iterdir() if p.is_dir()) == ["r3"]


def test_runs_every_arm_requested_times_and_scores_each(w):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--arm", f"s={w}/skill", "--runs", "3")
    assert r.returncode == 0, r.stderr
    arms = summary(r)["arms"]
    assert (arms["bare"]["runs"], arms["s"]["runs"], arms["s"]["recall"]) == (3, 3, 1.0)
    assert (w / "work/metrics_bare.json").is_file()
    assert (w / "work/metrics_s.json").is_file()


def test_runs_once_per_arm_by_default_and_reports_its_launches(w):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--arm", f"s={w}/skill")
    assert r.returncode == 0, r.stderr
    assert (summary(r)["arms"]["s"]["runs"], summary(r)["launches"]) == (1, 2)


@pytest.mark.parametrize(
    ("budget", "code"),
    [("-1", 2), ("0", 2), ("5", 2), ("6", 0)],
    ids=["negative", "zero_estimate_only", "over_budget", "equal_to_budget"],
)
def test_refuses_more_launches_than_max_launches_before_preparing_anything(w, budget, code):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--arm", f"s={w}/skill", "--runs", "3", "--max-launches", budget)
    assert r.returncode == code, r.stderr
    refused = code == 2 and budget != "0"
    assert (f"ERROR: this measurement needs 6 executor and judge launches, above the budget of {budget}" in r.stderr) is refused
    assert ("a budget above the count leaves room for retries" in r.stderr) is refused
    assert (r.stderr == "launches: 6 (estimate; --max-launches 0 asked for no run)\n") is (budget == "0")
    assert (w / "work").exists() is (code == 0)


@pytest.mark.parametrize(("repeats", "code"), [("0", 2), ("-1", 2), ("1", 0)])
def test_refuses_judge_repeats_below_one_before_preparing_anything(w, repeats, code):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--judge-repeats", repeats)
    assert r.returncode == code, r.stderr
    assert ("--judge-repeats must be at least 1" in r.stderr) is (code == 2)
    assert (w / "work").exists() is (code == 0)


@pytest.mark.parametrize(("budget", "code"), [("2", 2), ("3", 0)], ids=["no_room_for_a_judge_retry", "room_for_one"])
def test_retries_a_failed_judgment_only_while_the_budget_has_room(w, budget, code):
    setup_task(w, rubric=True)
    write_exec(w / "judge_stub.sh", JUDGE_STUB)
    judge = ["--judge-cmd", f"{w}/judge_stub.sh {{prompt}} {{model}}", "--judge-model", "judge-m", "--judge-repeats", "1"]
    args = ["--split", "dev", "--arm", "bare", "--model", "exec-m", "--max-launches", budget, *judge]
    r = task_run_arms(w, *args, env={"STUB_JUDGE_BAD_FIRST": "1"})
    assert r.returncode == code, r.stderr
    assert ("judgment(s) missing" in r.stderr) is (code == 2)
    assert code == 2 or summary(r)["retries"] == 1


def test_scores_only_current_invocation_runs(w):
    assert run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "3").returncode == 0
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "1")
    assert r.returncode == 0, r.stderr
    assert summary(r)["arms"]["bare"]["runs"] == 1


def test_warns_on_stderr_when_executor_fails_without_findings(w):
    r = run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "2", env={"STUB_FAIL_MATCH": "r2.json"})
    assert r.returncode == 0
    assert "WARN: bare run 2: executor exited 1" in r.stderr


def test_runs_task_fixtures_in_fresh_work_copy_per_arm_and_run(w):
    setup_task(w)
    r = task_run_arms(w, "--split", "dev", "--arm", "bare", "--arm", f"s={w}/skill", "--runs", "2", "--model", "exec-m")
    assert r.returncode == 0, r.stderr
    assert (w / "work/task_bare/r2/t1/made.txt").is_file()
    assert (w / "work/task_s/r1/t1/seed.txt").is_file()
    assert (w / "work/task_s/r1/t1.answer.txt").is_file()
    assert (w / "work/task_s/r1/t1.transcript.txt").exists()
    assert not (w / "fix/dev/t1/in/made.txt").exists()
    m = json.loads((w / "work/metrics_s.json").read_text())
    assert m["runs"] == 2
    assert m["recall"] == 1
    assert m["defect_hits"]["t1-A1"] == 2


def test_drops_task_runs_without_answer_and_exits_2_when_none_left(w):
    setup_task(w)
    r = task_run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "2", "--model", "exec-m", env={"STUB_FAIL_ALWAYS": "1"})
    assert r.returncode == 2
    assert "no run directories" in r.stdout + r.stderr
    assert not (w / "work/task_bare/r1").is_dir()


def test_rubric_requires_judge_command_and_distinct_judge_model(w):
    setup_task(w, rubric=True)
    r = task_run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "1", "--model", "exec-m")
    assert r.returncode == 2
    assert "--judge-cmd" in r.stdout + r.stderr
    r = task_run_arms(
        w,
        "--split",
        "dev",
        "--arm",
        "bare",
        "--runs",
        "1",
        "--model",
        "exec-m",
        "--judge-cmd",
        f"{w}/judge_stub.sh {{prompt}} {{model}}",
        "--judge-model",
        "exec-m",
    )
    assert r.returncode == 2
    assert "differ" in r.stdout + r.stderr


def test_judges_rubric_items_and_reports_judge_model(w):
    setup_task(w, rubric=True)
    write_exec(w / "judge_stub.sh", JUDGE_STUB)
    r = task_run_arms(
        w,
        "--split",
        "dev",
        "--arm",
        "bare",
        "--runs",
        "2",
        "--model",
        "exec-m",
        "--judge-cmd",
        f"{w}/judge_stub.sh {{prompt}} {{model}}",
        "--judge-model",
        "judge-m",
    )
    assert r.returncode == 0, r.stderr
    assert '"judge_model": "judge-m"' in r.stdout + r.stderr
    m = json.loads((w / "work/metrics_bare.json").read_text())
    assert m["rubric_hits"]["t1-R1"] == 2
    assert m["rubric_recall"] == 1


@pytest.mark.parametrize(
    ("arms", "env"),
    [
        (["--arm", "bare"], {"STUB_FAIL_FIRST": "1", "STUB_JUDGE_BAD_FIRST": "1"}),
        (["--arm", "bare", "--arm", "s=SKILL"], {"STUB_JUDGE_BAD_FIRST": "1"}),
    ],
    ids=["executor_retry_takes_the_last_room", "first_arm_judge_retry_takes_the_last_room"],
)
def test_executor_and_judge_retries_of_all_arms_share_one_room(w, arms, env):
    setup_task(w, rubric=True)
    write_exec(w / "judge_stub.sh", JUDGE_STUB)
    arms = [a.replace("SKILL", str(w / "skill")) for a in arms]
    budget = str(len(arms) + 1)  # one task and one judge launch per arm (len(arms) is 2 per arm), plus one retry
    judge = ["--judge-cmd", f"{w}/judge_stub.sh {{prompt}} {{model}}", "--judge-model", "judge-m", "--judge-repeats", "1"]
    r = task_run_arms(w, "--split", "dev", *arms, "--model", "exec-m", "--max-launches", budget, *judge, env=env)
    assert r.returncode == 2
    assert "1 judgment(s) missing" in r.stderr


def test_passes_judge_repeats_to_the_judge(w):
    setup_task(w, rubric=True)
    write_exec(w / "judge_stub.sh", JUDGE_STUB)
    judge = ["--judge-cmd", f"{w}/judge_stub.sh {{prompt}} {{model}}", "--judge-model", "judge-m", "--judge-repeats", "3"]
    r = task_run_arms(w, "--split", "dev", "--arm", "bare", "--model", "exec-m", *judge)
    assert r.returncode == 0, r.stderr
    assert sorted(p.name for p in (w / "work/judge_bare/r1").iterdir()) == ["t1.j1.json", "t1.j2.json", "t1.j3.json"]
    assert (summary(r)["launches"], summary(r)["arms"]["bare"]["judge_repeats"]) == (4, 3)


def test_strips_txt_suffix_from_name_ext_txt_task_inputs_only(w):
    setup_task(w)
    (w / "fix/dev/t1/in/main.go.txt").write_text("pkg\n")
    r = task_run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "1", "--model", "exec-m")
    assert r.returncode == 0, r.stderr
    assert (w / "work/task_bare/r1/t1/main.go").is_file()
    assert not (w / "work/task_bare/r1/t1/main.go.txt").exists()
    assert (w / "work/task_bare/r1/t1/seed.txt").is_file()


def test_requires_model_placeholder_and_compares_models_ignoring_case(w):
    setup_task(w, rubric=True)
    r = run_raw(
        w,
        f"{w}/task_stub.sh {{prompt}}",
        "--split",
        "dev",
        "--arm",
        "bare",
        "--runs",
        "1",
        "--model",
        "exec-m",
        "--judge-cmd",
        f"{w}/judge_stub.sh {{prompt}} {{model}}",
        "--judge-model",
        "judge-m",
    )
    assert r.returncode == 2
    assert "--executor-cmd must pass {model}" in r.stdout + r.stderr
    r = task_run_arms(
        w,
        "--split",
        "dev",
        "--arm",
        "bare",
        "--runs",
        "1",
        "--model",
        "Exec-M",
        "--judge-cmd",
        f"{w}/judge_stub.sh {{prompt}} {{model}}",
        "--judge-model",
        "exec-m",
    )
    assert r.returncode == 2
    assert "differ" in r.stdout + r.stderr


def test_keeps_dotfile_names_and_existing_files_when_stripping_txt(w):
    setup_task(w)
    (w / "fix/dev/t1/in/.env.txt").write_text("a\n")
    (w / "fix/dev/t1/in/a.go.txt").write_text("new\n")
    (w / "fix/dev/t1/in/a.go").write_text("old\n")
    r = task_run_arms(w, "--split", "dev", "--arm", "bare", "--runs", "1", "--model", "exec-m")
    assert r.returncode == 0, r.stderr
    assert (w / "work/task_bare/r1/t1/.env.txt").is_file()
    assert (w / "work/task_bare/r1/t1/a.go").read_text() == "old\n"
