"""Tests for scripts/lib/yaml_map_order.py

- check passes when inputs / permissions / with blocks are alphabetically ordered (hyphenated keys included)
- check fails with exit 1 and names the block when inputs, env, with or permissions keys are out of order
- check covers every key after a quoted key, and values that contain a colon do not end a block early
- fix reorders map keys (quoted keys included) so a later check passes
- fix keeps the file mode and leaves no temporary files behind
"""

from __future__ import annotations

from pathlib import Path

import pytest
from helpers import run_script

CHECKER = "scripts/lib/yaml_map_order.py"

INPUTS_UNSORTED = "on:\n  workflow_call:\n    inputs:\n      zebra:\n        type: string\n      alpha:\n        type: string\n"


def write(tmp_path: Path, text: str) -> Path:
    path = tmp_path / "f.yml"
    path.write_text(text)
    return path


def check(path: Path):
    return run_script(CHECKER, "check", str(path))


@pytest.mark.parametrize(
    "text",
    [
        "on:\n  workflow_call:\n    inputs:\n      alpha:\n        type: string\n      beta:\n        type: string\n",
        "permissions:\n  contents: read\n  id-token: write\n  pull-requests: write\n",
        "jobs:\n  a:\n    steps:\n      - uses: x\n        with:\n          alpha: http://host:80/path\n          beta: 2\n",
    ],
    ids=["sorted-inputs", "sorted-hyphenated-permissions", "value-with-colon"],
)
def test_check_passes_on_ordered_blocks(tmp_path: Path, text: str) -> None:
    assert check(write(tmp_path, text)).returncode == 0


@pytest.mark.parametrize(
    ("text", "block"),
    [
        (INPUTS_UNSORTED, "inputs"),
        (
            'jobs:\n  test:\n    runs-on: ubuntu-latest\n    env:\n      ZEBRA: "1"\n      ALPHA: "2"\n'
            "    steps:\n      - run: echo ok\n",
            "env",
        ),
        (
            "jobs:\n  test:\n    runs-on: ubuntu-latest\n    steps:\n      - uses: actions/checkout@v4\n"
            '      - uses: ./.github/actions/example\n        with:\n          zebra: "1"\n          alpha: "2"\n',
            "with",
        ),
        ("permissions:\n  pull-requests: write\n  contents: read\n  id-token: write\n", "permissions"),
        (
            'jobs:\n  a:\n    steps:\n      - uses: x\n        with:\n          alpha: 1\n          "quoted-key": 2\n'
            "          zeta: 3\n          beta: 4\n",
            "with",
        ),
    ],
    ids=["inputs", "env", "with", "hyphenated-permissions", "keys-after-quoted-key"],
)
def test_check_fails_and_names_the_unordered_block(tmp_path: Path, text: str, block: str) -> None:
    result = check(write(tmp_path, text))
    assert result.returncode == 1
    assert f"{block} block keys not alphabetically ordered" in result.stdout + result.stderr


def test_fix_reorders_map_keys_and_check_passes_afterward(tmp_path: Path) -> None:
    path = write(tmp_path, INPUTS_UNSORTED)
    assert run_script(CHECKER, "fix", str(path)).returncode == 0
    assert check(path).returncode == 0
    keys = [line.strip().rstrip(":") for line in path.read_text().splitlines() if line.startswith("      ") and line[6] != " "]
    assert keys == ["alpha", "zebra"]


def test_fix_sorts_a_block_that_contains_quoted_keys_and_check_passes_afterward(tmp_path: Path) -> None:
    path = write(
        tmp_path,
        'jobs:\n  a:\n    steps:\n      - uses: x\n        with:\n          zeta: 1\n          "quoted-key": 2\n          alpha: 3\n',
    )
    assert run_script(CHECKER, "fix", str(path)).returncode == 0
    assert check(path).returncode == 0
    assert path.read_text().splitlines()[-3:] == ["          alpha: 3", '          "quoted-key": 2', "          zeta: 1"]


def test_fix_keeps_the_file_mode_and_leaves_no_temporary_files_behind(tmp_path: Path) -> None:
    path = tmp_path / "mode.yml"
    path.write_text("jobs:\n  a:\n    steps:\n      - uses: x\n        with:\n          zeta: 1\n          alpha: 2\n")
    path.chmod(0o640)
    assert run_script(CHECKER, "fix", str(path)).returncode == 0
    assert path.stat().st_mode & 0o777 == 0o640
    assert [p.name for p in tmp_path.iterdir()] == ["mode.yml"]
