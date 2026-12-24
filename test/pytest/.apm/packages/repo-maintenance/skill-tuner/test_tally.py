"""Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py

- score counts per-defect hits, negative-fixture findings and off-target findings, and writes them per run with the
  owning fixture of each item and the item and guard counts of the split
- score counts each `guards` entry of a seeded or negative fixture as one guard (a negative fixture without `guards`
  as one); a finding inside a guard's lines, or anywhere in a negative fixture, is a negative finding; it rejects a
  duplicate guard id, a range outside 1..length or after its end, and a guard overlapping a defect with exit 2
- score requires --split and limits scoring to one split and reports lines beyond a fixture's length as unanchored; it rejects missing
  input, malformed JSON, bad findings and inconsistent fixtures with exit 2
- decide moves on an effect that reaches its minimum, checking losses first: reverts an item that lost LOSS_SHARE of
  its hits (any hit on one run), more negative findings, a lower fixture score or a rubric drop; keeps a fixture score
  gain (each fixture weighs the same), a rubric gain without score loss or fewer negative findings; a tie keeps a skill
  3% or more smaller and reverts otherwise
- decide labels a one-run decision low confidence; with more runs a permutation test over whole runs labels it by p
  but never changes it
- decide stops after two reverts or past max rounds, refuses a second holdout use, a repeated round and the same file
  as old and new with exit 3, and incomparable metrics (runs, ids, item counts, fixtures, rubric items, judge settings)
  with exit 2
- decide and verdict exit 2 on metrics without valid per-run rows or item counts, below the minimum items per split or
  above --max-fixtures (default MAX_FIXTURES) fixtures, and on a --max-fixtures below 1
- p-values above the exact relabeling limit come from a fixed-seed sample, so a label is reproducible
- a simulation of an unchanged skill measured once (item rates 0.5-0.95) keeps it rarely
- launches counts executor and judge launches and refuses judge repeats below 1; check_launches refuses only a count
  above the budget and says that a larger budget leaves room for retries
- decide never keeps a fixture score that slipped below the minimums through a rubric gain or fewer negative findings
- verdict writes a bare / original / final table (the deciding fixture score beside the pooled recall) and one verdict line: fixtures too easy when bare is at the ceiling
  (recall ignored for rubric-only metrics), skill helps or does not help from decide(bare, original), improved or no
  change from decide(original, final), and the low-confidence label; it adds the fixture score change per compared
  pair (with its interval and p over more runs) and names fixtures every arm always hits or no arm ever hits; it
  refuses incomparable metrics with exit 2 and never writes a ledger
"""

from __future__ import annotations

import json
import math
import random
from pathlib import Path

import pytest
from helpers import load_module, run_script

TALLY = ".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py"

DEFAULT_FIXTURES = {
    "fixtures": [
        {"id": "f1", "split": "dev", "kind": "seeded", "defects": [{"id": "D1", "lines": [[10, 12]]}]},
        {"id": "f2", "split": "dev", "kind": "seeded", "defects": [{"id": "D2", "lines": [[5, 6], [20, 22]]}]},
        {"id": "f3", "split": "dev", "kind": "negative", "defects": []},
    ]
}


@pytest.fixture
def w(tmp_path: Path) -> Path:
    (tmp_path / "findings").mkdir()
    write_json(tmp_path / "fixtures.json", DEFAULT_FIXTURES)
    return tmp_path


def write_json(path: Path, data) -> None:
    path.write_text(json.dumps(data) + "\n")


def bits(k: int, runs: int = 5) -> list[int]:
    """k hits in the first runs of `runs`."""
    return [1] * k + [0] * (runs - k)


def build(
    hits: dict[str, list[int]],
    negatives: list[int] | None = None,
    rubric: dict[str, list[int]] | None = None,
    unstable: tuple = (),
    counts: tuple[int, ...] = (20, 10, 3),
    split: str | None = "dev",
    **extra,
) -> dict:
    """A metrics object as `score` writes it, from per-run 0/1 hits; counts derive from the rows, and each defect is
    its own fixture unless `fixture_of` is given."""
    runs = len(next(iter({**hits, **(rubric or {})}.values())))
    extra.setdefault("fixture_of", {d: d for d in hits})
    negatives = negatives if negatives is not None else [0] * runs
    data = {
        "runs": runs,
        "recall": round(sum(map(sum, hits.values())) / (runs * len(hits)), 4) if hits else 0.0,
        "defect_hits": {k: sum(v) for k, v in hits.items()},
        "run_hits": hits,
        "negative_findings": sum(negatives),
        "run_negatives": negatives,
        "item_counts": dict(zip(("items", "guards", "fixtures"), (*counts, 3)[:3], strict=True)),
        "split": split,
        **extra,
    }
    if rubric is not None:
        data.update(rubric_hits={k: sum(v) for k, v in rubric.items()}, rubric_run_hits=rubric, rubric_unstable=list(unstable))
    return data


def metrics(path: Path, d1: int, d2: int, negatives: list[int] | None = None, **kw) -> None:
    """Two defects over five runs, hits in the first runs."""
    write_json(path, build({"D1": bits(d1), "D2": bits(d2)}, negatives, **kw))


def decide(w: Path, old_bytes: int = 1000, new_bytes: int = 1000, phase: str = "dev", rnd: int = 1, *extra: str):
    return run_script(
        TALLY,
        "decide",
        "--old",
        str(w / "old.json"),
        "--new",
        str(w / "new.json"),
        "--old-bytes",
        str(old_bytes),
        "--new-bytes",
        str(new_bytes),
        "--phase",
        phase,
        "--round",
        str(rnd),
        *extra,
        "--ledger",
        str(w / "ledger.jsonl"),
        "--out",
        str(w / "decision.json"),
    )


def verdict(w: Path) -> str:
    return json.loads((w / "decision.json").read_text())["decision"]


def score(w: Path, *extra: str, fixtures: str = "fixtures.json", out: str = "m.json"):
    return run_script(
        TALLY,
        "score",
        "--split",
        "dev",
        *extra,
        "--fixtures",
        str(w / fixtures),
        "--findings",
        str(w / "findings"),
        "--out",
        str(w / out),
    )


def findings(w: Path, data, name: str = "r1.json") -> None:
    write_json(w / "findings" / name, {"findings": data})


def scored(w: Path, *extra: str) -> dict:
    result = score(w, *extra)
    assert result.returncode == 0, result.stderr
    return json.loads((w / "m.json").read_text())


# --- decide (CLI: ledger, exit status) ---


def decision(w: Path) -> dict:
    return json.loads((w / "decision.json").read_text())


def ledger(w: Path) -> list[dict]:
    return [json.loads(line) for line in (w / "ledger.jsonl").read_text().splitlines()]


def test_decide_keeps_a_clear_gain_and_records_it_with_its_confidence(w):
    metrics(w / "old.json", 0, 0)
    metrics(w / "new.json", 5, 5)
    assert decide(w).returncode == 0
    assert (decision(w)["decision"], decision(w)["confidence"]) == ("keep", None)
    assert ledger(w) == [{"phase": "dev", "round": 1, "decision": "keep"}]


def test_decide_on_one_run_labels_the_decision_low_confidence(w):
    write_json(w / "old.json", build({"D1": [0], "D2": [0]}))
    write_json(w / "new.json", build({"D1": [1], "D2": [1]}))
    assert decide(w).returncode == 0, decide(w).stderr
    assert (decision(w)["decision"], decision(w)["confidence"]) == ("keep", tally.LOW_CONFIDENCE)


def test_decide_refuses_the_same_metrics_file_as_old_and_new(w):
    metrics(w / "old.json", 0, 0)
    result = run_script(
        TALLY,
        "decide",
        "--old",
        str(w / "old.json"),
        "--new",
        str(w / "old.json"),
        "--old-bytes",
        "1",
        "--new-bytes",
        "1",
        "--phase",
        "dev",
        "--round",
        "1",
        "--ledger",
        str(w / "ledger.jsonl"),
        "--out",
        str(w / "decision.json"),
    )
    assert result.returncode == 3
    assert not (w / "ledger.jsonl").exists()


def test_decide_accepts_the_last_allowed_round(w):
    metrics(w / "old.json", 0, 0)
    metrics(w / "new.json", 5, 5)
    decide(w, 1, 1, "dev", 8, "--max-rounds", "8")
    assert decision(w)["decision"] == "keep"


def test_decide_stops_past_the_maximum_number_of_rounds(w):
    metrics(w / "old.json", 0, 0)
    metrics(w / "new.json", 5, 5)
    assert decide(w, 1, 1, "dev", 9, "--max-rounds", "8").returncode == 0
    assert decision(w)["decision"] == "stop"


def test_decide_ignores_the_round_limit_for_the_holdout_phase(w):
    metrics(w / "old.json", 0, 0, split="holdout")
    metrics(w / "new.json", 5, 5, split="holdout")
    assert decide(w, 1, 1, "holdout", 9, "--max-rounds", "8").returncode == 0
    assert decision(w)["decision"] == "keep"


def test_decide_stops_on_the_second_revert_in_a_row(w):
    metrics(w / "old.json", 2, 2)
    metrics(w / "new.json", 2, 2)
    decide(w, 1000, 1000, "dev", 1)
    assert decision(w)["decision"] == "revert"
    decide(w, 1000, 1000, "dev", 2)
    assert decision(w)["decision"] == "stop"


def test_decide_does_not_write_the_ledger_when_it_fails(w):
    metrics(w / "old.json", 4, 4)
    write_json(w / "new.json", {"runs": 5})
    assert decide(w).returncode == 2
    assert not (w / "ledger.jsonl").exists()


def test_decide_exits_2_for_round_zero(w):
    metrics(w / "old.json", 0, 0)
    metrics(w / "new.json", 5, 5)
    assert decide(w, 1000, 1000, "dev", 0).returncode == 2


def test_decide_exits_2_when_a_ledger_line_is_not_an_object_and_writes_no_decision(w):
    metrics(w / "old.json", 0, 0)
    metrics(w / "new.json", 5, 5)
    (w / "ledger.jsonl").write_text('"x"\n')
    assert decide(w).returncode == 2
    assert not (w / "decision.json").exists()


FULL = {"D1": bits(5), "D2": bits(5)}


@pytest.mark.parametrize(
    "new",
    [
        {"runs": 5},
        {"runs": 5, "recall": 0.9, "defect_hits": {}, "negative_findings": 0},
        {**build(FULL), "recall": "high"},
        {k: v for k, v in build(FULL).items() if k != "run_hits"},
        {**build(FULL), "defect_hits": {"D1": 4, "D2": 5}},
        {**build(FULL), "run_hits": {"D1": [1, 1, 1, 1, 2], "D2": bits(5)}},
        {**build(FULL), "run_hits": {"D1": bits(4, 4), "D2": bits(5)}},
        {**build(FULL), "run_negatives": [1, 0, 0, 0, 0]},
        {k: v for k, v in build(FULL).items() if k != "item_counts"},
        {**build(FULL), "item_counts": {"seeded": 5, "negative": 2}},
        {**build(FULL), "fixture_of": ["D1"]},
        {k: v for k, v in build(FULL).items() if k != "fixture_of"},
        build(FULL, fixture_of={"D1": "f1"}),
    ],
    ids=[
        "required_keys_missing",
        "empty_defect_hits",
        "non_numeric_recall",
        "no_per_run_hits",
        "per_run_hits_do_not_add_up",
        "per_run_hit_not_0_or_1",
        "per_run_hits_wrong_length",
        "run_negatives_do_not_add_up",
        "no_item_counts",
        "item_counts_with_other_keys",
        "fixture_of_not_an_object",
        "no_fixture_of",
        "fixture_of_misses_an_item",
    ],
)
def test_decide_exits_2_on_metrics_it_cannot_decide_on(w, new):
    metrics(w / "old.json", 0, 0)
    write_json(w / "new.json", new)
    result = decide(w)
    assert result.returncode == 2
    assert "Traceback" not in result.stderr
    assert not (w / "ledger.jsonl").exists()


@pytest.mark.parametrize(
    ("phase", "counts", "code"),
    [
        ("dev", (20, 10), 0),
        ("dev", (19, 10), 2),
        ("dev", (20, 9), 2),
        ("holdout", (12, 6), 0),
        ("holdout", (11, 6), 2),
        ("holdout", (12, 5), 2),
    ],
    ids=[
        "dev_minimum",
        "dev_one_item_short",
        "dev_one_guard_short",
        "holdout_minimum",
        "holdout_one_item_short",
        "holdout_one_guard_short",
    ],
)
def test_decide_refuses_a_split_below_the_minimum_items(w, phase, counts, code):
    assert tally.MIN_ITEMS == {"dev": {"items": 20, "guards": 10}, "holdout": {"items": 12, "guards": 6}}
    metrics(w / "old.json", 0, 0, counts=counts, split=phase)
    metrics(w / "new.json", 5, 5, counts=counts, split=phase)
    result = decide(w, 1000, 1000, phase, 1)
    assert result.returncode == code, result.stderr
    assert ("add items to the fixtures" in result.stderr) is (code == 2)
    assert (w / "ledger.jsonl").exists() is (code == 0)


@pytest.mark.parametrize(("split", "phase"), [(None, "dev"), ("holdout", "dev"), ("dev", "holdout")])
def test_decide_refuses_metrics_scored_for_another_split_or_without_one(w, split, phase):
    metrics(w / "old.json", 0, 0, split=split)
    metrics(w / "new.json", 5, 5, split=split)
    result = decide(w, 1000, 1000, phase, 1)
    assert result.returncode == 2
    assert "score with --split" in result.stderr


@pytest.mark.parametrize(
    "new",
    [
        build({"D1": bits(3, 3), "D2": bits(3, 3)}),
        build({"D1": bits(5), "D9": bits(5)}),
        build(FULL, counts=(21, 10)),
        build(FULL, rubric={"R1": bits(3)}),
        build(FULL, fixture_of={"D1": "f1", "D2": "f2"}),
    ],
    ids=["run_counts", "defect_ids", "item_counts", "rubric_items", "fixture_of"],
)
def test_decide_exits_2_on_measurements_that_are_not_comparable(w, new):
    metrics(w / "old.json", 0, 0)
    write_json(w / "new.json", new)
    assert decide(w).returncode == 2
    assert not (w / "ledger.jsonl").exists()


@pytest.mark.parametrize(("model", "repeats"), [("b", 3), ("a", 5)], ids=["judge_model", "judge_repeats"])
def test_decide_refuses_metrics_judged_with_different_judge_settings_with_exit_2(w, model, repeats):
    write_json(w / "old.json", build({}, rubric={"R1": bits(1)}, judge_model="a", judge_repeats=3))
    write_json(w / "new.json", build({}, rubric={"R1": bits(4)}, judge_model=model, judge_repeats=repeats))
    assert decide(w).returncode == 2


def test_decide_refuses_a_second_holdout_evaluation_with_exit_3(w):
    metrics(w / "old.json", 0, 0, split="holdout")
    metrics(w / "new.json", 5, 5, split="holdout")
    assert decide(w, 1000, 1000, "holdout", 1).returncode == 0
    assert decide(w, 1000, 1000, "holdout", 2).returncode == 3


def test_decide_refuses_to_record_the_same_round_twice_with_exit_3(w):
    metrics(w / "old.json", 0, 0)
    metrics(w / "new.json", 5, 5)
    assert decide(w, 1000, 1000, "dev", 1).returncode == 0
    assert decide(w, 1000, 1000, "dev", 1).returncode == 3


# --- decide rules (function) ---

tally = load_module(TALLY)


def one(*hit: int) -> dict:
    """One-run hits D0, D1, ... from 0/1 values."""
    return {f"D{i}": [h] for i, h in enumerate(hit)}


def rule(old: dict, new: dict, new_bytes: int = 1000) -> tuple[str, str | None]:
    """(decision, confidence) of tally.decide with an old size of 1000 bytes."""
    verdict_, _, confidence = tally.decide(old, new, 1000, new_bytes)
    return verdict_, confidence


def reason(old: dict, new: dict, new_bytes: int = 1000) -> tuple[str, str]:
    """(decision, first reason without its p-value) of tally.decide."""
    verdict_, reasons, _ = tally.decide(old, new, 1000, new_bytes)
    return verdict_, reasons[0].split(" (p=")[0]


LOW = tally.LOW_CONFIDENCE


@pytest.mark.parametrize(
    ("old", "new", "negatives", "expected"),
    [
        (one(1, 0, 0), one(0, 1, 1), None, ("revert", "an item lost 1 of 1 hits")),
        (one(0, 0), one(1, 1), [1], ("revert", "negative findings grew by 1")),
        (one(0, 0), one(1, 1), None, ("keep", "fixture score gained 1.00")),
        (one(1, 1), one(0, 0), None, ("revert", "an item lost 1 of 1 hits")),
    ],
    ids=["an_item_lost_while_others_gained", "a_guard_failed_while_items_gained", "gain", "loss"],
)
def test_decide_on_one_run_checks_every_loss_before_a_gain(old, new, negatives, expected):
    assert reason(build(old), build(new, negatives)) == expected
    assert rule(build(old), build(new, negatives))[1] == LOW


@pytest.mark.parametrize(("gained", "items", "expected"), [(1, 20, "keep"), (1, 21, "revert")], ids=["0.05", "just_under_0.05"])
def test_decide_on_one_run_needs_the_minimum_score_gain(gained, items, expected):
    old = one(*[0] * items)
    new = one(*[1] * gained, *[0] * (items - gained))
    assert rule(build(old), build(new)) == (expected, LOW)


def test_decide_weighs_each_fixture_equally():
    of = {"D0": "big", "D1": "big", "D2": "big", "D3": "big", "D4": "small"}
    old, new = build(one(0, 0, 0, 0, 0), fixture_of=of), build(one(0, 0, 0, 0, 1), fixture_of=of)
    assert tally.compare(old, new)["score_delta"] == 0.5  # pooled recall would be 0.2
    assert reason(old, new) == ("keep", "fixture score gained 0.50")


@pytest.mark.parametrize(
    ("old", "new", "new_bytes", "expected"),
    [
        (one(1, 0), one(1, 0), 1000, ("revert", LOW)),
        (one(1, 0), one(1, 0), 970, ("keep", LOW)),
        (one(1, 0), one(1, 0), 971, ("revert", LOW)),
        (one(1, 0), one(0, 0), 970, ("revert", LOW)),
    ],
    ids=["tie_same_size", "tie_3_percent_smaller", "tie_just_under_3_percent_smaller", "smaller_but_an_item_lost"],
)
def test_decide_on_one_run_breaks_a_tie_by_size(old, new, new_bytes, expected):
    assert rule(build(old), build(new), new_bytes) == expected


@pytest.mark.parametrize(
    ("new_hits", "new_negatives", "new_rubric"),
    [
        ({f"D{i}": [1, 1, 1, 1, 0] if i < 3 else bits(5) for i in range(20)}, [0] * 5, None),
        ({f"D{i}": bits(5) for i in range(20)}, [1, 0, 0, 0, 0], None),
        ({f"D{i}": bits(5) for i in range(20)}, [0] * 5, {f"R{i}": bits(5) if i else [1, 1, 1, 1, 0] for i in range(10)}),
    ],
    ids=["hits_lost_below_the_loss_share", "negative_finding_below_the_loss_share", "rubric_hit_lost_below_its_minimum"],
)
def test_decide_never_keeps_a_smaller_skill_that_regressed_below_the_minimums(new_hits, new_negatives, new_rubric):
    old_hits, old_rubric = {f"D{i}": bits(5) for i in range(20)}, {f"R{i}": bits(5) for i in range(10)}
    old, new = build(old_hits, rubric=old_rubric if new_rubric else None), build(new_hits, new_negatives, rubric=new_rubric)
    verdict_, reasons, _ = tally.decide(old, new, 1000, 900)
    assert (verdict_, reasons[-1]) == ("revert", "tie and not shorter, or a regression below the minimums")


def test_decide_labels_a_tie_on_more_runs_as_untested():
    full = build({f"D{i}": bits(5) for i in range(20)})
    assert tally.decide(full, full, 1000, 900)[2] == "low confidence (tie, no test)"


@pytest.mark.parametrize(
    ("kept", "expected"),
    [
        (
            4,
            [
                "no change reached its minimum: fixture score -0.01 (keep at +0.05, revert at -0.05), negative findings"
                " +0 and largest item loss 1 (each reverts at 2)",
                "tie and not shorter, or a regression below the minimums",
            ],
        ),
        (3, ["an item lost 2 of 5 hits"]),
    ],
    ids=["one_of_five_is_below_the_loss_share", "two_of_five_is_a_loss"],
)
def test_decide_with_more_runs_scales_a_loss_with_the_runs(kept, expected):
    assert [tally.loss_limit(n) for n in (1, 2, 5, 10)] == [1, 1, 2, 4]
    old = {f"D{i}": bits(5) for i in range(20)}
    verdict_, reasons, _ = tally.decide(build(old), build({**old, "D0": bits(kept)}), 1000, 1000)
    assert (verdict_, [r.split(" (p=")[0] for r in reasons]) == ("revert", expected)


ONE_FIXTURE = {f"D{i}": "F" for i in range(40)}
NONE_HIT = {f"D{i}": [0] for i in range(40)}


def test_decide_file_records_the_trial_effect(w):
    write_json(w / "old.json", build(NONE_HIT, fixture_of=ONE_FIXTURE))
    write_json(w / "new.json", build({**NONE_HIT, "D3": [1]}, fixture_of=ONE_FIXTURE))
    assert decide(w).returncode == 0
    out = json.loads((w / "decision.json").read_text())
    assert out["decision"] == "revert"
    assert out["effect"] == {"fixture_score": 0.025, "negative_findings": 0, "gained": ["D3 0->1/1"], "lost": []}


def test_decide_tie_reason_states_the_delta_and_the_thresholds():
    old, new = build(NONE_HIT, fixture_of=ONE_FIXTURE), build({**NONE_HIT, "D3": [1]}, fixture_of=ONE_FIXTURE)
    _, reasons, _ = tally.decide(old, new, 1000, 1000)  # one item of 40 in one fixture: +0.025, below +0.05
    assert reasons[0] == (
        "no change reached its minimum: fixture score +0.03 (keep at +0.05, revert at -0.05), negative findings +0"
        " and largest item loss 0 (each reverts at 1)"
    )


def test_decide_with_more_runs_labels_a_gain_by_its_p_value_but_never_changes_it():
    assert rule(build({"D1": bits(0), "D2": bits(0)}), build(FULL)) == ("keep", None)  # p = 1/252
    weak_old = {f"D{i}": bits(0) for i in range(20)}
    weak_new = {**weak_old, **{f"D{i}": [0, 0, 0, 0, 1] for i in range(5)}}  # +0.05, all in one run: p = 0.5
    assert tally.compare(build(weak_old), build(weak_new))["p_score_up"] == 0.5
    assert rule(build(weak_old), build(weak_new)) == ("keep", "low confidence (p=0.500)")


def test_compare_returns_unrounded_p_values():
    c = tally.compare(build({"D1": bits(0), "D2": bits(0)}), build(FULL))
    assert c["p_score_up"] == 1 / 252


def test_decide_negative_findings_move_the_decision_at_the_loss_share():
    hits = {"D1": bits(5)}
    assert rule(build(hits, [0] * 5), build(hits, [1, 1, 0, 0, 0]), 970)[0] == "revert"
    assert rule(build(hits, [0] * 5), build(hits, [1, 0, 0, 0, 0]), 970)[0] == "revert"  # below the share: no clean tie
    assert rule(build(hits, [1] * 5), build(hits, [0] * 5))[0] == "keep"


# Three items each lose one of five hits: the score slips by 0.03 (below RECALL_GAIN) and no item reaches the loss share.
SLIPPED = {**{f"D{i}": bits(5) for i in range(20)}, **{f"D{i}": [1, 1, 1, 1, 0] for i in range(3)}}


@pytest.mark.parametrize(
    ("old", "new"),
    [
        (
            build({f"D{i}": bits(5) for i in range(20)}, rubric={"R1": bits(0), "R2": bits(0)}),
            build(SLIPPED, rubric={"R1": bits(5), "R2": bits(5)}),
        ),
        (build({f"D{i}": bits(5) for i in range(20)}, [1] * 5), build(SLIPPED, [0] * 5)),
    ],
    ids=["rubric_gain", "fewer_negative_findings"],
)
def test_decide_a_gain_elsewhere_never_keeps_a_fixture_score_that_slipped(old, new):
    c = tally.compare(old, new)
    assert (c["score_delta"], c["worst_drop"]) == (pytest.approx(-0.03), 1)
    verdict_, reasons, _ = tally.decide(old, new, 1000, 1000)
    assert (verdict_, reasons[-1]) == ("revert", "tie and not shorter, or a regression below the minimums")


def test_decide_rubric_gain_keeps_only_without_a_score_loss():
    none_, all_ = {"R1": [0], "R2": [0]}, {"R1": [1], "R2": [1]}
    hits = one(1, 0)
    assert rule(build(hits, rubric=none_), build(hits, rubric=all_)) == ("keep", LOW)
    assert rule(build(hits, rubric=all_), build(hits, rubric=none_))[0] == "revert"
    assert rule(build(hits, rubric=none_), build(one(0, 0), rubric=all_))[0] == "revert"
    assert rule(build(hits, rubric=none_, unstable=("R1", "R2")), build(hits, rubric=all_))[0] == "revert"


def test_decide_keeps_a_score_gain_even_when_the_rubric_pass_rate_fell():
    old = build({"D1": bits(0), "D2": bits(0)}, rubric={"R1": bits(5)})
    new = build(FULL, rubric={"R1": bits(4)})
    assert rule(old, new)[0] == "keep"


def test_decide_accepts_rubric_only_metrics():
    assert rule(build({}, rubric={"R1": [0]}), build({}, rubric={"R1": [1]})) == ("keep", LOW)


def test_compare_samples_relabelings_with_a_fixed_seed_above_the_exact_limit():
    old = build({"D1": bits(3, 10), "D2": bits(4, 10)})
    new = build({"D1": bits(8, 10), "D2": bits(8, 10)})
    assert math.comb(20, 10) > tally.EXACT_SPLITS
    first = tally.compare(old, new)
    assert first == tally.compare(old, new)
    assert 0 < first["p_score_up"] <= tally.ALPHA
    lo, hi = first["score_interval"]
    assert 0 < lo <= first["score_delta"] <= hi


def simulate(items: int, trials: int, gain: float = 0.0, seed: int = 1) -> float:
    """Share of keeps on one run per arm: each item has its own hit rate (the old one in [0.5, 0.95]); the new skill
    adds `gain` to every rate (capped at 1). category-measurement.md lists the results of this model."""
    rng = random.Random(seed)  # noqa: S311 - seeded simulation, not security
    keeps = 0
    for _ in range(trials):
        rates = [rng.uniform(0.5, 0.95) for _ in range(items)]
        old = build({f"D{i}": [int(rng.random() < p)] for i, p in enumerate(rates)})
        new = build({f"D{i}": [int(rng.random() < min(1.0, p + gain))] for i, p in enumerate(rates)})
        keeps += tally.decide(old, new, 1000, 1000)[0] == "keep"
    return keeps / trials


def test_decide_on_one_run_rarely_keeps_an_unchanged_skill():
    assert simulate(items=20, trials=300) <= 0.02


# --- launches ---


@pytest.mark.parametrize(
    ("fixtures", "arms", "runs", "repeats", "expected"),
    [
        (DEFAULT_FIXTURES, 2, 1, 3, 2),  # every seeded-defect fixture shares one review launch per arm and run
        (DEFAULT_FIXTURES, 3, 5, 3, 15),
        (
            {
                "fixtures": [
                    {
                        "id": "t1",
                        "split": "dev",
                        "kind": "task",
                        "prompt": "p",
                        "assertions": [{"id": "A", "type": "output_matches", "pattern": "x"}],
                        "rubric": [{"id": "R", "text": "clear"}],
                    },
                    {
                        "id": "t2",
                        "split": "dev",
                        "kind": "task",
                        "prompt": "p",
                        "assertions": [{"id": "B", "type": "output_matches", "pattern": "x"}],
                    },
                ]
            },
            2,
            1,
            3,
            2 * (2 + 3),  # two task launches and three judge launches (one per repeat) per run, per arm
        ),
    ],
    ids=["seeded", "seeded_more_arms_and_runs", "tasks_and_judge"],
)
def test_launches_counts_executor_and_judge_launches(w, fixtures, arms, runs, repeats, expected):
    write_json(w / "fx.json", fixtures)
    assert tally.launches(str(w / "fx.json"), None, arms, runs, repeats) == expected


def test_launches_counts_one_judge_call_per_run_for_every_rubric_fixture_together(w):
    task = {"split": "dev", "kind": "task", "prompt": "p", "rubric": [{"id": "R", "text": "clear"}]}
    fixtures = {"fixtures": [{**task, "id": f"t{k}", "rubric": [{"id": f"t{k}-R1", "text": "clear"}]} for k in (1, 2, 3)]}
    write_json(w / "fx.json", fixtures)
    assert tally.launches(str(w / "fx.json"), None, 2, 1, 3) == 2 * (3 + 3)  # 3 task launches and 3 judge repeats


@pytest.mark.parametrize("repeats", [0, -1])
def test_launches_refuses_judge_repeats_below_one(w, repeats):
    write_json(w / "fx.json", DEFAULT_FIXTURES)
    with pytest.raises(tally.InvalidInput, match="--judge-repeats must be at least 1"):
        tally.launches(str(w / "fx.json"), None, 2, 1, repeats)
    assert tally.launches(str(w / "fx.json"), None, 2, 1, 1) == 2


@pytest.mark.parametrize(("count", "refused"), [(39, False), (40, False), (41, True)], ids=["under", "equal", "over"])
def test_check_launches_refuses_only_a_count_above_the_budget(count, refused):
    assert tally.MAX_LAUNCHES == 40
    if refused:
        with pytest.raises(tally.InvalidInput, match=f"needs {count} executor and judge launches.*room for retries"):
            tally.check_launches(count, tally.MAX_LAUNCHES)
    else:
        tally.check_launches(count, tally.MAX_LAUNCHES)


# --- score ---


def test_score_counts_a_line_beyond_the_fixture_length_as_unanchored_except_on_a_negative_fixture(w):
    write_json(
        w / "fixtures.json",
        {
            "fixtures": [
                {"id": "f1", "split": "dev", "kind": "seeded", "length": 20, "defects": [{"id": "D1", "lines": [[10, 12]]}]},
                {"id": "f3", "split": "dev", "kind": "negative", "length": 5, "defects": []},
            ]
        },
    )
    findings(
        w,
        [
            {"fixture": "f1", "line": 11},
            {"fixture": "f1", "line": 21},
            {"fixture": "f3", "line": 6},
            {"fixture": "f3", "line": 5},
        ],
    )
    m = scored(w)
    assert (m["unanchored"], m["negative_findings"], m["off_target"], m["defect_hits"]["D1"]) == (1, 2, 0, 1)


def test_score_counts_hits_per_defect_negative_findings_and_off_target_findings(w):
    findings(
        w,
        [
            {"fixture": "f1", "line": 11},
            {"fixture": "f2", "line": 21},
            {"fixture": "f3", "line": 1},
            {"fixture": "f1", "line": 99},
        ],
    )
    findings(w, [{"fixture": "f1", "line": 10}], "r2.json")
    m = scored(w)
    assert (m["run_hits"], m["run_negatives"]) == ({"D1": [1, 1], "D2": [1, 0]}, [1, 0])
    assert (m["fixture_of"], m["item_counts"]) == ({"D1": "f1", "D2": "f2"}, {"items": 2, "guards": 1, "fixtures": 3})
    assert (m["runs"], m["defect_hits"]["D1"], m["defect_hits"]["D2"], m["negative_findings"], m["off_target"], m["recall"]) == (
        2,
        2,
        1,
        1,
        1,
        0.75,
    )


GUARDED = {
    "fixtures": [
        {
            "id": "f1",
            "split": "dev",
            "kind": "seeded",
            "length": 30,
            "defects": [{"id": "D1", "lines": [[10, 12]]}],
            "guards": [{"id": "f1-G1", "lines": [[20, 22]]}],
        },
        {
            "id": "n1",
            "split": "dev",
            "kind": "negative",
            "length": 30,
            "guards": [{"id": f"n1-G{k}", "lines": [[k * 5, k * 5 + 1]]} for k in range(1, 5)],
        },
        {"id": "n2", "split": "dev", "kind": "negative"},
    ]
}


def test_score_counts_each_guard_entry_and_a_negative_fixture_without_guards_as_one(w):
    write_json(w / "fixtures.json", GUARDED)
    findings(w, [])
    assert scored(w)["item_counts"] == {"items": 1, "guards": 1 + 4 + 1, "fixtures": 3}


@pytest.mark.parametrize(
    ("finding", "negative", "off_target"),
    [
        ({"fixture": "f1", "line": 21}, 1, 0),
        ({"fixture": "f1", "line": 25}, 0, 1),
        ({"fixture": "f1", "line": 11}, 0, 0),
        ({"fixture": "n1", "line": 3}, 1, 0),
        ({"fixture": "n2", "line": 3}, 1, 0),
    ],
    ids=["inside_a_seeded_guard", "outside_every_range", "on_a_defect", "negative_outside_its_guards", "negative_no_guards"],
)
def test_score_counts_a_finding_on_a_guard_or_a_negative_fixture_as_a_negative_finding(w, finding, negative, off_target):
    write_json(w / "fixtures.json", GUARDED)
    findings(w, [finding])
    m = scored(w)
    assert (m["negative_findings"], m["off_target"]) == (negative, off_target)


@pytest.mark.parametrize(
    "guards",
    [
        [{"id": "G1", "lines": [[1, 2]]}, {"id": "G1", "lines": [[3, 4]]}],
        [{"id": "D1", "lines": [[1, 2]]}],
        [{"id": "G1", "lines": [[4, 3]]}],
        [{"id": "G1", "lines": [[0, 3]]}],
        [{"id": "G1", "lines": [[29, 31]]}],
        [{"id": "G1", "lines": []}],
        [{"id": "G1", "lines": [[11, 11]]}],
        ["G1"],
        {"id": "G1"},
    ],
    ids=[
        "duplicate_id",
        "id_of_a_defect",
        "start_after_end",
        "line_0",
        "beyond_length",
        "no_lines",
        "overlaps_a_defect",
        "not_an_object",
        "not_a_list",
    ],
)
def test_score_exits_2_on_an_invalid_guard(w, guards):
    fixture = {
        "id": "f1",
        "split": "dev",
        "kind": "seeded",
        "length": 30,
        "defects": [{"id": "D1", "lines": [[10, 12]]}],
        "guards": guards,
    }
    write_json(w / "fixtures.json", {"fixtures": [fixture]})
    findings(w, [])
    result = score(w)
    assert result.returncode == 2
    assert "Traceback" not in result.stderr


@pytest.mark.parametrize(
    ("count", "limit", "refused"),
    [(3, None, False), (4, None, True), (4, 4, False), (1, 0, True)],
    ids=["at_the_cap", "one_over", "option_raises_it", "limit_below_1"],
)
def test_decide_refuses_more_fixtures_than_max_fixtures(w, count, limit, refused):
    assert tally.MAX_FIXTURES == 3
    metrics(w / "old.json", 0, 0, counts=(20, 10, count))
    metrics(w / "new.json", 5, 5, counts=(20, 10, count))
    result = decide(w, 1000, 1000, "dev", 1, *(["--max-fixtures", str(limit)] if limit is not None else []))
    assert result.returncode == (2 if refused else 0), result.stderr
    message = "--max-fixtures must be at least 1" if limit == 0 else f"split dev has {count} fixtures, above the limit of 3"
    assert (message in result.stderr) is refused
    assert (w / "ledger.jsonl").exists() is not refused


def test_verdict_refuses_more_fixtures_than_max_fixtures(w) -> None:
    metrics(w / "bare.json", 0, 0, counts=(20, 10, 4))
    metrics(w / "orig.json", 5, 5, counts=(20, 10, 4))
    assert run_verdict(w).returncode == 2
    assert run_verdict(w, "--max-fixtures", "4").returncode == 0


def test_score_exits_2_on_a_duplicate_defect_id(w):
    write_json(
        w / "fixtures.json",
        {
            "fixtures": [
                {"id": "f1", "split": "dev", "defects": [{"id": "D1", "lines": [[1, 2]]}]},
                {"id": "f2", "split": "dev", "defects": [{"id": "D1", "lines": [[1, 2]]}]},
            ]
        },
    )
    findings(w, [])
    assert score(w).returncode == 2


def test_score_exits_2_on_malformed_findings_json(w):
    (w / "findings" / "r1.json").write_text("{not json\n")
    assert score(w).returncode == 2


def test_score_exits_2_when_a_finding_is_not_an_object(w):
    findings(w, ["a", None])
    assert score(w).returncode == 2


def test_score_exits_2_when_a_fixture_length_is_not_a_positive_integer(w):
    write_json(
        w / "fixtures.json",
        {"fixtures": [{"id": "f1", "split": "dev", "length": 0, "defects": [{"id": "D1", "lines": [[1, 2]]}]}]},
    )
    findings(w, [])
    assert score(w).returncode == 2


@pytest.mark.parametrize(
    "fixtures",
    [
        [{"id": "f1", "split": "dev", "kind": "negative", "defects": [{"id": "D1", "lines": [[1, 2]]}]}],
        [
            {"id": "f1", "split": "dev", "defects": [{"id": "D1", "lines": [[1, 2]]}]},
            {"id": "f1", "split": "dev", "kind": "negative"},
        ],
    ],
    ids=["negative_with_defects", "repeated_id"],
)
def test_score_exits_2_when_a_negative_fixture_lists_defects_or_an_id_repeats(w, fixtures):
    findings(w, [])
    write_json(w / "fixtures.json", {"fixtures": fixtures})
    assert score(w).returncode == 2


def test_score_exits_2_when_the_findings_directory_has_no_files(w):
    assert score(w).returncode == 2


def test_score_exits_2_when_the_fixtures_file_is_missing(w):
    findings(w, [])
    assert score(w, fixtures="absent.json").returncode == 2


def test_score_exits_2_when_the_output_path_cannot_be_written(w):
    findings(w, [])
    assert score(w, out="no/such/dir/m.json").returncode == 2


def test_score_ignores_a_non_integer_line_instead_of_counting_it_as_a_hit(w):
    findings(w, [{"fixture": "f1", "line": "11"}, {"fixture": "f1", "line": True}])
    assert scored(w)["defect_hits"]["D1"] == 0


def test_score_matches_a_snippet_by_substring_only_when_it_is_long_and_unique(w):
    (w / "src.go.txt").write_text("x\nfoo(bar, baz)\ny := foo(bar, baz) + 1\nshort\nshort again\n")
    write_json(
        w / "fixtures.json",
        {
            "fixtures": [
                {
                    "id": "f1",
                    "split": "dev",
                    "kind": "seeded",
                    "file": "src.go.txt",
                    "length": 5,
                    "defects": [{"id": "D1", "lines": [[3, 3]]}, {"id": "D2", "lines": [[4, 4]]}],
                },
            ]
        },
    )
    findings(
        w,
        [
            {"fixture": "f1", "line": 1, "snippet": "+ 1"},
            {"fixture": "f1", "line": 1, "snippet": "y := foo(bar, baz)"},
            {"fixture": "f1", "line": 4, "snippet": "short"},
            {"fixture": "f1", "line": 1, "snippet": "bar, baz)"},
        ],
    )
    m = scored(w)
    assert (m["snippet_resolved"], m["defect_hits"]["D1"], m["defect_hits"]["D2"]) == (2, 1, 1)


def test_score_picks_the_exact_snippet_match_nearest_to_the_reported_line(w):
    (w / "src.go.txt").write_text("dup\nx\nx\ndup\n")
    write_json(
        w / "fixtures.json",
        {
            "fixtures": [
                {
                    "id": "f1",
                    "split": "dev",
                    "kind": "seeded",
                    "file": "src.go.txt",
                    "length": 4,
                    "defects": [{"id": "D1", "lines": [[4, 4]]}],
                },
            ]
        },
    )
    findings(w, [{"fixture": "f1", "line": 3, "snippet": "dup"}])
    assert scored(w)["defect_hits"]["D1"] == 1


def test_score_resolves_a_findings_line_from_its_snippet_before_matching(w):
    (w / "src.go.txt").write_text("a\nb\nbad := 1\nd\n")
    write_json(
        w / "fixtures.json",
        {
            "fixtures": [
                {
                    "id": "f1",
                    "split": "dev",
                    "kind": "seeded",
                    "file": "src.go.txt",
                    "length": 4,
                    "defects": [{"id": "D1", "lines": [[3, 3]]}],
                },
            ]
        },
    )
    findings(w, [{"fixture": "f1", "line": 99, "snippet": "bad := 1"}, {"fixture": "f1", "line": 2, "snippet": "not in file"}])
    m = scored(w)
    assert (m["snippet_resolved"], m["defect_hits"]["D1"], m["unanchored"]) == (1, 1, 0)


def test_score_split_dev_ignores_holdout_defects_and_their_findings(w):
    write_json(
        w / "fixtures.json",
        {
            "fixtures": [
                {"id": "f1", "split": "dev", "kind": "seeded", "defects": [{"id": "D1", "lines": [[10, 12]]}]},
                {"id": "f2", "split": "holdout", "kind": "seeded", "defects": [{"id": "D2", "lines": [[5, 6]]}]},
                {"id": "f3", "split": "holdout", "kind": "negative", "defects": []},
            ]
        },
    )
    findings(w, [{"fixture": "f1", "line": 11}, {"fixture": "f3", "line": 1}])
    m = scored(w, "--split", "dev")
    assert (m["recall"], sorted(m["defect_hits"]), m["negative_findings"], m["split"]) == (1.0, ["D1"], 0, "dev")
    result = run_script(TALLY, "score", "--fixtures", str(w / "fixtures.json"), "--findings", str(w / "findings"), "--out", "x")
    assert (result.returncode, "--split" in result.stderr) == (2, True)  # --split is required


def test_score_treats_range_edges_as_inclusive_and_rejects_a_line_just_outside(w):
    findings(w, [{"fixture": "f1", "line": 12}, {"fixture": "f2", "line": 7}])
    m = scored(w)
    assert (m["defect_hits"]["D1"], m["defect_hits"]["D2"], m["off_target"]) == (1, 0, 1)


# --- CLI ---


# --- verdict ---


def run_verdict(w: Path, *extra: str):
    return run_script(
        TALLY,
        "verdict",
        "--bare",
        str(w / "bare.json"),
        "--original",
        str(w / "orig.json"),
        *extra,
        "--split",
        "dev",
        "--out",
        str(w / "v.md"),
    )


def verdict_lines(w: Path, *extra: str) -> list[str]:
    result = run_verdict(w, *extra)
    assert result.returncode == 0, result.stderr
    return (w / "v.md").read_text().splitlines()


def labels(line: str) -> str:
    """The verdict line without the plain words after each label."""
    for words in tally.PLAIN.values():
        line = line.replace(f" ({words})", "")
    return line


def verdict_line(w: Path, *extra: str) -> str:
    """The verdict line with its labels only (test_verdict_line_explains_each_label_in_plain_words checks the words)."""
    return labels(verdict_lines(w, *extra)[-1])


@pytest.mark.parametrize(
    ("orig", "final", "expected"),
    [
        ((4, 4), None, "skill helps (it did clearly better than the bare model); no change (no changed skill was measured)"),
        (
            (0, 0),
            (4, 4),
            "skill does not help (it did not do clearly better than the bare model); improved (the changed skill did"
            " clearly better than the original)",
        ),
    ],
    ids=["no_final", "with_final"],
)
def test_verdict_line_explains_each_label_in_plain_words_and_the_table_has_a_legend(w, orig, final, expected):
    metrics(w / "bare.json", 0, 0)
    metrics(w / "orig.json", *orig)
    if final:
        metrics(w / "final.json", *final)
    lines = verdict_lines(w, *(["--final", str(w / "final.json")] if final else []))
    assert lines[-1].startswith(f"**Verdict (dev):** {expected}")
    legend = [f"- {column}: {tally.LEGEND[column]}" for column in list(tally.LEGEND)[:5]]  # no rubric column here
    assert lines[6:11] == legend  # one bullet per column, right under header, separator, 3 arm rows and a blank line
    assert not any(line.startswith("- Rubric recall:") for line in lines)


def test_verdict_legend_explains_the_rubric_recall_column_when_the_table_has_it(w):
    write_json(w / "bare.json", build({"X1": bits(0)}, rubric={"R1": bits(0)}))
    write_json(w / "orig.json", build({"X1": bits(5)}, rubric={"R1": bits(5)}))
    assert f"- Rubric recall: {tally.LEGEND['Rubric recall']}" in verdict_lines(w)


def test_verdict_says_skill_helps_when_original_beats_bare_and_no_change_without_final(w):
    metrics(w / "bare.json", 0, 0)
    metrics(w / "orig.json", 4, 4)
    assert verdict_line(w) == "**Verdict (dev):** skill helps; no change"


def test_verdict_table_shows_the_deciding_fixture_score_next_to_the_pooled_recall(w):
    fixture_of = {"D1": "F1", "D2": "F1", "D3": "F2"}
    write_json(w / "bare.json", build({"D1": bits(5), "D2": bits(5), "D3": bits(0)}, fixture_of=fixture_of))
    write_json(w / "orig.json", build({"D1": bits(5), "D2": bits(5), "D3": bits(5)}, fixture_of=fixture_of))
    lines = verdict_lines(w)
    assert lines[0].startswith("| Arm | Runs | Fixture score (decides) | Recall (all items pooled) |")
    assert next(line for line in lines if line.startswith("| bare ")).startswith("| bare | 5 | 0.50 | 0.67 |")
    assert any(line.startswith("bare -> original: fixture score +0.50") for line in lines)


def test_verdict_says_skill_does_not_help_when_original_ties_bare(w):
    metrics(w / "bare.json", 2, 2)
    metrics(w / "orig.json", 2, 2)
    assert verdict_line(w) == "**Verdict (dev):** skill does not help; no change; low confidence (tie, no test)"


@pytest.mark.parametrize(
    ("negatives", "label"), [([0] * 5, "inconclusive: fixtures too easy"), ([1, 0, 0, 0, 0], "skill does not help")]
)
def test_verdict_says_fixtures_too_easy_when_bare_is_at_the_ceiling(w, negatives, label):
    metrics(w / "bare.json", 5, 5, negatives)
    metrics(w / "orig.json", 5, 5)
    assert verdict_line(w) == f"**Verdict (dev):** {label}; no change; low confidence (tie, no test)"


def rubric_only(path: Path, rubric_recall: float) -> None:
    write_json(path, build({}, rubric={"R1": bits(5)}, rubric_recall=rubric_recall))


@pytest.mark.parametrize(("rubric_recall", "too_easy"), [(0.9, True), (0.89, False), (None, False)])
def test_verdict_ceiling_ignores_recall_for_rubric_only_metrics(w, rubric_recall, too_easy):
    rubric_only(w / "bare.json", rubric_recall)
    rubric_only(w / "orig.json", 1.0)
    assert ("inconclusive: fixtures too easy" in verdict_line(w)) is too_easy


@pytest.mark.parametrize(
    ("final_hits", "bytes_", "change"),
    [
        ((5, 5), ("1000", "1000"), "improved"),
        ((5, 0), ("1000", "960"), "improved; low confidence (tie, no test)"),
        ((5, 0), ("1000", "1000"), "no change; low confidence (tie, no test)"),
    ],
    ids=["recall-gain", "shorter-tie", "plain-tie"],
)
def test_verdict_says_improved_when_final_is_kept_against_original(w, final_hits, bytes_, change):
    metrics(w / "bare.json", 0, 0)
    metrics(w / "orig.json", 5, 0)
    metrics(w / "final.json", *final_hits)
    line = verdict_line(w, "--final", str(w / "final.json"), "--original-bytes", bytes_[0], "--final-bytes", bytes_[1])
    assert line == f"**Verdict (dev):** skill helps; {change}"


def test_verdict_table_has_bare_original_final_rows_and_na_for_missing_columns(w):
    metrics(w / "bare.json", 0, 0)
    metrics(w / "orig.json", 4, 4)
    lines = verdict_lines(w)
    rows = [line.split("|")[1].strip() for line in lines if line.startswith("| ") and "---" not in line]
    assert rows[1:] == ["bare", "original", "final"]
    assert "n/a" in next(line for line in lines if line.startswith("| bare "))
    assert "D1: bare hit 0/5" in lines


def test_verdict_reports_the_fixture_score_change_with_its_interval_and_p_value_per_compared_pair(w):
    metrics(w / "bare.json", 0, 0)
    metrics(w / "orig.json", 5, 0)
    metrics(w / "final.json", 5, 5)
    changes = [line for line in verdict_lines(w) if " -> " in line]
    assert changes == ["bare -> original: fixture score +0.50 (90% interval +0.20 to +0.80, p=0.004); negative findings +0"]
    changes = [line for line in verdict_lines(w, "--final", str(w / "final.json")) if " -> " in line]
    assert [line.split(":")[0] for line in changes] == ["bare -> original", "original -> final"]
    metrics(w / "final.json", 0, 0)  # a fall reports the p-value of the fall
    changes = [line for line in verdict_lines(w, "--final", str(w / "final.json")) if line.startswith("original -> final")]
    assert changes[0].startswith("original -> final: fixture score -0.50") and "p=0.004)" in changes[0]


def test_verdict_names_fixtures_that_every_arm_always_hits_or_no_arm_ever_hits(w):
    of = {"D1": "d1", "D2": "d2"}
    metrics(w / "bare.json", 5, 0, fixture_of=of)
    metrics(w / "orig.json", 5, 0, fixture_of=of)
    lines = verdict_lines(w)
    assert any(line.startswith("d1: every arm hit every item in every run") for line in lines)
    assert any(line.startswith("d2: no arm hit any item") for line in lines)
    metrics(w / "orig.json", 5, 1, fixture_of=of)
    assert not any(line.startswith("d2:") for line in verdict_lines(w))


@pytest.mark.parametrize(("counts", "code"), [((20, 10), 0), ((20, 9), 2)], ids=["minimum", "one_guard_short"])
def test_verdict_refuses_a_split_below_the_minimum_items(w, counts, code):
    metrics(w / "bare.json", 0, 0, counts=counts)
    metrics(w / "orig.json", 5, 5, counts=counts)
    assert run_verdict(w).returncode == code
    assert (w / "v.md").exists() is (code == 0)


@pytest.mark.parametrize("field", ["runs", "judge_model"])
def test_verdict_exits_2_when_runs_or_judge_settings_differ_and_writes_nothing(w, field):
    metrics(w / "bare.json", 0, 0)
    write_json(
        w / "orig.json",
        build({"D1": bits(4, 4), "D2": bits(4, 4)})
        if field == "runs"
        else build({"D1": bits(4), "D2": bits(4)}, judge_model="x"),
    )
    assert run_verdict(w).returncode == 2
    assert not (w / "v.md").exists()


def test_verdict_exits_2_on_metrics_with_zero_runs(w):
    for name in ("bare.json", "orig.json"):
        write_json(w / name, {**build({}, rubric={"R1": bits(5)}), "runs": 0})
    result = run_verdict(w)
    assert result.returncode == 2
    assert "Traceback" not in result.stderr


def test_verdict_lists_a_missed_defect_even_when_a_rubric_item_shares_its_id(w):
    write_json(w / "bare.json", build({"X1": bits(0)}, rubric={"X1": bits(5)}))
    write_json(w / "orig.json", build({"X1": bits(5)}, rubric={"X1": bits(5)}))
    assert "X1: bare hit 0/5" in verdict_lines(w)


def test_verdict_on_one_run_labels_the_verdict_low_confidence_and_shows_no_interval(w):
    write_json(w / "bare.json", build({"D1": [0], "D2": [0]}))
    write_json(w / "orig.json", build({"D1": [1], "D2": [0]}))
    lines = verdict_lines(w)
    assert labels(lines[-1]) == f"**Verdict (dev):** skill helps; no change; {tally.LOW_CONFIDENCE}"
    assert "bare -> original: fixture score +0.50 (one run: no interval); negative findings +0" in lines


def test_verdict_writes_no_ledger(w):
    metrics(w / "bare.json", 0, 0)
    metrics(w / "orig.json", 4, 4)
    assert run_verdict(w).returncode == 0
    assert not list(w.glob("*.jsonl"))


def test_unknown_option_exits_2_and_help_exits_0():
    assert run_script(TALLY, "score", "--bogus").returncode == 2
    assert run_script(TALLY, "--help").returncode == 0
