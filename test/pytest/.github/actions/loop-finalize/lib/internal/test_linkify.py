"""Tests for .github/actions/loop-finalize/lib/internal/linkify.py

- --tracked links tracked paths in code spans and plain text
- --tracked turns #L and :N suffixes into line anchors
- --tracked links a bare file name only when it is unique
- --tracked leaves untracked paths, links, URLs, comments, and fences alone
- --tracked is a no-op without a repository, a ref, or tracked files
"""

from __future__ import annotations

import subprocess
from pathlib import Path

import pytest
from helpers import run_script

LINKIFY = ".github/actions/loop-finalize/lib/internal/linkify.py"
GIT_VARS = ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES")
NULL_REF = "0" * 40


def git(repo: Path, *args: str) -> str:
    return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True, check=True).stdout.strip()


@pytest.fixture
def repo(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    for var in GIT_VARS:
        monkeypatch.delenv(var, raising=False)
    monkeypatch.setenv("GITHUB_REPOSITORY", "o/r")
    monkeypatch.setenv("GITHUB_SERVER_URL", "https://github.com")
    repo = tmp_path / "repo"
    for rel in ("docs/specs/design.md", "lib/created_by.sh", "lib/dup.sh", "other/dup.sh"):
        (repo / rel).parent.mkdir(parents=True, exist_ok=True)
        (repo / rel).touch()
    git(repo, "init", "-q")
    git(repo, "config", "user.email", "test@example.com")
    git(repo, "config", "user.name", "test")
    git(repo, "add", "-A")
    git(repo, "commit", "-q", "-m", "files")
    return repo


@pytest.fixture
def ref(repo: Path) -> str:
    return git(repo, "rev-parse", "HEAD")


def linkify(repo: Path, text: str, ref: str, env: dict[str, str] | None = None) -> subprocess.CompletedProcess:
    return run_script(LINKIFY, "--tracked", "--ref", ref, cwd=repo, env=env, input_text=text + "\n")


def test_links_tracked_paths_in_code_spans_and_plain_text(repo: Path, ref: str) -> None:
    result = linkify(repo, "See `docs/specs/design.md` and docs/specs/design.md.", ref)
    assert result.returncode == 0
    link = f"[docs/specs/design.md](https://github.com/o/r/blob/{ref}/docs/specs/design.md)"
    assert f"{link} and" in result.stdout
    assert f"{link}." in result.stdout


def test_turns_line_suffixes_into_anchors(repo: Path, ref: str) -> None:
    out = linkify(repo, "at lib/created_by.sh#L12-L20 and `lib/created_by.sh:7`", ref).stdout
    assert f"/blob/{ref}/lib/created_by.sh#L12-L20)" in out
    assert f"/blob/{ref}/lib/created_by.sh#L7)" in out


def test_links_a_bare_file_name_only_when_it_is_unique(repo: Path, ref: str) -> None:
    out = linkify(repo, "created_by.sh and dup.sh", ref).stdout
    assert f"[created_by.sh](https://github.com/o/r/blob/{ref}/lib/created_by.sh)" in out
    assert out.endswith(" and dup.sh\n")


def test_leaves_untracked_paths_links_urls_comments_and_fences_alone(repo: Path, ref: str) -> None:
    text = (
        "<!-- docs/specs/design.md -->\nmissing/file.md and [x](docs/specs/design.md)\n"
        "https://example.com/docs/specs/design.md\n```\ndocs/specs/design.md\n```\n`run docs/specs/design.md now`"
    )
    result = linkify(repo, text, ref)
    assert result.returncode == 0
    assert result.stdout == text + "\n"


@pytest.mark.parametrize(
    ("ref_kind", "env"),
    [("head", {"GITHUB_REPOSITORY": ""}), ("empty", None), ("untracked", None)],
    ids=["no-repository", "no-ref", "no-tracked-files"],
)
def test_is_a_no_op_without_a_repository_a_ref_or_tracked_files(repo: Path, ref: str, ref_kind: str, env) -> None:
    use_ref = {"head": ref, "empty": "", "untracked": NULL_REF}[ref_kind]
    assert linkify(repo, "docs/specs/design.md", use_ref, env).stdout == "docs/specs/design.md\n"
