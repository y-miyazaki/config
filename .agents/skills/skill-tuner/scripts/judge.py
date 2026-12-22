#!/usr/bin/env python3
"""Judge rubric items of task-fixture runs with a model that is not the executor's.

  judge.py --fixtures FILE --split dev|holdout --task-runs DIR --out DIR
           --judge-cmd TEMPLATE --judge-model NAME --executor-model NAME
           [--repeats 3] [--parallel 8] [--timeout 900]

For every run directory `r<N>/` under --task-runs and every task fixture that has rubric items, the
judge sees the task prompt, the executor's final answer, the tail of its transcript and the files it left,
never the arm name. It answers each rubric item with pass true or false. The verdict is repeated
--repeats times (default 3); tally.py takes the majority and reports how often the repeats agreed.
Writes `DIR/r<N>/<fixture>.j<K>.json` ({"items": [{"id": ..., "pass": true}]}) and prints one JSON summary line.

The judge model must be named and must differ from the executor model: a model grades its own output
too kindly. TEMPLATE is a command line split like a shell would (no shell is run); tokens may use
{prompt} {model} {work} {out} {out_dir}. The CLI must start a fresh context, read nothing else and write
the verdict JSON to {out}. A verdict file that is missing or malformed is requested once more.

Exit status: 0 success, 2 invalid input or usage.
"""

from __future__ import annotations

import argparse
import json
import shlex
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import tasks as task_fixtures

PLACEHOLDERS = ("prompt", "model", "work", "out", "out_dir")
EXCERPT_CHARS = 12000
LISTED_FILES = 50

PROMPT = (
    "You grade one run of an AI assistant against a rubric. Judge only the evidence below; do not read "
    "anything else. Mark an item pass=true only when the evidence clearly satisfies it, otherwise false.\n\n"
    "TASK GIVEN TO THE ASSISTANT:\n{task}\n\n"
    "FINAL ANSWER OF THE ASSISTANT:\n{answer}\n\n"
    "END OF TRANSCRIPT (tool calls and replies, last {limit} characters):\n{transcript}\n\n"
    "FILES LEFT IN THE ASSISTANT'S WORK COPY:\n{files}\n\n"
    "RUBRIC:\n{rubric}\n\n"
    'Write ONLY a JSON file to {out} with this shape: {{"items":[{{"id":"<rubric id>","pass":true}}]}} '
    "with one entry for every rubric id. Then reply with just: done"
)


class UsageError(Exception):
    """Invalid input or usage (exit 2)."""


def check_template(template: list[str]) -> None:
    probe = {k: f"<{k}>" for k in PLACEHOLDERS}
    try:
        rendered = [t.format_map(probe) for t in template]
    except (KeyError, ValueError, IndexError, AttributeError, TypeError) as exc:
        raise UsageError(
            f"--judge-cmd: unusable placeholder or brace ({exc!r}); known: {', '.join('{' + k + '}' for k in PLACEHOLDERS)}"
        ) from exc
    if not any("<prompt>" in t for t in rendered):
        raise UsageError("--judge-cmd must pass {prompt} to the judge")
    if not any("<model>" in t for t in rendered):
        raise UsageError("--judge-cmd must pass {model}, or the judge/executor model separation cannot be checked")


def tail(text: str) -> str:
    return text[-EXCERPT_CHARS:] if text else "(empty)"


def list_files(workdir: Path) -> str:
    if not workdir.is_dir():
        return "(none)"
    names = sorted(str(p.relative_to(workdir)) for p in workdir.rglob("*") if p.is_file())
    shown = names[:LISTED_FILES] + ([f"... and {len(names) - LISTED_FILES} more"] if len(names) > LISTED_FILES else [])
    return "\n".join(shown) or "(none)"


def valid_verdict(path: Path, ids: list) -> bool:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return False
    items = data.get("items") if isinstance(data, dict) else None
    if not isinstance(items, list):
        return False
    got = {e.get("id"): e.get("pass") for e in items if isinstance(e, dict)}
    return all(isinstance(got.get(i), bool) for i in ids)


def judge_one(args: argparse.Namespace, out_dir: Path, task: dict, fid: str, run: Path, k: int) -> bool:
    out = out_dir / run.name / f"{fid}.j{k}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    ids = [r["id"] for r in task["rubric"]]
    prompt = PROMPT.format(
        task=task["prompt"],
        answer=tail(task_fixtures.read_text(run / f"{fid}.answer.txt")),
        limit=EXCERPT_CHARS,
        transcript=tail(task_fixtures.read_text(run / f"{fid}.transcript.txt")),
        files=list_files(run / fid),
        rubric="\n".join(f"- {r['id']}: {r['text']}" for r in task["rubric"]),
        out=out,
    )
    values = {"prompt": prompt, "model": args.judge_model, "work": str(out_dir), "out": str(out), "out_dir": str(out.parent)}
    cmd = [t.format_map(values) for t in args.judge_cmd]
    for attempt in (1, 2):
        out.unlink(missing_ok=True)
        try:
            res = subprocess.run(
                cmd, cwd=out_dir, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=args.timeout, check=False
            )
            if res.returncode != 0 and not out.is_file():
                print(
                    f"WARN: judge {run.name}/{fid}.j{k} attempt {attempt}: exited {res.returncode}: {res.stderr.strip()[:200]}",
                    file=sys.stderr,
                )
        except (OSError, subprocess.TimeoutExpired) as exc:
            print(f"WARN: judge {run.name}/{fid}.j{k} attempt {attempt}: {exc}", file=sys.stderr)
        if valid_verdict(out, ids):
            return True
    out.unlink(missing_ok=True)
    return False


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--fixtures", required=True)
    ap.add_argument("--split", required=True, choices=["dev", "holdout"])
    ap.add_argument("--task-runs", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--judge-cmd", required=True, type=shlex.split)
    ap.add_argument("--judge-model", required=True)
    ap.add_argument("--executor-model", required=True)
    ap.add_argument("--repeats", type=int, default=3)
    ap.add_argument("--parallel", type=int, default=8)
    ap.add_argument("--timeout", type=int, default=900)
    args = ap.parse_args()
    try:
        if not args.judge_model.strip() or not args.executor_model.strip():
            raise UsageError("--judge-model and --executor-model must be named")
        if args.judge_model.strip().casefold() == args.executor_model.strip().casefold():
            raise UsageError("the judge model must differ from the executor model")
        if args.repeats < 1 or args.parallel < 1 or args.timeout < 1:
            raise UsageError("--repeats, --parallel and --timeout must be positive")
        check_template(args.judge_cmd)
        tasks = {fid: t for fid, t in task_fixtures.parse_tasks(args.fixtures, args.split, set()).items() if t["rubric"]}
        runs = task_fixtures.run_dirs(args.task_runs)
    except (UsageError, task_fixtures.TaskInvalid) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2
    if not tasks:
        print(json.dumps({"judgments": 0, "missing": 0}))
        return 0
    out_dir = Path(args.out).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    jobs = [(fid, run, k) for run in runs for fid in tasks for k in range(1, args.repeats + 1)]
    with ThreadPoolExecutor(max_workers=args.parallel) as pool:
        done = list(pool.map(lambda j: judge_one(args, out_dir, tasks[j[0]], j[0], j[1], j[2]), jobs))
    print(
        json.dumps(
            {"judgments": sum(done), "missing": len(done) - sum(done), "repeats": args.repeats, "judge_model": args.judge_model}
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
