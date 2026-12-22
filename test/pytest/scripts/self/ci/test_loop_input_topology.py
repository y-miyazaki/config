"""Tests for scripts/self/ci/loop_input_topology.py

- The repository passes the gate and prints one table row per declared caller input of ci-loop-caller
- Every level-dependent input, delivery and level reach detect from ci-loop-caller
- A caller input with no decision-table entry fails the gate
- A level-dependent input, delivery or level missing from the detect step fails the gate
- A decision-table entry that names no caller input fails the gate
- A missing repository root argument is a usage error
"""

from __future__ import annotations

import re
import shutil
from pathlib import Path

import pytest
from helpers import ROOT, run_script

SCRIPT = "scripts/self/ci/loop_input_topology.py"
CALLER = ".github/workflows/ci-loop-caller.yaml"
LEVEL_KEYS = [
    "agent_edit_allowlist",
    "agent_edit_denylist",
    "agent_edit_target",
    "agent_unchanged_verdict",
    "delivery",
    "finalize_label_allowlist",
    "finalize_script",
    "level",
]


@pytest.fixture
def fixture(tmp_path: Path) -> Path:
    repo = tmp_path / "repo"
    shutil.copytree(ROOT / ".github", repo / ".github")
    return repo


def reusable_inputs(path: Path) -> list[str]:
    """Declared workflow_call input names of the caller workflow."""
    names, inside = [], False
    for line in path.read_text().splitlines():
        if line.startswith("    inputs:"):
            inside = True
        elif inside and re.match(r"    [a-z]", line):
            break
        elif inside and (m := re.match(r"      ([a-zA-Z0-9_]+):", line)):
            names.append(m.group(1))
    return sorted(set(names))


def gate(root: Path):
    result = run_script(SCRIPT, str(root))
    return result.returncode, result.stdout + result.stderr


def edit(path: Path, transform) -> None:
    path.write_text("\n".join(transform(path.read_text().splitlines())) + "\n")


def test_fails_when_a_caller_input_has_no_decision_table_entry(fixture: Path) -> None:
    extra = [
        "      zz_unannotated:",
        '        default: ""',
        '        description: "fixture"',
        "        required: false",
        "        type: string",
    ]
    edit(
        fixture / CALLER,
        lambda lines: [x for line in lines for x in ((*extra, line) if line == "      agent_branch_prefix:" else (line,))],
    )
    assert "      zz_unannotated:" in (fixture / CALLER).read_text()
    status, output = gate(fixture)
    assert status != 0
    assert "no decision-table entry: zz_unannotated" in output


def test_fails_when_a_decision_table_entry_names_no_caller_input(fixture: Path) -> None:
    def drop_input(lines: list[str]) -> list[str]:
        kept, skip = [], False
        for line in lines:
            if line == "      trigger_comment_ack:":
                skip = True
                continue
            if skip and (re.fullmatch(r"      [a-z_]+:", line) or re.match(r"    [a-z]", line)):
                skip = False
            if not skip:
                kept.append(line)
        return kept

    edit(fixture / CALLER, drop_input)
    assert "      trigger_comment_ack:" not in (fixture / CALLER).read_text()
    status, output = gate(fixture)
    assert status != 0
    assert "decision-table entry names no caller input: trigger_comment_ack" in output


@pytest.mark.parametrize("key", LEVEL_KEYS)
def test_fails_when_a_level_dependent_input_does_not_reach_branch_detect(fixture: Path, key: str) -> None:
    def drop_detect_with(lines: list[str]) -> list[str]:
        kept, inside = [], False
        for line in lines:
            if "/.github/actions/loop-detect@" in line:
                inside = True
            if inside and line.startswith("      - name:"):
                inside = False
            if inside and line.startswith(f"          {key}:"):
                continue
            kept.append(line)
        return kept

    edit(fixture / CALLER, drop_detect_with)
    assert f"          {key}: ${{{{ inputs.{key} }}}}" not in (fixture / CALLER).read_text()
    status, output = gate(fixture)
    assert status != 0
    assert f"{key} does not reach detect from ci-loop-caller.yaml" in output


def test_passes_on_the_repository_with_one_row_per_caller_input() -> None:
    inputs = reusable_inputs(ROOT / CALLER)
    assert len(inputs) >= 45
    status, output = gate(ROOT)
    assert status == 0
    rows = [line for line in output.splitlines() if line.startswith("| `")]
    assert len(rows) == len(inputs)
    for name in inputs:
        assert any(row.startswith(f"| `{name}` |") for row in rows), name


def test_reports_every_level_dependent_input_reaching_detect() -> None:
    status, output = gate(ROOT)
    assert status == 0
    rows = {line.split("`")[1]: line for line in output.splitlines() if line.startswith("| `")}
    for key in LEVEL_KEYS:
        assert "| はい |" in rows[key], key


def test_rejects_a_missing_repository_root() -> None:
    result = run_script(SCRIPT)
    assert result.returncode == 2
    assert "usage:" in result.stdout + result.stderr
