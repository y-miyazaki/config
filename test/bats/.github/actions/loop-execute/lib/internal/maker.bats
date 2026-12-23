#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154
bats_require_minimum_version 1.5.0

# Tests for .github/actions/loop-execute/lib/internal/maker.sh
#
# Use cases:
# - maker_commit_worktree_if_needed returns 0 for a commit, 1 for a clean tree and 2 when git fails
# - maker_harvest_workspace_into_worktree copies modified files from GITHUB_WORKSPACE
# - maker_harvest_workspace_into_worktree copies files inside a new untracked directory
# - maker_harvest_workspace_into_worktree copies a non-ASCII file name and a name containing an arrow
# - maker_harvest_workspace_into_worktree deletes paths removed in GITHUB_WORKSPACE
# - maker_harvest_workspace_into_worktree keeps the source file of a copy
# - maker_harvest_workspace_into_worktree harvests a renamed file instead of failing
# - maker_harvest_workspace_into_worktree harvests a path again only when the workspace copy changed
# - maker_harvest_workspace_into_worktree is a no-op when workspace equals worktree

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-execute/lib/internal/_init.sh"
}

@test "maker_commit_worktree_if_needed returns 0 for a commit, 1 for a clean tree and 2 when git fails" {
    local head

    WORKTREE_PATH="${BATS_TEST_TMPDIR}/wt-commit"
    bats_git_fresh_repo "${WORKTREE_PATH}"
    printf 'orig\n' > "${WORKTREE_PATH}/foo.txt"
    bats_git_commit "${WORKTREE_PATH}" "init"
    run maker_commit_worktree_if_needed "msg"
    [ "$status" -eq 1 ]

    printf 'edited\n' > "${WORKTREE_PATH}/foo.txt"
    head="$(bats_git_cmd -C "${WORKTREE_PATH}" rev-parse HEAD)"
    : > "${WORKTREE_PATH}/.git/index.lock"
    run maker_commit_worktree_if_needed "msg"
    [ "$status" -eq 2 ]
    [ "$(bats_git_cmd -C "${WORKTREE_PATH}" rev-parse HEAD)" = "${head}" ]

    rm -f "${WORKTREE_PATH}/.git/index.lock"
    run maker_commit_worktree_if_needed "msg"
    [ "$status" -eq 0 ]
    [ "$(bats_git_cmd -C "${WORKTREE_PATH}" rev-parse HEAD)" != "${head}" ]
}

@test "maker_harvest_workspace_into_worktree copies modified files from GITHUB_WORKSPACE" {
    local ws wt

    ws="${BATS_TEST_TMPDIR}/ws-copy"
    wt="${BATS_TEST_TMPDIR}/wt-copy"
    bats_git_fresh_repo "${ws}"
    bats_git_fresh_repo "${wt}"
    printf 'orig\n' > "${ws}/foo.txt"
    printf 'orig\n' > "${wt}/foo.txt"
    bats_git_commit "${ws}" "init"
    bats_git_commit "${wt}" "init"
    printf 'edited\n' > "${ws}/foo.txt"
    printf 'new\n' > "${ws}/added.txt"

    GITHUB_WORKSPACE="${ws}"
    WORKTREE_PATH="${wt}"
    maker_harvest_workspace_into_worktree
    [[ "$(cat "${wt}/foo.txt")" == "edited" ]]
    [[ "$(cat "${wt}/added.txt")" == "new" ]]
}

@test "maker_harvest_workspace_into_worktree copies files inside a new untracked directory" {
    local ws wt

    ws="${BATS_TEST_TMPDIR}/ws-newdir"
    wt="${BATS_TEST_TMPDIR}/wt-newdir"
    bats_git_fresh_repo "${ws}"
    bats_git_fresh_repo "${wt}"
    printf 'orig\n' > "${ws}/foo.txt"
    printf 'orig\n' > "${wt}/foo.txt"
    bats_git_commit "${ws}" "init"
    bats_git_commit "${wt}" "init"
    mkdir -p "${ws}/docs/new-guide"
    printf 'guide\n' > "${ws}/docs/new-guide/a.md"

    GITHUB_WORKSPACE="${ws}"
    WORKTREE_PATH="${wt}"
    maker_harvest_workspace_into_worktree
    [[ "$(cat "${wt}/docs/new-guide/a.md")" == "guide" ]]
}

@test "maker_harvest_workspace_into_worktree copies a non-ASCII file name and a name containing an arrow" {
    local ws wt

    ws="${BATS_TEST_TMPDIR}/ws-utf8"
    wt="${BATS_TEST_TMPDIR}/wt-utf8"
    bats_git_fresh_repo "${ws}"
    bats_git_fresh_repo "${wt}"
    printf 'orig\n' > "${ws}/foo.txt"
    printf 'orig\n' > "${wt}/foo.txt"
    bats_git_commit "${ws}" "init"
    bats_git_commit "${wt}" "init"
    printf 'jp\n' > "${ws}/日本語メモ.md"
    printf 'arrow\n' > "${ws}/a -> b.txt"

    GITHUB_WORKSPACE="${ws}"
    WORKTREE_PATH="${wt}"
    run maker_harvest_workspace_into_worktree
    [ "$status" -eq 0 ]
    [ "$(cat "${wt}/日本語メモ.md")" = "jp" ]
    [ "$(cat "${wt}/a -> b.txt")" = "arrow" ]
}

@test "maker_harvest_workspace_into_worktree deletes paths removed in GITHUB_WORKSPACE" {
    local ws wt

    ws="${BATS_TEST_TMPDIR}/ws-del"
    wt="${BATS_TEST_TMPDIR}/wt-del"
    bats_git_fresh_repo "${ws}"
    bats_git_fresh_repo "${wt}"
    printf 'gone\n' > "${ws}/gone.txt"
    printf 'gone\n' > "${wt}/gone.txt"
    bats_git_commit "${ws}" "init"
    bats_git_commit "${wt}" "init"
    rm -f "${ws}/gone.txt"

    GITHUB_WORKSPACE="${ws}"
    WORKTREE_PATH="${wt}"
    maker_harvest_workspace_into_worktree
    [[ ! -e "${wt}/gone.txt" ]]
}

@test "maker_harvest_workspace_into_worktree keeps the source file of a copy" {
    local ws wt

    ws="${BATS_TEST_TMPDIR}/ws-copy"
    wt="${BATS_TEST_TMPDIR}/wt-copy"
    bats_git_fresh_repo "${ws}"
    bats_git_fresh_repo "${wt}"
    printf 'line1\nline2\nline3\nline4\nline5\n' > "${ws}/src.txt"
    printf 'line1\nline2\nline3\nline4\nline5\n' > "${wt}/src.txt"
    bats_git_commit "${ws}" "init"
    bats_git_commit "${wt}" "init"
    printf 'line1\nline2\nline3\nline4\nline5\nextra\n' > "${ws}/src.txt"
    printf 'line1\nline2\nline3\nline4\nline5\n' > "${ws}/copy.txt"
    bats_git_cmd -C "${ws}" add src.txt copy.txt

    GITHUB_WORKSPACE="${ws}"
    WORKTREE_PATH="${wt}"
    export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=status.renames GIT_CONFIG_VALUE_0=copies
    run bats_git_cmd -C "${ws}" status --porcelain
    [[ $output == *"C  src.txt -> copy.txt"* ]]
    run maker_harvest_workspace_into_worktree
    [ "$status" -eq 0 ]
    [ -e "${wt}/src.txt" ]
    [ -e "${wt}/copy.txt" ]
}

@test "maker_harvest_workspace_into_worktree harvests a renamed file instead of failing" {
    # Regression guard: `git status --porcelain` renders a rename as a single
    # "R  old -> new" line. Treating that whole string as one literal path
    # made harvest fail outright instead of copying the rename.
    local ws wt

    ws="${BATS_TEST_TMPDIR}/ws-rename"
    wt="${BATS_TEST_TMPDIR}/wt-rename"
    bats_git_fresh_repo "${ws}"
    bats_git_fresh_repo "${wt}"
    printf 'content\n' > "${ws}/old.txt"
    printf 'content\n' > "${wt}/old.txt"
    bats_git_commit "${ws}" "init"
    bats_git_commit "${wt}" "init"
    bats_git_cmd -C "${ws}" mv old.txt new.txt

    GITHUB_WORKSPACE="${ws}"
    WORKTREE_PATH="${wt}"
    run maker_harvest_workspace_into_worktree
    [ "$status" -eq 0 ]
    [[ "$(cat "${wt}/new.txt")" == "content" ]]
    [[ ! -e "${wt}/old.txt" ]]
}

@test "maker_harvest_workspace_into_worktree harvests a path again only when the workspace copy changed" {
    local ws wt

    ws="${BATS_TEST_TMPDIR}/ws-retry"
    wt="${BATS_TEST_TMPDIR}/wt-retry"
    bats_git_fresh_repo "${ws}"
    bats_git_fresh_repo "${wt}"
    printf 'orig\n' > "${ws}/foo.txt"
    printf 'orig\n' > "${wt}/foo.txt"
    printf 'gone\n' > "${ws}/gone.txt"
    printf 'gone\n' > "${wt}/gone.txt"
    bats_git_commit "${ws}" "init"
    bats_git_commit "${wt}" "init"
    printf 'attempt one\n' > "${ws}/foo.txt"
    rm -f "${ws}/gone.txt"

    GITHUB_WORKSPACE="${ws}"
    WORKTREE_PATH="${wt}"
    maker_harvest_workspace_into_worktree
    [ "$(cat "${wt}/foo.txt")" = "attempt one" ]
    [ ! -e "${wt}/gone.txt" ]

    # Attempt 2 fixed both in the worktree; the leftovers of attempt 1 must not overwrite that.
    printf 'fixed\n' > "${wt}/foo.txt"
    printf 'restored\n' > "${wt}/gone.txt"
    maker_harvest_workspace_into_worktree
    [ "$(cat "${wt}/foo.txt")" = "fixed" ]
    [ "$(cat "${wt}/gone.txt")" = "restored" ]

    printf 'attempt three edit\n' > "${ws}/foo.txt"
    maker_harvest_workspace_into_worktree
    [ "$(cat "${wt}/foo.txt")" = "attempt three edit" ]
}

@test "maker_harvest_workspace_into_worktree is a no-op when workspace equals worktree" {
    local wt

    wt="${BATS_TEST_TMPDIR}/wt-same"
    bats_git_fresh_repo "${wt}"
    printf 'keep\n' > "${wt}/keep.txt"
    bats_git_commit "${wt}" "init"
    printf 'dirty\n' > "${wt}/keep.txt"

    GITHUB_WORKSPACE="${wt}"
    WORKTREE_PATH="${wt}"
    maker_harvest_workspace_into_worktree
    [[ "$(cat "${wt}/keep.txt")" == "dirty" ]]
}
