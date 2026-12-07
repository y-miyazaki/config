#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-execute/lib/internal/paths.sh paths_list_non_loop_branch_files
#
# Use cases:
# - clean worktree with commits ahead of base counts as branch changes
# - only .loop/ files vs base do not count
# - HEAD identical to base is empty
# - a rename lists both the old and the new path
# - non-ASCII paths are listed unquoted; an unsafe path name lists nothing

bats_require_minimum_version 1.5.0

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    # shellcheck disable=SC1091
    bats_source_rel ".github/actions/loop-execute/lib/internal/_init.sh"
    WORK="${BATS_TEST_TMPDIR}/work"
    ORIGIN="${BATS_TEST_TMPDIR}/origin.git"
    rm -rf "${WORK}" "${ORIGIN}"
    mkdir -p "${WORK}"
    bats_git_init_in_place "${WORK}"
    git -C "${WORK}" checkout -q -b main
    printf 'base\n' > "${WORK}/tracked.txt"
    bats_git_commit "${WORK}" "chore: init" tracked.txt
    git init -q --bare "${ORIGIN}"
    git -C "${WORK}" remote add origin "${ORIGIN}"
    git -C "${WORK}" push -q -u origin main
}

@test "paths_list_non_loop_branch_files is empty when HEAD matches origin/base" {
    run paths_list_non_loop_branch_files "${WORK}" "main"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "paths_list_non_loop_branch_files lists committed files ahead of base with a clean worktree" {
    git -C "${WORK}" checkout -q -b feature
    printf 'changed\n' > "${WORK}/tracked.txt"
    bats_git_commit "${WORK}" "fix: change tracked" tracked.txt
    run paths_list_non_loop_branch_files "${WORK}" "main"
    [ "$status" -eq 0 ]
    [[ $output == *"tracked.txt"* ]]
}

@test "paths_list_non_loop_branch_files ignores .loop-only commits vs base" {
    git -C "${WORK}" checkout -q -b feature
    mkdir -p "${WORK}/.loop"
    printf '{}\n' > "${WORK}/.loop/state.json"
    bats_git_commit "${WORK}" "chore(loop): state" .loop/state.json
    run paths_list_non_loop_branch_files "${WORK}" "main"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "paths_list_non_loop_branch_files lists both paths of a rename" {
    printf 'hunter2\n' > "${WORK}/secrets.txt" # pragma: allowlist secret
    bats_git_commit "${WORK}" "chore: add secrets file" secrets.txt
    git -C "${WORK}" push -q origin main
    git -C "${WORK}" checkout -q -b feature
    mkdir -p "${WORK}/docs"
    git -C "${WORK}" mv secrets.txt docs/notes.txt
    bats_git_commit "${WORK}" "refactor: rename secrets file"
    run paths_list_non_loop_branch_files "${WORK}" "main"
    [ "$status" -eq 0 ]
    [[ $output == *"secrets.txt"* ]]
    [[ $output == *"docs/notes.txt"* ]]
}

@test "paths_list_non_loop_branch_files lists non-ASCII paths of a rename unquoted" {
    printf 'hunter2\n' > "${WORK}/secrets-é.txt" # pragma: allowlist secret
    bats_git_commit "${WORK}" "chore: add secrets file"
    git -C "${WORK}" push -q origin main
    git -C "${WORK}" checkout -q -b feature
    mkdir -p "${WORK}/dé"
    git -C "${WORK}" mv secrets-é.txt dé/notes.txt
    bats_git_commit "${WORK}" "refactor: rename secrets file"
    run paths_list_non_loop_branch_files "${WORK}" "main"
    [ "$status" -eq 0 ]
    [ "$output" = $'dé/notes.txt\nsecrets-é.txt' ]
}

@test "paths_list_non_loop_branch_files lists nothing and logs an error for an unsafe path name" {
    git -C "${WORK}" checkout -q -b feature
    printf 'x\n' > "${WORK}/a\"b.txt"
    bats_git_commit "${WORK}" "feat: quoted name"
    run --separate-stderr paths_list_non_loop_branch_files "${WORK}" "main"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    [[ $stderr == *"unsafe characters in changed path"* ]]
    [[ $stderr == *"::error::"* ]]
}
