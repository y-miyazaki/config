#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-detect/lib/internal/branches.sh

# Use cases:
# - branches_match_pattern list mode requires exact match
# - branches_match_pattern glob mode matches release/*
# - branches_match_pattern regex mode matches extended regex
# - branches_resolve_integration yields no branches when patterns are empty (no state_branch fallback)
# - branches_resolve_integration list mode uses patterns as-is
# - branches_list_remote lists remote branches without the origin/HEAD alias

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-detect/lib/internal/_init.sh"
}

@test "branches_match_pattern list mode requires exact match" {
    DETECT_BRANCH_MATCH_MODE="list"

    run branches_match_pattern "main" "main"
    [ "$status" -eq 0 ]

    run branches_match_pattern "main" "mai"
    [ "$status" -ne 0 ]
}

@test "branches_match_pattern glob mode matches release/*" {
    DETECT_BRANCH_MATCH_MODE="glob"

    run branches_match_pattern "release/1.0" "release/*"
    [ "$status" -eq 0 ]

    run branches_match_pattern "main" "release/*"
    [ "$status" -ne 0 ]
}

@test "branches_match_pattern regex mode matches extended regex" {
    DETECT_BRANCH_MATCH_MODE="regex"

    run branches_match_pattern "release/1.2.3" '^release/[0-9.]+$'
    [ "$status" -eq 0 ]

    run branches_match_pattern "feature/x" '^release/[0-9.]+$'
    [ "$status" -ne 0 ]
}

@test "branches_resolve_integration yields no branches when patterns are empty" {
    local mode checked=0

    STATE_BRANCH="main"
    for mode in list glob regex; do
        DETECT_BRANCH_MATCH_MODE="${mode}"
        INTEGRATION_BRANCHES=("stale")

        branches_resolve_integration ""

        [ "${#INTEGRATION_BRANCHES[@]}" -eq 0 ]
        checked=$((checked + 1))
    done
    [ "${checked}" -eq 3 ]
}

@test "branches_resolve_integration list mode uses patterns as-is" {
    DETECT_BRANCH_MATCH_MODE="list"
    INTEGRATION_BRANCHES=()

    branches_resolve_integration "main,develop"

    [ "${#INTEGRATION_BRANCHES[@]}" -eq 2 ]
    [ "${INTEGRATION_BRANCHES[0]}" = "main" ]
    [ "${INTEGRATION_BRANCHES[1]}" = "develop" ]
}

@test "branches_list_remote lists remote branches without the origin/HEAD alias" {
    local remote="${BATS_TEST_TMPDIR}/remote" work="${BATS_TEST_TMPDIR}/work"
    bats_git_fresh_repo "${remote}"
    bats_git_cmd -C "${remote}" checkout -q -b main
    printf 'x\n' > "${remote}/a"
    bats_git_commit "${remote}" init
    bats_git_cmd -C "${remote}" branch release/1.0
    bats_git_cmd clone -q "${remote}" "${work}"
    git -C "${work}" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main

    list_in_work() { cd "${work}" && branches_list_remote; }
    run list_in_work
    [ "$status" -eq 0 ]
    [ "$output" = $'main\nrelease/1.0' ]
}
