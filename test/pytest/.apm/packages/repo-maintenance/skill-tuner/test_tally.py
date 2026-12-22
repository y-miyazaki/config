"""Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py

- score counts per-defect hits, negative-fixture findings and off-target findings
- score --split limits scoring to one split and reports lines beyond a fixture's length as unanchored; it rejects missing
  input, malformed JSON, bad findings and inconsistent fixtures with exit 2
- decide keeps on a clear recall gain and reverts on a lost detection, more false positives or a tie
- decide breaks a tie toward the shorter skill only without regressions, and stops after two reverts or past max rounds
- decide keeps on a rubric pass-rate gain without lost recall, reverts on a rubric drop, ignores unstable rubric items and
  refuses mismatched rubric sets with exit 3
- decide refuses a second holdout use, a repeated round, mismatched defect sets and unequal run counts with exit 3
- decide refuses metrics judged with a different judge model or repeat count (exit 3)
- verdict writes a bare / original / final table and one verdict line: fixtures too easy when bare is at the ceiling
  (recall ignored for rubric-only metrics), skill helps or does not help from decide(bare, original), and improved or
  no change from decide(original, final); it refuses incomparable metrics with exit 3 and never writes a ledger
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest
from helpers import run_script

TALLY = ".apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py"

DEFAULT_FIXTURES = {
    "fixtures": [
        {"id": "f1", "kind": "seeded", "defects": [{"id": "D1", "lines": [[10, 12]]}]},
        {"id": "f2", "kind": "seeded", "defects": [{"id": "D2", "lines": [[5, 6], [20, 22]]}]},
        {"id": "f3", "kind": "negative", "defects": []},
    ]
}


@pytest.fixture
def w(tmp_path: Path) -> Path:
    (tmp_path / "findings").mkdir()
    write_json(tmp_path / "fixtures.json", DEFAULT_FIXTURES)
    return tmp_path


def write_json(path: Path, data) -> None:
    path.write_text(json.dumps(data) + "\n")


def metrics(path: Path, recall: float, d1: int, d2: int, negative: int) -> None:
    write_json(path, {"runs": 5, "recall": recall, "defect_hits": {"D1": d1, "D2": d2}, "negative_findings": negative})


def rubric_metrics(path: Path, r1: int, r2: int, unstable: list[str]) -> None:
    """Five runs, one defect, two rubric items."""
    write_json(
        path,
        {
            "runs": 5,
            "recall": 0.6,
            "defect_hits": {"D1": 3},
            "negative_findings": 0,
            "rubric_hits": {"R1": r1, "R2": r2},
            "rubric_unstable": unstable,
        },
    )


def judged(path: Path, r1: int, model: str, repeats: int) -> None:
    write_json(
        path,
        {
            "runs": 5,
            "recall": 0.0,
            "defect_hits": {},
            "negative_findings": 0,
            "rubric_hits": {"R1": r1},
            "judge_model": model,
            "judge_repeats": repeats,
        },
    )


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
        TALLY, "score", *extra, "--fixtures", str(w / fixtures), "--findings", str(w / "findings"), "--out", str(w / out)
    )


def findings(w: Path, data, name: str = "r1.json") -> None:
    write_json(w / "findings" / name, {"findings": data})


def scored(w: Path, *extra: str) -> dict:
    result = score(w, *extra)
    assert result.returncode == 0, result.stderr
    return json.loads((w / "m.json").read_text())


# --- decide ---


def test_decide_accepts_the_last_allowed_round(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.90, 5, 5, 0)
    decide(w, 1, 1, "dev", 8, "--max-rounds", "8")
    assert verdict(w) == "keep"


def test_decide_does_not_keep_on_a_recall_gain_just_below_0_05(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.84, 4, 4, 0)
    assert decide(w).returncode == 0
    assert verdict(w) == "revert"


def test_decide_does_not_write_the_ledger_when_it_fails(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    write_json(w / "new.json", {"runs": 5})
    decide(w)
    assert not (w / "ledger.jsonl").exists()


def test_decide_exits_2_for_round_zero(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.90, 5, 5, 0)
    assert decide(w, 1000, 1000, "dev", 0).returncode == 2


def test_decide_exits_2_when_a_ledger_line_is_not_an_object_and_writes_no_decision(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.90, 5, 5, 0)
    (w / "ledger.jsonl").write_text('"x"\n')
    assert decide(w).returncode == 2
    assert not (w / "decision.json").exists()


def test_decide_exits_2_when_a_metrics_file_lacks_required_keys(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    write_json(w / "new.json", {"runs": 5})
    assert decide(w).returncode == 2


@pytest.mark.parametrize(
    "new",
    [
        {"runs": 5, "recall": 0.9, "defect_hits": {}, "negative_findings": 0},
        {"runs": 5, "recall": "high", "defect_hits": {"D1": 5, "D2": 5}, "negative_findings": 0},
    ],
    ids=["empty_defect_hits", "non_numeric_recall"],
)
def test_decide_exits_2_when_defect_hits_is_empty_or_recall_is_not_a_number(w, new):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    write_json(w / "new.json", new)
    assert decide(w).returncode == 2


def test_decide_exits_3_when_old_and_new_metrics_have_different_run_counts(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    write_json(w / "new.json", {"runs": 3, "recall": 0.9, "defect_hits": {"D1": 3, "D2": 3}, "negative_findings": 0})
    assert decide(w).returncode == 3


def test_decide_exits_3_when_the_two_metrics_cover_different_defects(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    write_json(w / "new.json", {"runs": 5, "recall": 0.9, "defect_hits": {"D1": 5, "D9": 5}, "negative_findings": 0})
    assert decide(w).returncode == 3


def test_decide_ignores_the_round_limit_for_the_holdout_phase(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.90, 5, 5, 0)
    assert decide(w, 1, 1, "holdout", 9, "--max-rounds", "8").returncode == 0
    assert verdict(w) == "keep"


def test_decide_keeps_when_negative_findings_fall_by_two_without_losing_recall(w):
    metrics(w / "old.json", 0.80, 4, 4, 3)
    metrics(w / "new.json", 0.80, 4, 4, 1)
    decide(w)
    assert verdict(w) == "keep"


def test_decide_keeps_when_recall_gains_at_least_0_05(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.85, 5, 4, 0)
    assert decide(w).returncode == 0
    assert verdict(w) == "keep"


def test_decide_on_a_tie_does_not_keep_a_shorter_skill_that_adds_a_false_positive(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.80, 4, 4, 1)
    decide(w, 1000, 900)
    assert verdict(w) == "revert"


def test_decide_on_a_tie_keeps_the_skill_that_is_3_percent_shorter(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.80, 4, 4, 0)
    decide(w, 1000, 970)
    assert verdict(w) == "keep"


def test_decide_on_a_tie_reverts_when_the_skill_is_shorter_by_less_than_3_percent(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.80, 4, 4, 0)
    decide(w, 1000, 971)
    assert verdict(w) == "revert"


def test_decide_refuses_a_second_holdout_evaluation_with_exit_3(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.90, 5, 5, 0)
    assert decide(w, 1000, 1000, "holdout", 1).returncode == 0
    assert decide(w, 1000, 1000, "holdout", 2).returncode == 3


def test_decide_refuses_to_record_the_same_round_twice_with_exit_3(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.90, 5, 5, 0)
    assert decide(w, 1000, 1000, "dev", 1).returncode == 0
    assert decide(w, 1000, 1000, "dev", 1).returncode == 3


def test_decide_reverts_when_negative_findings_grow_by_two(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.90, 5, 4, 2)
    decide(w)
    assert verdict(w) == "revert"


def test_decide_reverts_when_one_defect_loses_two_detections(w):
    metrics(w / "old.json", 0.80, 5, 3, 0)
    metrics(w / "new.json", 0.90, 5, 1, 0)
    assert decide(w).returncode == 0
    assert verdict(w) == "revert"


def test_decide_stops_on_the_second_revert_in_a_row(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.80, 4, 4, 0)
    decide(w, 1000, 1000, "dev", 1)
    assert verdict(w) == "revert"
    decide(w, 1000, 1000, "dev", 2)
    assert verdict(w) == "stop"


def test_decide_stops_past_the_maximum_number_of_rounds(w):
    metrics(w / "old.json", 0.80, 4, 4, 0)
    metrics(w / "new.json", 0.90, 5, 5, 0)
    assert decide(w, 1, 1, "dev", 9, "--max-rounds", "8").returncode == 0
    assert verdict(w) == "stop"


def test_decide_tolerates_a_one_detection_loss_when_recall_gains(w):
    metrics(w / "old.json", 0.80, 5, 3, 0)
    metrics(w / "new.json", 0.90, 5, 2, 0)
    decide(w)
    assert verdict(w) == "keep"


# --- decide with rubric metrics ---


def test_decide_accepts_metrics_with_rubric_items_and_no_deterministic_hits(w):
    write_json(w / "old.json", {"runs": 5, "recall": 0.0, "defect_hits": {}, "negative_findings": 0, "rubric_hits": {"R1": 1}})
    write_json(w / "new.json", {"runs": 5, "recall": 0.0, "defect_hits": {}, "negative_findings": 0, "rubric_hits": {"R1": 4}})
    assert decide(w).returncode == 0
    assert verdict(w) == "keep"


def test_decide_ignores_rubric_items_that_either_measurement_found_unstable(w):
    rubric_metrics(w / "old.json", 3, 1, ["R2"])
    rubric_metrics(w / "new.json", 3, 5, [])
    assert decide(w).returncode == 0
    assert verdict(w) == "revert"


def test_decide_keeps_a_recall_gain_even_when_the_rubric_pass_rate_fell(w):
    write_json(
        w / "old.json", {"runs": 5, "recall": 0.5, "defect_hits": {"D1": 3}, "negative_findings": 0, "rubric_hits": {"R1": 5}}
    )
    write_json(
        w / "new.json", {"runs": 5, "recall": 0.8, "defect_hits": {"D1": 4}, "negative_findings": 0, "rubric_hits": {"R1": 4}}
    )
    assert decide(w).returncode == 0
    assert verdict(w) == "keep"


def test_decide_keeps_on_a_rubric_pass_rate_gain_without_lost_recall(w):
    rubric_metrics(w / "old.json", 2, 2, [])
    rubric_metrics(w / "new.json", 3, 3, [])
    assert decide(w).returncode == 0
    assert verdict(w) == "keep"


def test_decide_refuses_metrics_judged_with_a_different_judge_model_with_exit_3(w):
    judged(w / "old.json", 1, "a", 3)
    judged(w / "new.json", 4, "b", 3)
    assert decide(w).returncode == 3


def test_decide_refuses_metrics_judged_with_a_different_repeat_count_with_exit_3(w):
    judged(w / "old.json", 1, "a", 3)
    judged(w / "new.json", 4, "a", 5)
    assert decide(w).returncode == 3


def test_decide_refuses_metrics_that_cover_different_rubric_items_with_exit_3(w):
    rubric_metrics(w / "old.json", 3, 3, [])
    write_json(
        w / "new.json", {"runs": 5, "recall": 0.6, "defect_hits": {"D1": 3}, "negative_findings": 0, "rubric_hits": {"R1": 3}}
    )
    assert decide(w).returncode == 3


@pytest.mark.parametrize("new_r1", [2, 3], ids=["rubric_drop", "rubric_unchanged"])
def test_decide_reverts_on_a_rubric_pass_rate_drop_and_on_an_unchanged_rubric_without_a_shorter_skill(w, new_r1):
    rubric_metrics(w / "old.json", 3, 3, [])
    rubric_metrics(w / "new.json", new_r1, 3, [])
    decide(w)
    assert verdict(w) == "revert"


# --- score ---


def test_score_counts_a_line_beyond_the_fixture_length_as_unanchored_except_on_a_negative_fixture(w):
    write_json(
        w / "fixtures.json",
        {
            "fixtures": [
                {"id": "f1", "kind": "seeded", "length": 20, "defects": [{"id": "D1", "lines": [[10, 12]]}]},
                {"id": "f3", "kind": "negative", "length": 5, "defects": []},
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
    assert (m["runs"], m["defect_hits"]["D1"], m["defect_hits"]["D2"], m["negative_findings"], m["off_target"], m["recall"]) == (
        2,
        2,
        1,
        1,
        1,
        0.75,
    )


def test_score_exits_2_on_a_duplicate_defect_id(w):
    write_json(
        w / "fixtures.json",
        {
            "fixtures": [
                {"id": "f1", "defects": [{"id": "D1", "lines": [[1, 2]]}]},
                {"id": "f2", "defects": [{"id": "D1", "lines": [[1, 2]]}]},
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
    write_json(w / "fixtures.json", {"fixtures": [{"id": "f1", "length": 0, "defects": [{"id": "D1", "lines": [[1, 2]]}]}]})
    findings(w, [])
    assert score(w).returncode == 2


@pytest.mark.parametrize(
    "fixtures",
    [
        [{"id": "f1", "kind": "negative", "defects": [{"id": "D1", "lines": [[1, 2]]}]}],
        [{"id": "f1", "defects": [{"id": "D1", "lines": [[1, 2]]}]}, {"id": "f1", "kind": "negative"}],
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
                {"id": "f1", "kind": "seeded", "file": "src.go.txt", "length": 4, "defects": [{"id": "D1", "lines": [[4, 4]]}]},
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
                {"id": "f1", "kind": "seeded", "file": "src.go.txt", "length": 4, "defects": [{"id": "D1", "lines": [[3, 3]]}]},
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
    assert (m["recall"], sorted(m["defect_hits"]), m["negative_findings"]) == (1.0, ["D1"], 0)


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


def verdict_line(w: Path, *extra: str) -> str:
    result = run_verdict(w, *extra)
    assert result.returncode == 0, result.stderr
    return (w / "v.md").read_text().splitlines()[-1]


def test_verdict_says_skill_helps_when_original_beats_bare_and_no_change_without_final(w):
    metrics(w / "bare.json", 0.0, 0, 0, 0)
    metrics(w / "orig.json", 0.8, 4, 4, 0)
    assert verdict_line(w) == "**Verdict (dev):** skill helps; no change"


def test_verdict_says_skill_does_not_help_when_original_ties_bare(w):
    metrics(w / "bare.json", 0.4, 2, 2, 0)
    metrics(w / "orig.json", 0.4, 2, 2, 0)
    assert verdict_line(w) == "**Verdict (dev):** skill does not help; no change"


@pytest.mark.parametrize(("negative", "label"), [(0, "inconclusive: fixtures too easy"), (1, "skill does not help")])
def test_verdict_says_fixtures_too_easy_when_bare_is_at_the_ceiling(w, negative, label):
    metrics(w / "bare.json", 0.95, 5, 5, negative)
    metrics(w / "orig.json", 0.95, 5, 5, 0)
    assert verdict_line(w) == f"**Verdict (dev):** {label}; no change"


def rubric_only(path: Path, rubric_recall: float) -> None:
    write_json(
        path,
        {
            "runs": 5,
            "recall": 0.0,
            "defect_hits": {},
            "negative_findings": 0,
            "rubric_hits": {"R1": 5},
            "rubric_unstable": [],
            "rubric_recall": rubric_recall,
        },
    )


@pytest.mark.parametrize(("rubric_recall", "too_easy"), [(0.9, True), (0.89, False)])
def test_verdict_ceiling_ignores_recall_for_rubric_only_metrics(w, rubric_recall, too_easy):
    rubric_only(w / "bare.json", rubric_recall)
    rubric_only(w / "orig.json", 1.0)
    assert ("inconclusive: fixtures too easy" in verdict_line(w)) is too_easy


@pytest.mark.parametrize(
    ("final_recall", "final_hits", "bytes_", "change"),
    [
        (0.9, (5, 4), ("1000", "1000"), "improved"),
        (0.8, (4, 4), ("1000", "960"), "improved"),
        (0.8, (4, 4), ("1000", "1000"), "no change"),
    ],
    ids=["recall-gain", "shorter-tie", "plain-tie"],
)
def test_verdict_says_improved_when_final_is_kept_against_original(w, final_recall, final_hits, bytes_, change):
    metrics(w / "bare.json", 0.0, 0, 0, 0)
    metrics(w / "orig.json", 0.8, 4, 4, 0)
    metrics(w / "final.json", final_recall, *final_hits, 0)
    line = verdict_line(w, "--final", str(w / "final.json"), "--original-bytes", bytes_[0], "--final-bytes", bytes_[1])
    assert line == f"**Verdict (dev):** skill helps; {change}"


def test_verdict_table_has_bare_original_final_rows_and_na_for_missing_columns(w):
    metrics(w / "bare.json", 0.0, 0, 0, 0)
    metrics(w / "orig.json", 0.8, 4, 4, 0)
    assert run_verdict(w).returncode == 0
    lines = (w / "v.md").read_text().splitlines()
    rows = [line.split("|")[1].strip() for line in lines if line.startswith("| ") and "---" not in line]
    assert rows[1:] == ["bare", "original", "final"]
    assert "n/a" in next(line for line in lines if line.startswith("| bare "))
    assert "D1: bare hit 0/5" in lines


@pytest.mark.parametrize("field", ["runs", "judge_model"])
def test_verdict_exits_3_when_runs_or_judge_settings_differ_and_writes_nothing(w, field):
    metrics(w / "bare.json", 0.0, 0, 0, 0)
    write_json(
        w / "orig.json",
        {"runs": 4, "recall": 0.8, "defect_hits": {"D1": 4, "D2": 4}, "negative_findings": 0}
        if field == "runs"
        else {"runs": 5, "recall": 0.8, "defect_hits": {"D1": 4, "D2": 4}, "negative_findings": 0, "judge_model": "x"},
    )
    assert run_verdict(w).returncode == 3
    assert not (w / "v.md").exists()


def test_verdict_exits_2_on_metrics_with_zero_runs(w):
    rubric_only(w / "bare.json", 1.0)
    rubric_only(w / "orig.json", 1.0)
    for name in ("bare.json", "orig.json"):
        data = json.loads((w / name).read_text())
        data["runs"] = 0
        write_json(w / name, data)
    result = run_verdict(w)
    assert result.returncode == 2
    assert "Traceback" not in result.stderr


def test_verdict_lists_a_missed_defect_even_when_a_rubric_item_shares_its_id(w):
    write_json(
        w / "bare.json",
        {"runs": 5, "recall": 0.0, "defect_hits": {"X1": 0}, "negative_findings": 0, "rubric_hits": {"X1": 5}},
    )
    write_json(
        w / "orig.json",
        {"runs": 5, "recall": 1.0, "defect_hits": {"X1": 5}, "negative_findings": 0, "rubric_hits": {"X1": 5}},
    )
    assert run_verdict(w).returncode == 0
    assert "X1: bare hit 0/5" in (w / "v.md").read_text().splitlines()


def test_verdict_writes_no_ledger(w):
    metrics(w / "bare.json", 0.0, 0, 0, 0)
    metrics(w / "orig.json", 0.8, 4, 4, 0)
    assert run_verdict(w).returncode == 0
    assert not list(w.glob("*.jsonl"))


def test_unknown_option_exits_2_and_help_exits_0():
    assert run_script(TALLY, "score", "--bogus").returncode == 2
    assert run_script(TALLY, "--help").returncode == 0
