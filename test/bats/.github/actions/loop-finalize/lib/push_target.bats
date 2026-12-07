#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-finalize/lib/push_target.sh
#
# Use cases:
# - sequential agent merges preserve earlier product-file commits on to.branch
# - merge conflicts fail closed without updating to.branch
# - merge conflicts and push rejections are redacted and recorded via failure_record_write
# - failure recording is skipped (still fail closed) when LOOP_FAILURE_FILE is unset
# - the landing merge commit carries no [skip ci] so PR checks run on the new head
# - a state file the finalize hook left modified in the trusted checkout survives the landing merge, even when to.branch carries another copy of it
# - identical agent and to.branch names are rejected
# - an agent branch missing on origin fails closed (resolved by target_tree_resolve) without updating to.branch
# - invalid branch names are rejected, including a leading dash that git would read as an option

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

PUSH_SCRIPT="$(bats_workspace_root)/.github/actions/loop-finalize/lib/push_target.sh"

push_target_git_setup() {
    PUSH_BARE="${BATS_TEST_TMPDIR}/origin.git"
    PUSH_WORK="${BATS_TEST_TMPDIR}/work"
    rm -rf "${PUSH_BARE}" "${PUSH_WORK}"
    mkdir -p "${PUSH_WORK}"
    bats_git_init_in_place "${PUSH_WORK}"
    git -C "${PUSH_WORK}" checkout -q -b main
    printf 'base\n' > "${PUSH_WORK}/shared.txt"
    git -C "${PUSH_WORK}" add shared.txt
    git -C "${PUSH_WORK}" commit -q -m "chore: seed"
    git -C "${PUSH_WORK}" checkout -q -b feature/pr-head
    git init -q --bare "${PUSH_BARE}"
    git -C "${PUSH_WORK}" remote add origin "${PUSH_BARE}"
    git -C "${PUSH_WORK}" push -q -u origin main
    git -C "${PUSH_WORK}" push -q -u origin feature/pr-head
}

push_target_run() {
    local github_output
    github_output="${BATS_TEST_TMPDIR}/github_output"
    : > "${github_output}"
    run env \
        AGENT_BRANCH="${AGENT_BRANCH}" \
        TO_BRANCH="${TO_BRANCH}" \
        GITHUB_TOKEN="test-token" \
        GITHUB_OUTPUT="${github_output}" \
        LOOP_FAILURE_FILE="${LOOP_FAILURE_FILE:-}" \
        bash -c "cd '${PUSH_WORK}' && bash '${PUSH_SCRIPT}'"
    PUSH_GITHUB_OUTPUT="${github_output}"
}

@test "push_target fails closed on merge conflict without updating to.branch" {
    push_target_git_setup

    git -C "${PUSH_WORK}" checkout -q feature/pr-head
    printf 'head-a\n' > "${PUSH_WORK}/conflict.txt"
    git -C "${PUSH_WORK}" add conflict.txt
    git -C "${PUSH_WORK}" commit -q -m "feat: head side"
    git -C "${PUSH_WORK}" push -q origin feature/pr-head

    git -C "${PUSH_WORK}" checkout -q -b loop/github-pr-revise/a feature/pr-head~
    printf 'agent-a\n' > "${PUSH_WORK}/conflict.txt"
    git -C "${PUSH_WORK}" add conflict.txt
    git -C "${PUSH_WORK}" commit -q -m "feat: agent side"
    git -C "${PUSH_WORK}" push -q -u origin loop/github-pr-revise/a

    before="$(git -C "${PUSH_BARE}" rev-parse refs/heads/feature/pr-head)"
    AGENT_BRANCH="loop/github-pr-revise/a"
    TO_BRANCH="feature/pr-head"
    push_target_run
    [ "$status" -eq 1 ]
    [[ $output == *"fail closed"* ]]
    after="$(git -C "${PUSH_BARE}" rev-parse refs/heads/feature/pr-head)"
    [ "${before}" = "${after}" ]
}

@test "push_target merge commit does not carry skip ci so PR checks run" {
    push_target_git_setup

    git -C "${PUSH_WORK}" checkout -q -b loop/github-pr-revise/ci origin/feature/pr-head
    printf 'fix\n' > "${PUSH_WORK}/ci.txt"
    git -C "${PUSH_WORK}" add ci.txt
    git -C "${PUSH_WORK}" commit -q -m "fix: ci revise"
    git -C "${PUSH_WORK}" push -q -u origin loop/github-pr-revise/ci

    AGENT_BRANCH="loop/github-pr-revise/ci"
    TO_BRANCH="feature/pr-head"
    push_target_run
    [ "$status" -eq 0 ]

    subject="$(git -C "${PUSH_BARE}" log -1 --format=%s refs/heads/feature/pr-head)"
    [[ ${subject} == "chore(loop): automated fix" ]]
    [[ ${subject} != *"[skip ci]"* ]]
}

@test "push_target preserves earlier product commits when a later agent merges" {
    push_target_git_setup

    git -C "${PUSH_WORK}" checkout -q -b loop/github-pr-revise/first origin/feature/pr-head
    printf 'first-fix\n' > "${PUSH_WORK}/first.txt"
    git -C "${PUSH_WORK}" add first.txt
    git -C "${PUSH_WORK}" commit -q -m "fix: first revise"
    git -C "${PUSH_WORK}" push -q -u origin loop/github-pr-revise/first

    AGENT_BRANCH="loop/github-pr-revise/first"
    TO_BRANCH="feature/pr-head"
    push_target_run
    [ "$status" -eq 0 ]
    grep -q '^pushed=true$' "${PUSH_GITHUB_OUTPUT}"

    git -C "${PUSH_WORK}" fetch -q origin
    git -C "${PUSH_WORK}" checkout -q -b loop/github-pr-revise/second origin/feature/pr-head
    printf 'second-fix\n' > "${PUSH_WORK}/second.txt"
    git -C "${PUSH_WORK}" add second.txt
    git -C "${PUSH_WORK}" commit -q -m "fix: second revise"
    git -C "${PUSH_WORK}" push -q -u origin loop/github-pr-revise/second

    AGENT_BRANCH="loop/github-pr-revise/second"
    TO_BRANCH="feature/pr-head"
    push_target_run
    [ "$status" -eq 0 ]

    git -C "${PUSH_WORK}" fetch -q origin
    git -C "${PUSH_WORK}" checkout -q -B feature/pr-head origin/feature/pr-head
    [ -f "${PUSH_WORK}/first.txt" ]
    [ -f "${PUSH_WORK}/second.txt" ]
    grep -q 'first-fix' "${PUSH_WORK}/first.txt"
    grep -q 'second-fix' "${PUSH_WORK}/second.txt"
}

@test "push_target fails closed when the agent branch is missing on origin" {
    local before
    push_target_git_setup
    before="$(git -C "${PUSH_BARE}" rev-parse feature/pr-head)"
    AGENT_BRANCH="loop/missing/1"
    TO_BRANCH="feature/pr-head"
    push_target_run
    [ "$status" -eq 1 ]
    [[ $output == *"cannot resolve origin/loop/missing/1"* ]]
    [ "$(git -C "${PUSH_BARE}" rev-parse feature/pr-head)" = "${before}" ]
}

@test "push_target rejects identical agent and to.branch names" {
    push_target_git_setup
    AGENT_BRANCH="feature/pr-head"
    TO_BRANCH="feature/pr-head"
    push_target_run
    [ "$status" -eq 1 ]
    [[ $output == *"must differ from to.branch"* ]]
}

@test "push_target rejects invalid branch names" {
    push_target_git_setup
    AGENT_BRANCH="loop/bad branch"
    TO_BRANCH="feature/pr-head"
    push_target_run
    [ "$status" -eq 1 ]
    [[ $output == *"invalid agent branch"* ]]
}

@test "push_target rejects a branch name with a leading dash" {
    push_target_git_setup
    AGENT_BRANCH="loop/ok"
    TO_BRANCH="--upload-pack=x"
    push_target_run
    [ "$status" -eq 1 ]
    [[ $output == *"invalid to.branch"* ]]
}

push_target_make_conflict() {
    local file="$1"
    git -C "${PUSH_WORK}" checkout -q feature/pr-head
    printf 'head-a\n' > "${PUSH_WORK}/${file}"
    git -C "${PUSH_WORK}" add "${file}"
    git -C "${PUSH_WORK}" commit -q -m "feat: head side"
    git -C "${PUSH_WORK}" push -q origin feature/pr-head

    git -C "${PUSH_WORK}" checkout -q -b loop/github-pr-revise/a feature/pr-head~
    printf 'agent-a\n' > "${PUSH_WORK}/${file}"
    git -C "${PUSH_WORK}" add "${file}"
    git -C "${PUSH_WORK}" commit -q -m "feat: agent side"
    git -C "${PUSH_WORK}" push -q -u origin loop/github-pr-revise/a
}

@test "push_target records a redacted merge conflict failure and redacts the printed output" {
    push_target_git_setup
    push_target_make_conflict "token=abcsecret.txt"

    AGENT_BRANCH="loop/github-pr-revise/a"
    TO_BRANCH="feature/pr-head"
    LOOP_FAILURE_FILE="${BATS_TEST_TMPDIR}/failure.json"
    push_target_run
    [ "$status" -eq 1 ]
    [[ $output == *"fail closed"* ]]
    [[ $output != *"abcsecret"* ]]
    [ "$(jq -r '.failure_stage' "${LOOP_FAILURE_FILE}")" = "finalize_push" ]
    [[ $(jq -r '.failure_message' "${LOOP_FAILURE_FILE}") == *"merge conflict"* ]]
    [[ $(jq -r '.failure_message' "${LOOP_FAILURE_FILE}") != *"abcsecret"* ]]
}

@test "push_target fails closed without a failure record when LOOP_FAILURE_FILE is unset" {
    push_target_git_setup
    push_target_make_conflict "conflict.txt"

    AGENT_BRANCH="loop/github-pr-revise/a"
    TO_BRANCH="feature/pr-head"
    unset LOOP_FAILURE_FILE
    push_target_run
    [ "$status" -eq 1 ]
    [[ $output == *"fail closed"* ]]
    [ ! -e "${BATS_TEST_TMPDIR}/failure.json" ]
}

@test "push_target records a push rejection and fails closed" {
    push_target_git_setup
    git -C "${PUSH_WORK}" checkout -q -b loop/github-pr-revise/p origin/feature/pr-head
    printf 'fix\n' > "${PUSH_WORK}/p.txt"
    git -C "${PUSH_WORK}" add p.txt
    git -C "${PUSH_WORK}" commit -q -m "fix: p"
    git -C "${PUSH_WORK}" push -q -u origin loop/github-pr-revise/p

    mkdir -p "${PUSH_BARE}/hooks"
    printf '#!/bin/sh\necho "rejected by hook x-access-token:abcsecret" >&2\nexit 1\n' > "${PUSH_BARE}/hooks/pre-receive"
    chmod +x "${PUSH_BARE}/hooks/pre-receive"

    before="$(git -C "${PUSH_BARE}" rev-parse refs/heads/feature/pr-head)"
    AGENT_BRANCH="loop/github-pr-revise/p"
    TO_BRANCH="feature/pr-head"
    LOOP_FAILURE_FILE="${BATS_TEST_TMPDIR}/failure.json"
    push_target_run
    [ "$status" -eq 1 ]
    [[ $output == *"push to feature/pr-head failed"* ]]
    [[ $output != *"abcsecret"* ]]
    [ "$(jq -r '.failure_stage' "${LOOP_FAILURE_FILE}")" = "finalize_push" ]
    [[ $(jq -r '.failure_message' "${LOOP_FAILURE_FILE}") != *"abcsecret"* ]]
    after="$(git -C "${PUSH_BARE}" rev-parse refs/heads/feature/pr-head)"
    [ "${before}" = "${after}" ]
}

@test "push_target keeps a state file the finalize hook modified, even when to.branch carries another copy" {
    push_target_git_setup

    # to.branch (the PR head) carries an older copy of the ledger than the trusted checkout (main)
    git -C "${PUSH_WORK}" checkout -q feature/pr-head
    mkdir -p "${PUSH_WORK}/.loop"
    printf 'ledger-old\n' > "${PUSH_WORK}/.loop/ledger.json"
    git -C "${PUSH_WORK}" add .loop/ledger.json
    git -C "${PUSH_WORK}" commit -q -m "chore: old ledger"
    git -C "${PUSH_WORK}" push -q origin feature/pr-head

    git -C "${PUSH_WORK}" checkout -q -b loop/github-pr-revise/ledger origin/feature/pr-head
    printf 'fix\n' > "${PUSH_WORK}/fix.txt"
    git -C "${PUSH_WORK}" add fix.txt
    git -C "${PUSH_WORK}" commit -q -m "fix: agent"
    git -C "${PUSH_WORK}" push -q -u origin loop/github-pr-revise/ledger

    git -C "${PUSH_WORK}" checkout -q main
    mkdir -p "${PUSH_WORK}/.loop"
    printf 'ledger-main\n' > "${PUSH_WORK}/.loop/ledger.json"
    git -C "${PUSH_WORK}" add .loop/ledger.json
    git -C "${PUSH_WORK}" commit -q -m "chore: main ledger"
    # the finalize hook rewrites the ledger in the working tree (uncommitted)
    printf 'ledger-hook\n' > "${PUSH_WORK}/.loop/ledger.json"

    AGENT_BRANCH="loop/github-pr-revise/ledger"
    TO_BRANCH="feature/pr-head"
    push_target_run
    [ "$status" -eq 0 ]
    [ "$(git -C "${PUSH_BARE}" show refs/heads/feature/pr-head:fix.txt)" = "fix" ]
    [ "$(git -C "${PUSH_BARE}" show refs/heads/feature/pr-head:.loop/ledger.json)" = "ledger-old" ]
    [ "$(cat "${PUSH_WORK}/.loop/ledger.json")" = "ledger-hook" ]
    [ "$(git -C "${PUSH_WORK}" rev-parse --abbrev-ref HEAD)" = "main" ]
}
