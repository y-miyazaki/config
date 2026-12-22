#!/usr/bin/env python3
"""Mechanical part of the skill-tuner loop: snapshots, rounds, restore and the holdout finish.

  loop_state.py init     --target SKILL_DIR --state DIR
  loop_state.py baseline --state DIR RUN_OPTIONS
  loop_state.py round    --state DIR RUN_OPTIONS [--max-rounds N]
  loop_state.py finish   --state DIR RUN_OPTIONS
  loop_state.py report   --state DIR

RUN_OPTIONS: --fixtures FILE --executor-cmd TEMPLATE [--model NAME] [--runs N] [--parallel N] [--timeout S]
[--judge-cmd TEMPLATE --judge-model NAME [--judge-repeats N]] (passed to run_arms.py; the judge options
are required when the fixtures have rubric items, and the judge model must differ from --model). The agent edits only `DIR/trial/` between rounds; `DIR/snapshot/` is the
original and `DIR/kept/` the last kept state. `round` measures `trial` on the dev split, calls
`tally.py decide` against the kept metrics, then keeps the trial or restores it from `kept/`.
`finish` measures `snapshot` against `kept` once on the holdout split and copies `kept/` into the
target recorded by `init` only when that decision is `keep`. `baseline` and `finish` also measure the `bare` arm
(no skill), which only labels the result and never moves keep/revert; `finish` writes `DIR/verdict_holdout.md` and
`report` writes `DIR/verdict_dev.md` (bare / original / final table and verdict line from `tally.py verdict`,
no executor runs). A run that fails twice makes a command exit 2 before any decision is recorded. `--runs` must be the same in every command. Each command prints one JSON line.

Exit status: 0 success, 2 invalid input or a failed step, 3 integrity violation (from tally.py).
"""

from __future__ import annotations

import argparse
import filecmp
import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).parent
# Only these are edited and written back to the target; the rest of the skill directory is measured as it is.
SKILL_FILES = ("SKILL.md", "references")
DEFAULT_SKILL_IGNORE = ("__pycache__", "*.pyc")


class Fail(Exception):
    def __init__(self, message: str, code: int = 2) -> None:
        super().__init__(message)
        self.code = code


def copy_skill(src: Path, dst: Path, ignore: tuple[str, ...] = ()) -> None:
    """Replace dst with the whole skill directory src, minus DEFAULT_SKILL_IGNORE and ignore patterns."""
    try:
        shutil.rmtree(dst, ignore_errors=True)
        shutil.copytree(src, dst, ignore=shutil.ignore_patterns(*DEFAULT_SKILL_IGNORE, *ignore))
    except (OSError, shutil.Error) as exc:
        raise Fail(f"cannot copy {src} to {dst}: {exc}") from exc


def state_ignore(state: Path) -> tuple[str, ...]:
    """Ignore patterns recorded by init (one per line)."""
    path = state / "skill_ignore.txt"
    return tuple(path.read_text(encoding="utf-8").splitlines()) if path.is_file() else ()


def files(skill: Path, editable: bool) -> set[Path]:
    """Relative file paths of a skill copy: the editable ones (SKILL.md, references/) or all the others."""
    return {
        f.relative_to(skill)
        for f in skill.rglob("*")
        if f.is_file() and (f.relative_to(skill).parts[0] in SKILL_FILES) == editable
    }


def check_untouched(skill: Path, snapshot: Path) -> None:
    """Fail when a copy differs from the snapshot outside SKILL.md and references/ (that part is measured but never written back)."""
    others = files(skill, False)
    if others != files(snapshot, False) or any(not filecmp.cmp(skill / f, snapshot / f, shallow=False) for f in others):
        raise Fail(f"{skill} differs from the snapshot outside SKILL.md and references/; only those are edited and written back")


def size(skill: Path) -> int:
    return sum(
        f.stat().st_size
        for n in SKILL_FILES
        for f in ([skill / n] if (skill / n).is_file() else (skill / n).rglob("*"))
        if f.is_file()
    )


def run(cmd: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=True, text=True, check=False)


def measure(state: Path, name: str, skill: Path | None, split: str, opts: argparse.Namespace) -> Path:
    """Run one arm with run_arms.py and return its metrics file; skill None runs the bare arm (no skill)."""
    cmd = [
        sys.executable,
        str(HERE / "run_arms.py"),
        "--fixtures",
        opts.fixtures,
        "--split",
        split,
        "--work",
        str(state / "work"),
        "--arm",
        name if skill is None else f"{name}={skill}",
        "--executor-cmd",
        opts.executor_cmd,
        "--model",
        opts.model,
        "--runs",
        str(opts.runs),
        "--parallel",
        str(opts.parallel),
        "--timeout",
        str(opts.timeout),
    ]
    if opts.judge_cmd:
        cmd += ["--judge-cmd", opts.judge_cmd, "--judge-model", opts.judge_model, "--judge-repeats", str(opts.judge_repeats)]
    res = run(cmd)
    if res.returncode != 0:
        raise Fail(f"measuring {name} failed: {res.stderr.strip()[-400:]}")
    metrics = state / "work" / f"metrics_{name}.json"
    try:
        runs = json.loads(metrics.read_text(encoding="utf-8")).get("runs")
        shutil.copy(metrics, state / f"metrics_{name}_{split}.json")
    except (OSError, ValueError) as exc:
        raise Fail(f"run_arms wrote no usable metrics for {name}: {exc}") from exc
    if runs != opts.runs:
        raise Fail(f"{name}: {runs} of {opts.runs} runs finished (an executor run failed twice); re-run the command")
    return state / f"metrics_{name}_{split}.json"


def decide(state: Path, old: Path, new: Path, old_bytes: int, new_bytes: int, phase: str, rnd: int, max_rounds: int) -> dict:
    out = state / f"decision_{phase}_{rnd}.json"
    res = run(
        [
            sys.executable,
            str(HERE / "tally.py"),
            "decide",
            "--old",
            str(old),
            "--new",
            str(new),
            "--old-bytes",
            str(old_bytes),
            "--new-bytes",
            str(new_bytes),
            "--phase",
            phase,
            "--round",
            str(rnd),
            "--ledger",
            str(state / "ledger.jsonl"),
            "--out",
            str(out),
        ]
        + (["--max-rounds", str(max_rounds)] if max_rounds else [])
    )
    if res.returncode != 0:
        raise Fail(f"decide failed: {res.stderr.strip()}", res.returncode)
    return json.loads(out.read_text(encoding="utf-8"))


def verdict(state: Path, split: str, final: Path) -> dict:
    """Write state/verdict_<split>.md with tally.py verdict (bare / original / final) and return its path and last line."""
    out = state / f"verdict_{split}.md"
    original = state / ("metrics_original_dev.json" if split == "dev" else "metrics_original_holdout.json")
    res = run(
        [
            sys.executable,
            str(HERE / "tally.py"),
            "verdict",
            "--bare",
            str(state / f"metrics_bare_{split}.json"),
            "--original",
            str(original),
            "--final",
            str(final),
            "--original-bytes",
            str(size(state / "snapshot")),
            "--final-bytes",
            str(size(state / "kept")),
            "--split",
            split,
            "--out",
            str(out),
        ]
    )
    if res.returncode != 0:
        raise Fail(f"verdict failed: {res.stderr.strip()}", res.returncode)
    return {"verdict": str(out), "line": out.read_text(encoding="utf-8").splitlines()[-1]}


def ledger_entries(state: Path) -> list:
    ledger = state / "ledger.jsonl"
    if not ledger.is_file():
        return []
    try:
        return [json.loads(line) for line in ledger.read_text(encoding="utf-8").splitlines() if line.strip()]
    except (OSError, ValueError) as exc:
        raise Fail(f"ledger {ledger} is unreadable: {exc}") from exc


def need_state(state: Path) -> None:
    if not all((state / d).is_dir() for d in ("snapshot", "kept", "trial")) or not (state / "target.txt").is_file():
        raise Fail(f"{state} is not an initialised state directory (run init first)")


def cmd_init(args: argparse.Namespace) -> dict:
    target, state = Path(args.target).resolve(), Path(args.state).resolve()
    if not (target / "SKILL.md").is_file():
        raise Fail(f"{target}/SKILL.md not found")
    if state.is_relative_to(target):
        raise Fail("--state must not be inside --target")
    if state.exists() and any(state.iterdir()):
        raise Fail(f"{state} already exists and is not empty")
    state.mkdir(parents=True, exist_ok=True)
    (state / "target.txt").write_text(str(target), encoding="utf-8")
    ignore = tuple(args.skill_ignore)
    (state / "skill_ignore.txt").write_text("\n".join(ignore), encoding="utf-8")
    for name in ("snapshot", "kept", "trial"):
        copy_skill(target, state / name, ignore)
    return {"state": str(state), "bytes": size(state / "snapshot")}


def cmd_baseline(args: argparse.Namespace) -> dict:
    state = Path(args.state)
    need_state(state)
    measure(state, "bare", None, "dev", args)
    metrics = measure(state, "kept", state / "kept", "dev", args)
    original = state / "metrics_original_dev.json"
    if not original.is_file():  # round overwrites the kept metrics on keep; a later baseline measures the kept skill
        shutil.copy(metrics, original)
    return {"metrics": str(metrics), "bytes": size(state / "kept")}


def cmd_report(args: argparse.Namespace) -> dict:
    state = Path(args.state)
    need_state(state)
    if not all((state / f"metrics_{n}_dev.json").is_file() for n in ("bare", "original", "kept")):
        raise Fail("no baseline metrics; run baseline first")
    return verdict(state, "dev", state / "metrics_kept_dev.json")


def cmd_round(args: argparse.Namespace) -> dict:
    state = Path(args.state)
    need_state(state)
    old = state / "metrics_kept_dev.json"
    if not old.is_file():
        raise Fail("no baseline metrics; run baseline first")
    dev = [e for e in ledger_entries(state) if e.get("phase") == "dev"]
    if dev and dev[-1].get("decision") == "stop":
        raise Fail("the loop already stopped; run finish", 2)
    rnd = len(dev) + 1
    check_untouched(state / "trial", state / "snapshot")
    new = measure(state, "trial", state / "trial", "dev", args)
    decision = decide(state, old, new, size(state / "kept"), size(state / "trial"), "dev", rnd, args.max_rounds)
    if decision["decision"] == "keep":
        copy_skill(state / "trial", state / "kept", state_ignore(state))
        shutil.copy(new, old)
    else:
        copy_skill(state / "kept", state / "trial", state_ignore(state))
    return {"round": rnd, **decision}


def cmd_finish(args: argparse.Namespace) -> dict:
    state = Path(args.state)
    need_state(state)
    if any(e.get("phase") == "holdout" for e in ledger_entries(state)):
        raise Fail("holdout was already used for this state", 3)
    target = Path((state / "target.txt").read_text(encoding="utf-8"))
    if not (target / "SKILL.md").is_file():
        raise Fail(f"recorded target {target} has no SKILL.md")
    check_untouched(state / "kept", state / "snapshot")
    measure(state, "bare", None, "holdout", args)
    original = measure(state, "original", state / "snapshot", "holdout", args)
    final = measure(state, "final", state / "kept", "holdout", args)
    labels = verdict(state, "holdout", final)  # before decide: a failure here must not use up the holdout
    decision = decide(state, original, final, size(state / "snapshot"), size(state / "kept"), "holdout", 1, 0)
    decision.update(labels)
    applied = decision["decision"] == "keep"
    if applied:
        try:
            for rel in files(state / "snapshot", True) - files(state / "kept", True):
                (target / rel).unlink(missing_ok=True)
            for name in SKILL_FILES:
                src = state / "kept" / name
                if src.is_dir():
                    shutil.copytree(src, target / name, dirs_exist_ok=True)
                elif src.is_file():
                    shutil.copy(src, target / name)
        except (OSError, shutil.Error) as exc:
            raise Fail(f"holdout decision recorded but writing {target} failed ({exc}); restore it from {state}/kept") from exc
    return {**decision, "applied": applied}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    def add(name: str, run_opts: bool, target: bool = False, rounds: bool = False) -> argparse.ArgumentParser:
        p = sub.add_parser(name)
        p.add_argument("--state", required=True)
        if target:
            p.add_argument("--target", required=True)
            p.add_argument(
                "--skill-ignore",
                action="append",
                default=[],
                metavar="PATTERN",
                help="file or directory name pattern (fnmatch, any depth) left out of the skill copies, e.g. scripts or *.png",
            )
        if run_opts:
            p.add_argument("--fixtures", required=True)
            p.add_argument("--executor-cmd", required=True)
            p.add_argument("--model", default="")
            p.add_argument("--runs", type=int, default=5)
            p.add_argument("--parallel", type=int, default=8)
            p.add_argument("--timeout", type=int, default=900)
            p.add_argument("--judge-cmd", default="")
            p.add_argument("--judge-model", default="")
            p.add_argument("--judge-repeats", type=int, default=3)
        if rounds:
            p.add_argument("--max-rounds", type=int, default=0, help="0 keeps the tally.py default")
        return p

    add("init", False, target=True)
    add("baseline", True)
    add("round", True, rounds=True)
    add("finish", True)
    add("report", False)
    args = ap.parse_args()
    try:
        result = {"init": cmd_init, "baseline": cmd_baseline, "round": cmd_round, "finish": cmd_finish, "report": cmd_report}[
            args.cmd
        ](args)
    except Fail as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return exc.code
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    sys.exit(main())
