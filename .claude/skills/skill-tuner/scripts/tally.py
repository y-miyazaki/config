#!/usr/bin/env python3
"""Score skill runs against seeded-defect and task fixtures and decide keep/revert.

Scorer for the skill-tuner loop; the skill's references describe when each command runs.

  tally.py score  --fixtures FILE [--findings DIR] [--task-runs DIR] [--judgments DIR]
                  [--split dev|holdout] --out FILE
  tally.py decide --old FILE --new FILE --old-bytes N --new-bytes N
                  --phase dev|holdout --round N --ledger FILE [--max-rounds N] --out FILE
  tally.py verdict --bare FILE --original FILE [--final FILE] [--original-bytes N --final-bytes N]
                   --split dev|holdout --out FILE

Exit status: 0 success, 2 invalid input or usage, 3 integrity violation.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import tasks as task_fixtures

EXIT_OK = 0
EXIT_INVALID = 2
EXIT_INTEGRITY = 3

# Decision thresholds (see the skill-tuner design): a change is kept only on a clear gain.
RECALL_GAIN = 0.05
FP_DELTA = 2
DEFECT_DROP = 2
SHRINK_RATIO = 0.03
DEFAULT_MAX_ROUNDS = 8
# Rubric (model-judged) items move the decision only by this much, because a judge is noisier than a scorer.
RUBRIC_GAIN = 0.10


class InvalidInput(Exception):
    """Input is missing, unreadable or malformed (exit 2)."""


class IntegrityViolation(Exception):
    """A rule that protects the evaluation was broken (exit 3)."""


def load_json(path: str, what: str) -> dict:
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except OSError as exc:
        raise InvalidInput(f"cannot read {what} {path}: {exc.strerror}") from exc
    except json.JSONDecodeError as exc:
        raise InvalidInput(f"{what} {path} is not valid JSON: {exc}") from exc
    if not isinstance(data, dict):
        raise InvalidInput(f"{what} {path} must be a JSON object")
    return data


def parse_fixtures(path: str, split: str | None = None) -> tuple[dict, set, dict, dict]:
    """Return ({defect_id: (fixture, [(lo, hi), ...])}, {negative fixture ids}, {fixture id: line count}, {fixture id: source path}).

    With `split`, only fixtures of that split are kept; a finding for any other fixture is ignored.
    """
    data = load_json(path, "fixtures")
    defects, negatives, lengths, files, seen = {}, set(), {}, {}, set()
    for fx in data.get("fixtures", []):
        if not isinstance(fx, dict) or not isinstance(fx.get("id"), str):
            raise InvalidInput("every fixture must be an object with a string id")
        fid = fx["id"]
        if fid in seen:
            raise InvalidInput(f"duplicate fixture id {fid}")
        seen.add(fid)
        if split is not None and fx.get("split") != split:
            continue
        if fx.get("kind") == "task":
            continue  # scored by tasks.py
        if isinstance(fx.get("file"), str):
            files[fid] = str(Path(path).parent / fx["file"])
        length = fx.get("length")
        if length is not None:
            if not is_int(length) or length < 1:
                raise InvalidInput(f"fixture {fid}: length must be a positive integer")
            lengths[fid] = length
        if fx.get("kind") == "negative" and fx.get("defects"):
            raise InvalidInput(f"fixture {fid}: a negative fixture cannot list defects")
        for d in fx.get("defects", []):
            if not isinstance(d, dict):
                raise InvalidInput(f"fixture {fid}: every defect must be an object")
            did = d.get("id")
            ranges = d.get("lines")
            if not isinstance(did, str) or not isinstance(ranges, list) or not ranges:
                raise InvalidInput(f"fixture {fid}: defect needs id and non-empty lines")
            if did in defects:
                raise InvalidInput(f"duplicate defect id {did}")
            try:
                defects[did] = (fid, [(int(lo), int(hi)) for lo, hi in ranges])
            except (TypeError, ValueError) as exc:
                raise InvalidInput(f"fixture {fid}: bad line range for {did}") from exc
            if any(lo > hi for lo, hi in defects[did][1]):
                raise InvalidInput(f"fixture {fid}: range start after end for {did}")
        if fx.get("kind") == "negative":
            negatives.add(fid)
    return defects, negatives, lengths, files


def in_ranges(finding: dict, fixture: str, ranges: list) -> bool:  # finding is a dict (checked in cmd_score)
    line = finding.get("line")
    return (
        finding.get("fixture") == fixture
        and isinstance(line, int)
        and not isinstance(line, bool)
        and any(lo <= line <= hi for lo, hi in ranges)
    )


def resolve_snippets(findings: list, files: dict, sources: dict) -> int:
    """Replace each finding's line by the line holding its `snippet`; return how many were resolved.

    Executors cite correct code but often miscount lines, so a verbatim snippet is the anchor.
    Among several matching lines the one nearest to the reported line wins.
    """
    resolved = 0
    for f in findings:
        snippet, fid = f.get("snippet"), f.get("fixture")
        if not isinstance(snippet, str) or not snippet.strip() or fid not in files:
            continue
        if fid not in sources:
            try:
                sources[fid] = Path(files[fid]).read_text(encoding="utf-8").replace("\r\n", "\n").split("\n")
            except OSError as exc:
                raise InvalidInput(f"cannot read fixture source {files[fid]}: {exc.strerror}") from exc
        want = snippet.strip()
        numbered = list(enumerate(sources[fid], 1))
        hits = [n for n, text in numbered if text.strip() == want]
        if not hits and len(want) >= 8:  # a short snippet would match unrelated lines
            hits = [n for n, text in numbered if want in text]
            hits = hits if len(hits) == 1 else []
        if not hits:
            continue
        line = f.get("line")
        f["line"] = min(hits, key=lambda n: abs(n - line)) if is_int(line) else hits[0]
        resolved += 1
    return resolved


def score_seeded(args: argparse.Namespace, defects: dict, negatives: set, lengths: dict, files: dict) -> dict:
    if not args.findings:
        raise InvalidInput("--findings is required when the split has seeded-defect fixtures")
    sources: dict = {}
    scope = {fid for fid, _ in defects.values()} | negatives
    run_files = sorted(Path(args.findings).glob("*.json"))
    if not run_files:
        raise InvalidInput(f"no findings files in {args.findings}")
    hits = dict.fromkeys(defects, 0)
    negative_findings = off_target = unanchored = snippet_resolved = total = 0
    for path in run_files:
        findings = load_json(str(path), "findings").get("findings")
        if not isinstance(findings, list):
            raise InvalidInput(f"{path}: 'findings' must be a list")
        if not all(isinstance(f, dict) for f in findings):
            raise InvalidInput(f"{path}: every finding must be an object")
        snippet_resolved += resolve_snippets(findings, files, sources)
        if args.split is not None:
            findings = [f for f in findings if f.get("fixture") in scope]
        total += len(findings)
        for did, (fid, ranges) in defects.items():
            if any(in_ranges(f, fid, ranges) for f in findings):
                hits[did] += 1
        for f in findings:
            line = f.get("fixture") in lengths and f.get("line")
            if f.get("fixture") in negatives:
                negative_findings += 1  # any finding on a negative fixture is a false positive
            elif is_int(line) and line > lengths[f["fixture"]]:
                unanchored += 1  # the line number lies beyond the file, so it names no code
            elif not any(in_ranges(f, fid, rs) for fid, rs in defects.values()):
                off_target += 1
    return {
        "runs": len(run_files),
        "hits": hits,
        "negative_findings": negative_findings,
        "off_target": off_target,
        "unanchored": unanchored,
        "snippet_resolved": snippet_resolved,
        "total_findings": total,
    }


def cmd_score(args: argparse.Namespace) -> None:
    defects, negatives, lengths, files = parse_fixtures(args.fixtures, args.split)
    try:
        tasks = task_fixtures.parse_tasks(args.fixtures, args.split, set(defects))
    except task_fixtures.TaskInvalid as exc:
        raise InvalidInput(str(exc)) from exc
    positives = sum(1 for t in tasks.values() for a in t["assertions"] if not a.get("guard"))
    if not defects and not positives and not any(t["rubric"] for t in tasks.values()):
        raise InvalidInput("fixtures define no defects" + (f" for split {split_name(args)}" if args.split else ""))
    metrics: dict = {}
    hits: dict = {}
    runs = None
    if defects or negatives:
        seeded = score_seeded(args, defects, negatives, lengths, files)
        runs, hits = seeded.pop("runs"), dict(seeded.pop("hits"))
        metrics.update(seeded)
    if tasks:
        if not args.task_runs:
            raise InvalidInput("--task-runs is required when the split has task fixtures")
        try:
            scored = task_fixtures.score_assertions(tasks, args.task_runs)
            if runs is not None and runs != scored["runs"]:
                raise InvalidInput(f"seeded runs ({runs}) and task runs ({scored['runs']}) differ")
            runs = scored["runs"]
            if set(scored["hits"]) & set(hits):
                raise InvalidInput("a task assertion id repeats a defect id")
            hits.update(scored["hits"])
            metrics["negative_findings"] = metrics.get("negative_findings", 0) + scored["negative"]
            metrics.update(task_fixtures.score_rubric(tasks, args.judgments, runs))
        except task_fixtures.TaskInvalid as exc:
            raise InvalidInput(str(exc)) from exc
    recall = round(sum(hits.values()) / (runs * len(hits)), 4) if hits else 0.0
    metrics.update({"runs": runs, "recall": recall, "defect_hits": hits})
    write_text(args.out, json.dumps(metrics, indent=2) + "\n")


def split_name(args: argparse.Namespace) -> str:
    return args.split or "all"


def write_text(path: str, text: str) -> None:
    try:
        Path(path).write_text(text, encoding="utf-8")
    except OSError as exc:
        raise InvalidInput(f"cannot write {path}: {exc.strerror}") from exc


def load_metrics(path: str) -> dict:
    data = load_json(path, "metrics")
    for key in ("runs", "recall", "defect_hits", "negative_findings"):
        if key not in data:
            raise InvalidInput(f"metrics {path} lacks '{key}'")
    hits = data["defect_hits"]
    if not isinstance(hits, dict) or not all(is_int(v) for v in hits.values()) or (not hits and "rubric_hits" not in data):
        raise InvalidInput(f"metrics {path}: defect_hits must be a non-empty object of integers")
    rubric = data.get("rubric_hits")
    if rubric is not None and (not isinstance(rubric, dict) or not rubric or not all(is_int(v) for v in rubric.values())):
        raise InvalidInput(f"metrics {path}: rubric_hits must be a non-empty object of integers")
    if rubric is not None and not isinstance(data.get("rubric_unstable", []), list):
        raise InvalidInput(f"metrics {path}: rubric_unstable must be a list")
    if not is_int(data["runs"]) or not is_int(data["negative_findings"]):
        raise InvalidInput(f"metrics {path}: runs and negative_findings must be integers")
    if data["runs"] <= 0:
        raise InvalidInput(f"metrics {path}: metrics need at least one run")
    if isinstance(data["recall"], bool) or not isinstance(data["recall"], (int, float)):
        raise InvalidInput(f"metrics {path}: recall must be a number")
    return data


def is_int(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def read_ledger(path: str) -> list:
    p = Path(path)
    if not p.exists():
        return []
    try:
        entries = [json.loads(line) for line in p.read_text(encoding="utf-8").splitlines() if line.strip()]
    except (OSError, json.JSONDecodeError) as exc:
        raise InvalidInput(f"ledger {path} is unreadable: {exc}") from exc
    if not all(isinstance(e, dict) for e in entries):
        raise InvalidInput(f"ledger {path} has a line that is not an object")
    return entries


def rubric_delta(old: dict, new: dict) -> float | None:
    """Change of the pass rate over the rubric items both measurements judged stably; None without a rubric."""
    if "rubric_hits" not in old or "rubric_hits" not in new:
        return None
    unstable = set(old.get("rubric_unstable", [])) | set(new.get("rubric_unstable", []))
    stable = [r for r in old["rubric_hits"] if r not in unstable]
    if not stable:
        return 0.0  # every item is unstable: the judge cannot separate a change from noise
    rate = lambda m: sum(m["rubric_hits"][r] for r in stable) / (m["runs"] * len(stable))  # noqa: E731
    return round(rate(new) - rate(old), 4)


def decide(old: dict, new: dict, old_bytes: int, new_bytes: int) -> tuple[str, list]:
    reasons = []
    worst_drop = max((old["defect_hits"][d] - n for d, n in new["defect_hits"].items()), default=0)
    rubric_move = rubric_delta(old, new)
    fp_delta = new["negative_findings"] - old["negative_findings"]
    # Round so a gain of exactly RECALL_GAIN is not lost to float error (0.85 - 0.80 < 0.05).
    recall_delta = round(new["recall"] - old["recall"], 4)
    if worst_drop >= DEFECT_DROP:
        return "revert", [f"a defect lost {worst_drop} detections (limit {DEFECT_DROP - 1})"]
    if fp_delta >= FP_DELTA:
        return "revert", [f"negative findings grew by {fp_delta} (limit {FP_DELTA - 1})"]
    if recall_delta >= RECALL_GAIN:
        return "keep", [f"recall gained {recall_delta:.2f}"]
    if rubric_move is not None and rubric_move <= -RUBRIC_GAIN:
        return "revert", [f"rubric pass rate fell by {-rubric_move:.2f} (limit {RUBRIC_GAIN:.2f})"]
    if rubric_move is not None and rubric_move >= RUBRIC_GAIN and recall_delta >= 0:
        return "keep", [f"rubric pass rate gained {rubric_move:.2f} without losing recall"]
    if -fp_delta >= FP_DELTA and recall_delta >= 0:
        return "keep", [f"negative findings fell by {-fp_delta} without losing recall"]
    reasons.append("no clear gain or loss")
    no_regression = recall_delta >= 0 and worst_drop <= 0 and fp_delta <= 0 and (rubric_move or 0) >= 0
    if old_bytes > 0 and (old_bytes - new_bytes) / old_bytes >= SHRINK_RATIO and no_regression:
        return "keep", reasons + [f"tie; skill is {SHRINK_RATIO:.0%} or more smaller"]
    return "revert", reasons + ["tie and not shorter"]


def check_comparable(old: dict, new: dict) -> None:
    """Refuse two measurements that were not made under the same conditions (exit 3)."""
    if old["runs"] != new["runs"]:
        raise IntegrityViolation(f"old has {old['runs']} runs but new has {new['runs']}; counts are not comparable")
    if set(old["defect_hits"]) != set(new["defect_hits"]):
        raise IntegrityViolation("old and new metrics cover different defect ids")
    if set(old.get("rubric_hits", {})) != set(new.get("rubric_hits", {})):
        raise IntegrityViolation("old and new metrics cover different rubric items")
    for key in ("judge_model", "judge_repeats"):
        if old.get(key) != new.get(key):
            raise IntegrityViolation(
                f"old and new metrics were judged with different {key}: {old.get(key)!r} vs {new.get(key)!r}"
            )


def at_ceiling(m: dict) -> bool:
    """True when an arm leaves no room for a clear gain: no false positives and every measured part near full marks."""
    if m["negative_findings"] != 0:
        return False
    if m["defect_hits"] and round(m["recall"], 4) < round(1 - RECALL_GAIN, 4):
        return False
    return "rubric_hits" not in m or round(m.get("rubric_recall", 0.0), 4) >= round(1 - RUBRIC_GAIN, 4)


def cell(m: dict, key: str) -> str:
    value = m.get(key)
    if value is None:
        return "n/a"
    return f"{value:.2f}" if isinstance(value, float) else str(value)


def cmd_verdict(args: argparse.Namespace) -> None:
    bare, original = load_metrics(args.bare), load_metrics(args.original)
    final = load_metrics(args.final) if args.final else original
    check_comparable(bare, original)
    check_comparable(original, final)
    if at_ceiling(bare):
        value = "inconclusive: fixtures too easy"
    elif decide(bare, original, 0, 0)[0] == "keep":  # bare has no bytes, so the size tie-break never applies
        value = "skill helps"
    else:
        value = "skill does not help"
    improved = args.final and decide(original, final, args.original_bytes, args.final_bytes)[0] == "keep"
    arms = {"bare": bare, "original": original, "final": final}
    columns = [
        ("Runs", "runs"),
        ("Recall", "recall"),
        ("Negative findings", "negative_findings"),
        ("Off-target findings", "off_target"),
        ("Unanchored", "unanchored"),
    ]
    if any("rubric_hits" in m for m in arms.values()):
        columns.append(("Rubric recall", "rubric_recall"))
    lines = [
        "| Arm | " + " | ".join(c for c, _ in columns) + " |",
        "| --- | " + " | ".join("---" for _ in columns) + " |",
    ]
    lines += [f"| {name} | " + " | ".join(cell(m, k) for _, k in columns) + " |" for name, m in arms.items()]
    missed = [
        f"{did}: {name} hit {n}/{m['runs']}"
        for name, m in arms.items()
        for hits in (m["defect_hits"], m.get("rubric_hits", {}))
        for did, n in hits.items()
        if n * 2 < m["runs"]
    ]
    lines += ["", *missed, ""] if missed else [""]
    lines.append(f"**Verdict ({args.split}):** {value}; {'improved' if improved else 'no change'}")
    write_text(args.out, "\n".join(lines) + "\n")


def cmd_decide(args: argparse.Namespace) -> None:
    if args.round < 1 or args.max_rounds < 1:
        raise InvalidInput("--round and --max-rounds must be at least 1")
    old, new = load_metrics(args.old), load_metrics(args.new)
    check_comparable(old, new)
    ledger = read_ledger(args.ledger)
    entry_key = {"phase": args.phase, "round": args.round}
    if args.phase == "holdout" and any(e.get("phase") == "holdout" for e in ledger):
        raise IntegrityViolation("holdout was already used for this ledger")
    if any(e.get("phase") == args.phase and e.get("round") == args.round for e in ledger):
        raise IntegrityViolation(f"round {args.round} of {args.phase} is already recorded")
    if args.phase == "dev" and args.round > args.max_rounds:
        verdict, reasons = "stop", [f"round {args.round} exceeds max {args.max_rounds}"]
    else:
        verdict, reasons = decide(old, new, args.old_bytes, args.new_bytes)
        recent = [e.get("decision") for e in ledger if e.get("phase") == "dev"][-1:]
        if args.phase == "dev" and verdict == "revert" and recent == ["revert"]:
            verdict, reasons = "stop", reasons + ["second revert in a row"]
    result = {"decision": verdict, "reasons": reasons, **entry_key}
    write_text(args.out, json.dumps(result, indent=2) + "\n")
    try:
        with Path(args.ledger).open("a", encoding="utf-8") as fh:
            fh.write(json.dumps({**entry_key, "decision": verdict}) + "\n")
    except OSError as exc:
        Path(args.out).unlink(missing_ok=True)  # an unrecorded decision must not stay on disk
        raise InvalidInput(f"cannot append to ledger {args.ledger}: {exc.strerror}") from exc


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    score = sub.add_parser("score", help="compute metrics from findings files")
    score.add_argument("--fixtures", required=True)
    score.add_argument("--findings", help="directory of run JSON files (seeded-defect fixtures)")
    score.add_argument("--task-runs", help="directory of r<N>/ run directories (task fixtures)")
    score.add_argument("--judgments", help="directory of r<N>/<fixture>.j<K>.json judge verdicts (rubric items)")
    score.add_argument("--split", choices=("dev", "holdout"), help="score only fixtures of this split")
    score.add_argument("--out", required=True)
    dec = sub.add_parser("decide", help="decide keep/revert/stop from two metrics files")
    dec.add_argument("--old", required=True)
    dec.add_argument("--new", required=True)
    dec.add_argument("--old-bytes", type=int, required=True)
    dec.add_argument("--new-bytes", type=int, required=True)
    dec.add_argument("--phase", choices=("dev", "holdout"), required=True)
    dec.add_argument("--round", type=int, required=True)
    dec.add_argument("--ledger", required=True)
    dec.add_argument("--max-rounds", type=int, default=DEFAULT_MAX_ROUNDS)
    dec.add_argument("--out", required=True)
    ver = sub.add_parser("verdict", help="compare bare, original and final metrics and label the result")
    ver.add_argument("--bare", required=True)
    ver.add_argument("--original", required=True)
    ver.add_argument("--final", help="the changed skill's metrics; omitted means unchanged")
    ver.add_argument("--original-bytes", type=int, default=0)
    ver.add_argument("--final-bytes", type=int, default=0)
    ver.add_argument("--split", choices=("dev", "holdout"), required=True)
    ver.add_argument("--out", required=True)
    return parser


def main(argv: list[str] | None = None) -> int:
    try:
        args = build_parser().parse_args(argv)
    except SystemExit as exc:
        return EXIT_OK if exc.code == 0 else EXIT_INVALID
    try:
        {"score": cmd_score, "decide": cmd_decide, "verdict": cmd_verdict}[args.command](args)
    except InvalidInput as exc:
        print(f"error: {exc}", file=sys.stderr)
        return EXIT_INVALID
    except IntegrityViolation as exc:
        print(f"integrity violation: {exc}", file=sys.stderr)
        return EXIT_INTEGRITY
    return EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
