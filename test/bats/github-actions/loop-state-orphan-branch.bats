#!/usr/bin/env bats

# Tests for .github/actions/loop-finalize/lib/write_state.sh, .github/actions/loop-run-log/lib/run.sh, .github/actions/loop-state-promote/lib/run.sh
#
# Use cases:
# - each action writes to a state branch that shares no history with main and holds only .loop/, from a checkout of main
# - a finalize ledger written into the checkout of main is committed to that branch, and nothing else is
# - main and its files are never changed on the remote

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

ACTIONS="$(bats_workspace_root)/.github/actions"

setup() {
    BARE="${BATS_TEST_TMPDIR}/origin.git"
    WORK="${BATS_TEST_TMPDIR}/work"
    local seed="${BATS_TEST_TMPDIR}/seed"
    git init -q --bare "${BARE}"
    mkdir -p "${seed}/scripts"
    bats_git_init_in_place "${seed}"
    git -C "${seed}" checkout -q -b main
    printf 'code\n' > "${seed}/scripts/tool.sh"
    bats_git_commit "${seed}" "chore: code" scripts/tool.sh
    git -C "${seed}" remote add origin "${BARE}"
    git -C "${seed}" push -q origin main
    git -C "${seed}" checkout -q --orphan loop-state
    git -C "${seed}" rm -rfq .
    mkdir -p "${seed}/.loop"
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha","pending":{"sha":"newsha","pr":42}}}}' \
        > "${seed}/.loop/state-test.json"
    printf '# Loop Run Log\n' > "${seed}/.loop/loop-run-log.md"
    printf '{"entries":[]}\n' > "${seed}/.loop/state-test-ledger.json"
    bats_git_commit "${seed}" "chore: state" .loop
    git -C "${seed}" push -q origin loop-state
    # The job checks out main only, like actions/checkout with its default depth
    mkdir -p "${WORK}"
    bats_git_init_in_place "${WORK}"
    git -C "${WORK}" remote add origin "file://${BARE}"
    git -C "${WORK}" fetch -q --depth=1 origin +refs/heads/main:refs/remotes/origin/main
    git -C "${WORK}" checkout -q -B main refs/remotes/origin/main
    MAIN_SHA="$(git --git-dir="${BARE}" rev-parse main)"
}

# run_action SCRIPT VAR=VALUE...: run an action script in the checkout of main
run_action() {
    local script="$1"
    shift
    : > "${BATS_TEST_TMPDIR}/output"
    run bash -c "cd '${WORK}' && $(printf '%q ' env GITHUB_TOKEN=test-token STATE_BRANCH=loop-state GITHUB_REPOSITORY=test/repo \
        GITHUB_RUN_ID=1 GITHUB_RUN_ATTEMPT=1 GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/output" "$@") bash '${ACTIONS}/${script}'"
}

# assert_only_loop_state: the state branch got one commit and holds only .loop/, and main is untouched
assert_only_loop_state() {
    [ "$(git --git-dir="${BARE}" rev-list --count loop-state)" -eq 2 ]
    [ "$(git --git-dir="${BARE}" ls-tree --name-only loop-state)" = ".loop" ]
    [ "$(git --git-dir="${BARE}" rev-parse main)" = "${MAIN_SHA}" ]
}

@test "loop-run-log appends to the orphan state branch" {
    run_action loop-run-log/lib/run.sh LOOP_NAME=test OUTCOME=skipped SKIP_REASON=budget LOOP_RUN_ID=42 \
        DURATION_S_INPUT=7 RUN_LOG_FILE=.loop/loop-run-log.md
    [ "$status" -eq 0 ]
    git --git-dir="${BARE}" show loop-state:.loop/loop-run-log.md | grep -q '"loop_name":"test"'
    assert_only_loop_state
}

@test "loop-state-promote promotes a pending cursor on the orphan state branch" {
    run_action loop-state-promote/lib/run.sh MERGED=true PR_NUMBER=42
    [ "$status" -eq 0 ]
    [ "$(git --git-dir="${BARE}" show loop-state:.loop/state-test.json | jq -r '.targets["integration:main"].last_sha')" = "newsha" ]
    assert_only_loop_state
}

@test "write_state commits the state and a finalize ledger to the orphan state branch" {
    git -C "${WORK}" fetch -q origin +refs/heads/loop-state:refs/remotes/origin/loop-state
    mkdir -p "${WORK}/.loop"
    printf '{"entries":[1]}\n' > "${WORK}/.loop/state-test-ledger.json"
    run_action loop-finalize/lib/write_state.sh STATE_FILE=.loop/state-test.json TARGET_KEY=integration:main \
        STATE_WRITE_MODE=metadata OUTCOME=reported SHA=def456 OPEN_REJECTIONS='[]' \
        FINALIZE_COMMIT_PATHS=.loop/state-test-ledger.json \
        STATE_PATHS_BASE_SHA="$(git -C "${WORK}" rev-parse refs/remotes/origin/loop-state)"
    [ "$status" -eq 0 ]
    [ "$(git --git-dir="${BARE}" show loop-state:.loop/state-test-ledger.json)" = '{"entries":[1]}' ]
    [ "$(git --git-dir="${BARE}" show loop-state:.loop/state-test.json | jq -r '.targets["integration:main"].outcome')" = "reported" ]
    assert_only_loop_state
}

@test "write_state without a ledger writes the state to the orphan state branch" {
    run_action loop-finalize/lib/write_state.sh STATE_FILE=.loop/state-test.json TARGET_KEY=integration:main \
        STATE_WRITE_MODE=metadata OUTCOME=reported SHA=def456 OPEN_REJECTIONS='[]'
    [ "$status" -eq 0 ]
    [ "$(git --git-dir="${BARE}" show loop-state:.loop/state-test.json | jq -r '.targets["integration:main"].outcome')" = "reported" ]
    assert_only_loop_state
}
