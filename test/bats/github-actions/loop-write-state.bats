#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-finalize/lib/write_state.sh

# Use cases:
# - validation: missing target_key / missing or invalid state_branch
# - advance mode: last_sha + outcome; reset consecutive_failures on pr_created
# - issue_commented and pr_reviewed reset consecutive_failures
# - rejected, pr_closed, and persisted old pr-closed outcomes increment consecutive_failures
# - a rejected run on an aged terminal target at 3 or more keeps counting from the stored
#   value (the 30-day prune cooldown does not erase it); an approved or error run, and a
#   rejected run on a target below 3, still get the cooldown reset
# - finalize_commit_paths are committed with the state file
# - no-op when unchanged
# - metadata mode: outcome without advancing last_sha
# - pending mode: record pending without advancing last_sha (delivery pr_create path)
# - promote mode: pending.sha → last_sha; clear pending
# - clear_pending mode: clear pending only; last_sha unchanged
# - apply_state_patch updates state via write_state_advance helper
# - write_state_pending records pending without advancing last_sha
# - write_state_promote promotes pending sha to last_sha
# - write_state_clear_pending clears pending without advancing last_sha
# - refuses PR fallback for advance + pr_pushed when push is blocked
# - opens the state PR fallback for advance + pr_created (the refusal keys on pr_pushed only)
# - state_pr_skip warns when direct push is blocked, but fails when a raced push cannot be replayed
#   and still refuses advance + pr_pushed
# - a FINALIZE_COMMIT_PATHS file the local commit did not change is not carried over a rival's version
# - load_state_tmp defaults only a missing or empty state file; an invalid one exits 1 and a missing .targets is added
# - push_race_is_error matches fetch first / non-fast-forward and rejects remote rejected
# - write_state retries a raced push (non-fast-forward) and keeps both targets
# - write_state gives up after WRITE_STATE_MAX_RETRIES and opens the state PR fallback
# - write_state does not retry on remote rejected
# - write_state retries a raced push and carries the FINALIZE_COMMIT_PATHS files when they did not change on the remote
# - write_state does not overwrite a FINALIZE_COMMIT_PATHS file that a rival changed to a conflicting value, and opens the state PR instead
# - write_state merges a keyed JSON FINALIZE_COMMIT_PATHS file that a rival changed with the local version and pushes both
# - prepare_open_rejections (called directly, never in a subshell) clears stale open_rejections for a non-rejection outcome and replaces invalid JSON with []
# - resolve_consecutive_failures prints only the count on stdout
# - run.sh persists an empty open_rejections for an error outcome and survives invalid open_rejections JSON
# - check_state_file_path accepts only .loop/state-<name>.json (the pattern loop-state-promote lists)
# - check_branches and check_required_inputs return a status and leave the caller running
# - write_state retry leaves no stale temp state file
# - write_state retry rewrites state when the remote tip lacks the state file
# - load_state_tmp reads the state branch only, never the checked-out copy (a PR head)
# - commit_and_push_state refuses an unsafe finalize_commit_paths entry through check_names_state_path

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

RUN_SCRIPT="$(bats_workspace_root)/.github/actions/loop-finalize/lib/write_state.sh"

state_write_git_setup() {
    STATE_WRITE_BARE="${BATS_TEST_TMPDIR}/origin.git"
    STATE_WRITE_WORK="${BATS_TEST_TMPDIR}/work"
    rm -rf "${STATE_WRITE_BARE}" "${STATE_WRITE_WORK}"
    mkdir -p "${STATE_WRITE_WORK}/.loop"
    bats_git_init_in_place "${STATE_WRITE_WORK}"
    git -C "${STATE_WRITE_WORK}" checkout -q -b main
    printf '%s\n' '{"targets":{}}' > "${STATE_WRITE_WORK}/.loop/state-test.json"
    bats_git_commit "${STATE_WRITE_WORK}" "chore: init state" .loop/state-test.json
    git init -q --bare "${STATE_WRITE_BARE}"
    git -C "${STATE_WRITE_WORK}" remote add origin "${STATE_WRITE_BARE}"
    git -C "${STATE_WRITE_WORK}" push -q -u origin main
}

state_write_race_setup() {
    local count="$1"
    local mode="${2:-add_key}"
    STATE_WRITE_COMP="${BATS_TEST_TMPDIR}/competitor"
    STATE_WRITE_RACE_COUNT="${BATS_TEST_TMPDIR}/race_count"
    rm -rf "${STATE_WRITE_COMP}"
    git clone -q "${STATE_WRITE_BARE}" "${STATE_WRITE_COMP}"
    printf '%s\n' "${count}" > "${STATE_WRITE_RACE_COUNT}"
    cat > "${STATE_WRITE_WORK}/.git/hooks/post-commit" << EOF
#!/bin/sh
unset GIT_DIR GIT_WORK_TREE
n=\$(cat '${STATE_WRITE_RACE_COUNT}')
[ "\${n}" -gt 0 ] || exit 0
echo \$((n - 1)) > '${STATE_WRITE_RACE_COUNT}'
cd '${STATE_WRITE_COMP}' || exit 1
git fetch -q origin main > /dev/null 2>&1
git reset -q --hard origin/main > /dev/null 2>&1
if [ '${mode}' = remove_file ]; then
    git rm -q .loop/state-test.json
elif [ '${mode}' = add_ledger_keyed ]; then
    printf '%s\\n' '{"runs":{"rival":{"outcome":"pr_created"}}}' > .loop/state-test-ledger.json
    git add .loop/state-test-ledger.json
elif [ '${mode}' = add_ledger ]; then
    printf '%s\\n' '{"entries":["rival"]}' > .loop/state-test-ledger.json
    git add .loop/state-test-ledger.json
else
    jq --arg k "race-\${n}" '.targets[\$k] = {last_sha: "x"}' .loop/state-test.json > .loop/tmp.json
    mv .loop/tmp.json .loop/state-test.json
fi
git -c user.name=rival -c user.email=rival@example.com commit -q -am "rival \${n}" > /dev/null 2>&1
git push -q origin HEAD:main > /dev/null 2>&1
exit 0
EOF
    chmod +x "${STATE_WRITE_WORK}/.git/hooks/post-commit"
}

state_write_run() {
    run bash -c "cd '${STATE_WRITE_WORK}' && $(printf '%q ' "${@}") bash '${RUN_SCRIPT}'"
}

state_write_seed() {
    git -C "${STATE_WRITE_WORK}" add .loop/state-test.json
    git -C "${STATE_WRITE_WORK}" commit -q -m "test: seed state"
    git -C "${STATE_WRITE_WORK}" push -q origin main
}

state_write_block_push() {
    cat > "${STATE_WRITE_BARE}/hooks/pre-receive" << 'EOF'
#!/bin/sh
while read -r _ _ refname; do
    case "${refname}" in
        refs/heads/main) exit 1 ;;
    esac
done
exit 0
EOF
    chmod +x "${STATE_WRITE_BARE}/hooks/pre-receive"
}

state_write_mock_gh() {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "pr" && "$2" == "create" ]]; then
    echo "https://github.com/test/repo/pull/99"
    exit 0
fi
if [[ "$1" == "pr" && "$2" == "merge" ]]; then
    exit 0
fi
printf 'unexpected gh: %s\n' "$*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    export PATH="${MOCK_BIN}:${PATH}"
}

state_write_source_helpers() {
    # shellcheck disable=SC1090,SC1091
    source "${RUN_SCRIPT}"
}

setup() {
    state_write_git_setup
}

@test "apply_state_patch advances last_sha and clears pending via write_state_advance" {
    TARGET_KEY='integration:main'
    SHA='newsha111111'
    OUTCOME='pr_merged'
    REJECT_REASON=''
    OPEN_REJECTIONS='[]'

    state_write_source_helpers
    STATE_TMP="$(mktemp)"
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000","pending":{"pr":1,"sha":"pendingsha"}}}}' \
        > "${STATE_TMP}"

    write_state_advance "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" 0

    run jq -e \
        '.targets["integration:main"].last_sha == "newsha111111"
         and (.targets["integration:main"] | has("pending") | not)
         and .targets["integration:main"].outcome == "pr_merged"' \
        "${STATE_TMP}"
    [ "$status" -eq 0 ]
    rm -f "${STATE_TMP}"
}
@test "push_race_is_error matches fetch first" {
    state_write_source_helpers
    run push_race_is_error " ! [rejected]        HEAD -> main (fetch first)"
    [ "$status" -eq 0 ]
}
@test "push_race_is_error matches non-fast-forward" {
    state_write_source_helpers
    run push_race_is_error " ! [rejected]        HEAD -> main (non-fast-forward)"
    [ "$status" -eq 0 ]
}
@test "push_race_is_error rejects remote rejected" {
    state_write_source_helpers
    run push_race_is_error " ! [remote rejected] HEAD -> main (pre-receive hook declined)"
    [ "$status" -eq 1 ]
}
@test "run.sh clear_pending mode clears pending without advancing last_sha" {
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000","pending":{"sha":"newsha111111","pr":99}}}}' \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='clear_pending' \
        OUTCOME='pr_closed' \
        PENDING_PR_NUMBER='99' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='10' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e \
        '.targets["integration:main"].last_sha == "oldsha000000"
         and (.targets["integration:main"] | has("pending") | not)
         and .targets["integration:main"].outcome == "pr_closed"' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}
@test "run.sh clear_pending mode no-ops when pending pr does not match" {
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000","pending":{"sha":"newsha111111","pr":42}}}}' \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='clear_pending' \
        OUTCOME='pr_closed' \
        PENDING_PR_NUMBER='99' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='11' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ ${output} == *"No matching pending entry"* ]]
    run jq -e \
        '.targets["integration:main"].pending.pr == 42
         and .targets["integration:main"].last_sha == "oldsha000000"' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}
@test "run.sh exits cleanly when state file has no changes" {
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='false' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='6' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"No state changes to commit."* ]]
}
@test "run.sh persists empty open_rejections for an error outcome and survives invalid JSON" {
    local bad
    for bad in '[{"id":"stale"}]' 'not json'; do
        state_write_git_setup
        printf '%s\n' '{"targets":{"integration:main":{"consecutive_failures":1}}}' \
            > "${STATE_WRITE_WORK}/.loop/state-test.json"
        state_write_seed
        state_write_run \
            GITHUB_TOKEN='test-token' \
            STATE_FILE='.loop/state-test.json' \
            STATE_BRANCH='main' \
            TARGET_KEY='integration:main' \
            WRITE_TARGET_STATE='true' \
            OUTCOME='error' \
            SHA='def456' \
            OPEN_REJECTIONS="${bad}" \
            GITHUB_REPOSITORY='test/repo' \
            GITHUB_RUN_ID='2' \
            GITHUB_RUN_ATTEMPT='1'
        [ "$status" -eq 0 ]
        run jq -e '.targets["integration:main"].open_rejections == []' \
            "${STATE_WRITE_WORK}/.loop/state-test.json"
        [ "$status" -eq 0 ]
    done
}

@test "run.sh increments consecutive_failures on rejected outcome" {
    printf '%s\n' '{"targets":{"integration:main":{"consecutive_failures":2}}}' \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='rejected' \
        SHA='def456' \
        OPEN_REJECTIONS='[{"id":"r1"}]' \
        REJECT_REASON='checker rejected' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='2' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e \
        '.targets["integration:main"].consecutive_failures == 3
         and .targets["integration:main"].last_reject_reason == "checker rejected"
         and (.targets["integration:main"].open_rejections | length) == 1' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}
@test "run.sh increments consecutive_failures on pr_closed and old pr-closed outcomes" {
    local outcome checked=0
    for outcome in pr_closed pr-closed; do
        printf '%s\n' '{"targets":{"integration:main":{"consecutive_failures":2}}}' \
            > "${STATE_WRITE_WORK}/.loop/state-test.json"
        state_write_seed

        state_write_run \
            GITHUB_TOKEN='test-token' \
            STATE_FILE='.loop/state-test.json' \
            STATE_BRANCH='main' \
            TARGET_KEY='integration:main' \
            WRITE_TARGET_STATE='true' \
            STATE_WRITE_MODE='metadata' \
            OUTCOME="${outcome}" \
            SHA='def456' \
            OPEN_REJECTIONS='[]' \
            GITHUB_REPOSITORY='test/repo' \
            GITHUB_RUN_ID='15' \
            GITHUB_RUN_ATTEMPT='1'
        [ "$status" -eq 0 ]
        run jq -r '.targets["integration:main"].consecutive_failures' "${STATE_WRITE_WORK}/.loop/state-test.json"
        [ "$output" = "3" ]
        checked=$((checked + 1))
    done
    [ "${checked}" -eq 2 ]
}
@test "run.sh keeps counting from the stored value when the target is past the 30-day cooldown" {
    local old
    old="$(date -u -d '40 days ago' +%Y-%m-%dT%H:%M:%SZ 2> /dev/null || date -u -v-40d +%Y-%m-%dT%H:%M:%SZ)"
    printf '{"targets":{"integration:main":{"consecutive_failures":3,"outcome":"rejected","last_run":"%s"}}}\n' "${old}" \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='rejected' \
        SHA='def456' \
        OPEN_REJECTIONS='[]' \
        REJECT_REASON='checker rejected' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='2' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e '.targets["integration:main"].consecutive_failures == 4' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]

    printf '{"targets":{"integration:main":{"consecutive_failures":3,"outcome":"rejected","last_run":"%s"}}}\n' "${old}" \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='pr_created' \
        SHA='def456' \
        OPEN_REJECTIONS='[]' \
        REJECT_REASON='checker rejected' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='3' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e '.targets["integration:main"].consecutive_failures == 0' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}

@test "run.sh gives an error probe and a target below the trip point the cooldown reset" {
    local old
    old="$(date -u -d '40 days ago' +%Y-%m-%dT%H:%M:%SZ 2> /dev/null || date -u -v-40d +%Y-%m-%dT%H:%M:%SZ)"
    printf '{"targets":{"integration:main":{"consecutive_failures":3,"outcome":"rejected","last_run":"%s"}}}\n' "${old}" \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='error' \
        SHA='def456' \
        OPEN_REJECTIONS='[]' \
        REJECT_REASON='checker rejected' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='4' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e '.targets["integration:main"].consecutive_failures == 0' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]

    printf '{"targets":{"integration:main":{"consecutive_failures":2,"outcome":"rejected","last_run":"%s"}}}\n' "${old}" \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='rejected' \
        SHA='def456' \
        OPEN_REJECTIONS='[]' \
        REJECT_REASON='checker rejected' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='5' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e '.targets["integration:main"].consecutive_failures == 1' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}

@test "run.sh commits finalize_commit_paths with the state file" {
    printf '%s\n' '{"entries":[1]}' > "${STATE_WRITE_WORK}/.loop/state-test-ledger.json"

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='metadata' \
        OUTCOME='reported' \
        SHA='def456' \
        OPEN_REJECTIONS='[]' \
        FINALIZE_COMMIT_PATHS='.loop/state-test-ledger.json' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='16' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run git --git-dir="${STATE_WRITE_BARE}" show main:.loop/state-test-ledger.json
    [ "$status" -eq 0 ]
    [ "$output" = '{"entries":[1]}' ]
}
@test "run.sh metadata mode updates outcome without advancing last_sha" {
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000","consecutive_failures":0}}}' \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='metadata' \
        OUTCOME='rejected' \
        SHA='ignored000000' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='7' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e \
        '.targets["integration:main"].last_sha == "oldsha000000"
         and .targets["integration:main"].outcome == "rejected"
         and .targets["integration:main"].consecutive_failures == 1' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}
@test "run.sh pending mode records pending without advancing last_sha" {
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000"}}}' \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='pending' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        PENDING_PR_NUMBER='42' \
        PENDING_PR_URL='https://github.com/owner/repo/pull/42' \
        LOOP_NAME='changelog' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='8' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e \
        '.targets["integration:main"].last_sha == "oldsha000000"
         and .targets["integration:main"].pending.pr == 42
         and .targets["integration:main"].pending.sha == "abcdefghi"' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}
@test "run.sh promote mode advances last_sha from pending" {
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000","pending":{"sha":"newsha111111","pr":99}}}}' \
        > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='promote' \
        OUTCOME='pr_merged' \
        PENDING_PR_NUMBER='99' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='9' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    run jq -e \
        '.targets["integration:main"].last_sha == "newsha111111"
         and (.targets["integration:main"] | has("pending") | not)
         and .targets["integration:main"].outcome == "pr_merged"' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}
@test "run.sh opens state PR fallback for advance pr_created when direct push is blocked" {
    state_write_block_push
    state_write_mock_gh

    state_write_run \
        PATH="${PATH}" \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='14' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output != *"state PR fallback refused"* ]]
    [[ $output == *"State PR queued for auto-merge: https://github.com/test/repo/pull/99"* ]]
}
@test "run.sh refuses advance pr_pushed when direct push is blocked" {
    state_write_block_push
    state_write_mock_gh

    state_write_run \
        PATH="${PATH}" \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_pushed' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='12' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 1 ]
    [[ $output == *"::error::Direct push to main blocked and state PR fallback refused: advance mode with pr_pushed outcome."* ]]
    [[ $output != *"State PR queued"* ]]
}
@test "run.sh rejects invalid state push branch" {
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='bad branch' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='false' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='1' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 1 ]
    [[ $output == *"Invalid state read branch"* ]]
}
@test "run.sh rejects missing target_key" {
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='' \
        WRITE_TARGET_STATE='false' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='1' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 1 ]
    [[ $output == *"target_key is required"* ]]
}
@test "run.sh rejects missing state_branch" {
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='false' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='1' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 1 ]
    [[ $output == *"::error::state_branch is required"* ]]
}
@test "run.sh skips state PR fallback when state_pr_skip is true" {
    state_write_block_push

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='pr_merged' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        STATE_PR_SKIP='true' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='13' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"::warning::Direct push blocked; skipping state PR (state_pr_skip=true)."* ]]
}
@test "run.sh writes target state and resets consecutive_failures on pr_created" {
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='1' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"State pushed to main"* ]]
    run jq -e \
        --arg sha 'abcdefghi' \
        '.targets["integration:main"].last_sha == $sha
         and .targets["integration:main"].outcome == "pr_created"
         and .targets["integration:main"].consecutive_failures == 0
         and .targets["integration:main"].open_rejections == []' \
        "${STATE_WRITE_WORK}/.loop/state-test.json"
    [ "$status" -eq 0 ]
}
@test "run.sh resets consecutive_failures on issue_commented and pr_reviewed" {
    local outcome checked=0
    for outcome in issue_commented pr_reviewed; do
        state_write_run \
            GITHUB_TOKEN='test-token' \
            STATE_FILE='.loop/state-test.json' \
            STATE_BRANCH='main' \
            TARGET_KEY='integration:main' \
            WRITE_TARGET_STATE='true' \
            OUTCOME="${outcome}" \
            SHA='abcdefghi' \
            OPEN_REJECTIONS='[]' \
            GITHUB_REPOSITORY='test/repo' \
            GITHUB_RUN_ID='1' \
            GITHUB_RUN_ATTEMPT='1'
        [ "$status" -eq 0 ]
        run jq -e \
            --arg outcome "${outcome}" \
            '.targets["integration:main"].outcome == $outcome
             and .targets["integration:main"].consecutive_failures == 0' \
            "${STATE_WRITE_WORK}/.loop/state-test.json"
        [ "$status" -eq 0 ]
        checked=$((checked + 1))
    done
    [ "${checked}" -eq 2 ]
}
@test "write_state does not retry on remote rejected" {
    state_write_block_push
    state_write_mock_gh

    state_write_run \
        PATH="${PATH}" \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='20' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output != *"Push race detected"* ]]
    [[ $output == *"State PR queued for auto-merge"* ]]
}
@test "write_state retries a raced push and carries FINALIZE_COMMIT_PATHS files unchanged on the remote" {
    state_write_mock_gh
    state_write_race_setup 1
    printf '%s\n' '{"entries":[1]}' > "${STATE_WRITE_WORK}/.loop/state-test-ledger.json"

    state_write_run \
        PATH="${PATH}" \
        FINALIZE_COMMIT_PATHS='.loop/state-test-ledger.json' \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='20' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"Push race detected"* ]]
    [[ $output != *"State PR queued for auto-merge"* ]]
    run git -C "${STATE_WRITE_BARE}" show main:.loop/state-test-ledger.json
    [ "$status" -eq 0 ]
    [ "$output" = '{"entries":[1]}' ]
    run git -C "${STATE_WRITE_BARE}" show main:.loop/state-test.json
    [ "$status" -eq 0 ]
    [ "$(jq -r '.targets["race-1"].last_sha' <<< "${output}")" = "x" ]
    [ "$(jq -r '.targets["integration:main"].last_sha' <<< "${output}")" = "abcdefghi" ]
}
@test "write_state does not overwrite a FINALIZE_COMMIT_PATHS file that a rival changed" {
    state_write_mock_gh
    state_write_race_setup 1 add_ledger
    printf '%s\n' '{"entries":[1]}' > "${STATE_WRITE_WORK}/.loop/state-test-ledger.json"

    state_write_run \
        PATH="${PATH}" \
        FINALIZE_COMMIT_PATHS='.loop/state-test-ledger.json' \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='20' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"not overwriting it"* ]]
    [[ $output == *"State PR queued for auto-merge"* ]]
    run git -C "${STATE_WRITE_BARE}" show main:.loop/state-test-ledger.json
    [ "$status" -eq 0 ]
    [ "$output" = '{"entries":["rival"]}' ]
}
@test "write_state merges a keyed FINALIZE_COMMIT_PATHS file that a rival changed" {
    state_write_mock_gh
    state_write_race_setup 1 add_ledger_keyed
    printf '%s\n' '{"runs":{"mine":{"outcome":"pr_created"}}}' > "${STATE_WRITE_WORK}/.loop/state-test-ledger.json"

    state_write_run \
        PATH="${PATH}" \
        FINALIZE_COMMIT_PATHS='.loop/state-test-ledger.json' \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='20' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"Merged .loop/state-test-ledger.json"* ]]
    [[ $output != *"State PR queued for auto-merge"* ]]
    run git -C "${STATE_WRITE_BARE}" show main:.loop/state-test-ledger.json
    [ "$status" -eq 0 ]
    [ "$(jq -c '.runs | keys' <<< "${output}")" = '["mine","rival"]' ]
}
@test "write_state gives up after 3 retries and opens state PR fallback" {
    state_write_mock_gh
    state_write_race_setup 10

    state_write_run \
        PATH="${PATH}" \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='20' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"Push race detected; retry 3/3"* ]]
    [[ $output != *"retry 4/3"* ]]
    [[ $output == *"State PR queued for auto-merge: https://github.com/test/repo/pull/99"* ]]
    # initial commit + 3 retry commits each raced
    [ "$(cat "${STATE_WRITE_RACE_COUNT}")" -eq 6 ]
}
@test "write_state retries after non-fast-forward and keeps both targets" {
    state_write_race_setup 1

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='20' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"Push race detected; retry 1/3"* ]]
    [[ $output == *"State pushed to main."* ]]
    run git --git-dir="${STATE_WRITE_BARE}" show main:.loop/state-test.json
    [ "$status" -eq 0 ]
    jq -e '.targets["race-1"].last_sha == "x"
           and .targets["integration:main"].last_sha == "abcdefghi"' <<< "${output}"
}
@test "write_state retry rewrites state when rival removed the state file from the remote tip" {
    state_write_race_setup 1 remove_file

    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='20' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"Push race detected; retry 1/3"* ]]
    [[ $output != *"No state changes to commit."* ]]
    [[ $output == *"State pushed to main."* ]]
    run git --git-dir="${STATE_WRITE_BARE}" show main:.loop/state-test.json
    [ "$status" -eq 0 ]
    jq -e '.targets["integration:main"].last_sha == "abcdefghi"' <<< "${output}"
}
@test "write_state retry leaves no stale temp state file" {
    local tmpd="${BATS_TEST_TMPDIR}/tmpd"
    mkdir -p "${tmpd}"
    state_write_race_setup 2

    state_write_run \
        TMPDIR="${tmpd}" \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='20' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"Push race detected; retry 2/3"* ]]
    [ -z "$(ls -A "${tmpd}")" ]
}
@test "write_state_clear_pending clears pending without advancing last_sha" {
    TARGET_KEY='integration:main'
    OUTCOME='pr_closed'
    REJECT_REASON=''
    OPEN_REJECTIONS='[]'
    PENDING_PR_NUMBER='42'

    state_write_source_helpers
    STATE_TMP="$(mktemp)"
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000","pending":{"pr":42,"sha":"pendingsha111"}}}}' \
        > "${STATE_TMP}"

    write_state_clear_pending "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" 0

    run jq -e \
        '.targets["integration:main"].last_sha == "oldsha000000"
         and (.targets["integration:main"] | has("pending") | not)' \
        "${STATE_TMP}"
    [ "$status" -eq 0 ]
    rm -f "${STATE_TMP}"
}
@test "write_state_pending records pending without advancing last_sha" {
    TARGET_KEY='integration:main'
    SHA='pendingsha111'
    OUTCOME='pr_created'
    REJECT_REASON=''
    OPEN_REJECTIONS='[]'
    PENDING_PR_NUMBER='42'
    PENDING_PR_URL='https://github.com/test/repo/pull/42'
    LOOP_NAME='loop-ci-sweeper'

    state_write_source_helpers
    STATE_TMP="$(mktemp)"
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000"}}}' > "${STATE_TMP}"

    write_state_pending "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" 0

    run jq -e \
        '.targets["integration:main"].last_sha == "oldsha000000"
         and .targets["integration:main"].pending.sha == "pendingsha111"
         and .targets["integration:main"].pending.pr == 42' \
        "${STATE_TMP}"
    [ "$status" -eq 0 ]
    rm -f "${STATE_TMP}"
}
@test "write_state_promote promotes pending sha to last_sha" {
    TARGET_KEY='integration:main'
    OUTCOME='pr_merged'
    REJECT_REASON=''
    OPEN_REJECTIONS='[]'
    PENDING_PR_NUMBER='42'

    state_write_source_helpers
    STATE_TMP="$(mktemp)"
    printf '%s\n' '{"targets":{"integration:main":{"last_sha":"oldsha000000","pending":{"pr":42,"sha":"promotedsha111"}}}}' \
        > "${STATE_TMP}"

    write_state_promote "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" 0

    run jq -e \
        '.targets["integration:main"].last_sha == "promotedsha111"
         and (.targets["integration:main"] | has("pending") | not)' \
        "${STATE_TMP}"
    [ "$status" -eq 0 ]
    rm -f "${STATE_TMP}"
}

@test "commit_and_push_state refuses an unsafe finalize_commit_paths entry through the shared state path check" {
    state_write_source_helpers
    cd "${STATE_WRITE_WORK}"
    STATE_FILE=".loop/state-test.json"
    STATE_TMP="$(mktemp)"
    printf '%s\n' '{"targets":{}}' > "${STATE_TMP}"
    FINALIZE_COMMIT_PATHS=".loop/ok.json,../outside.json"
    run commit_and_push_state
    [ "$status" -eq 1 ]
    [[ $output == *"unsafe state path: ../outside.json"* ]]
    rm -f "${STATE_TMP}"
}

@test "load_state_tmp defaults a missing file, adds .targets to an object without it, and fails closed on invalid content" {
    state_write_source_helpers
    cd "${STATE_WRITE_WORK}"
    READ_BRANCH="main"
    PUSH_BRANCH="main"
    STATE_FILE=".loop/state-test.json"
    printf '%s\n' '{"other":1}' > .loop/state-test.json
    git commit -q -am "test: no targets"
    git push -q origin main
    load_state_tmp
    [ "$(jq -c . "${STATE_TMP}")" = '{"other":1,"targets":{}}' ]
    local bad
    for bad in 'not json' '{"targets":[1]}' '[]'; do
        printf '%s\n' "${bad}" > .loop/state-test.json
        git commit -q -am "test: corrupt"
        git push -q origin main
        run load_state_tmp
        [ "$status" -eq 1 ]
        [[ $output == *"::error::State file .loop/state-test.json on main"* ]]
    done
}

@test "run.sh fails and pushes nothing when the state file on the branch is corrupt" {
    printf '%s\n' 'not json' > "${STATE_WRITE_WORK}/.loop/state-test.json"
    state_write_seed
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='30' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 1 ]
    run git -C "${STATE_WRITE_BARE}" show main:.loop/state-test.json
    [ "$output" = 'not json' ]
}

@test "run.sh with state_pr_skip fails when a raced push cannot be replayed" {
    state_write_race_setup 10
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        STATE_PR_SKIP='true' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='31' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 1 ]
    [[ $output == *"::error::State push to main failed after a push race; state was not written"* ]]
}

@test "run.sh with state_pr_skip still refuses advance pr_pushed when direct push is blocked" {
    state_write_block_push
    state_write_run \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_pushed' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        STATE_PR_SKIP='true' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='32' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 1 ]
    [[ $output == *"state PR fallback refused: advance mode with pr_pushed outcome."* ]]
    [[ $output != *"skipping state PR"* ]]
}

@test "write_state does not carry an unchanged FINALIZE_COMMIT_PATHS file over a rival's version" {
    state_write_mock_gh
    printf '%s\n' '{"entries":["base"]}' > "${STATE_WRITE_WORK}/.loop/state-test-ledger.json"
    git -C "${STATE_WRITE_WORK}" add .loop/state-test-ledger.json
    git -C "${STATE_WRITE_WORK}" commit -q -m "test: ledger base"
    git -C "${STATE_WRITE_WORK}" push -q origin main
    state_write_race_setup 1 add_ledger
    # The rival rewrites the ledger during the race; the local run leaves it untouched.
    printf '%s\n' '{"entries":["rival2"]}' > "${BATS_TEST_TMPDIR}/rival.json"
    sed -i "s|^git -c user.name=rival|cp '${BATS_TEST_TMPDIR}/rival.json' .loop/state-test-ledger.json; git add -A; git -c user.name=rival|" \
        "${STATE_WRITE_WORK}/.git/hooks/post-commit"
    state_write_run \
        PATH="${PATH}" \
        FINALIZE_COMMIT_PATHS='.loop/state-test-ledger.json' \
        GITHUB_TOKEN='test-token' \
        STATE_FILE='.loop/state-test.json' \
        STATE_BRANCH='main' \
        TARGET_KEY='integration:main' \
        WRITE_TARGET_STATE='true' \
        STATE_WRITE_MODE='advance' \
        OUTCOME='pr_created' \
        SHA='abcdefghi' \
        OPEN_REJECTIONS='[]' \
        GITHUB_REPOSITORY='test/repo' \
        GITHUB_RUN_ID='33' \
        GITHUB_RUN_ATTEMPT='1'
    [ "$status" -eq 0 ]
    [[ $output == *"Push race detected"* ]]
    [[ $output != *"not overwriting it"* ]]
    [[ $output != *"State PR queued for auto-merge"* ]]
    run git -C "${STATE_WRITE_BARE}" show main:.loop/state-test-ledger.json
    [ "$output" = '{"entries":["rival2"]}' ]
}

@test "load_state_tmp reads the state branch only and never the checked-out copy" {
    state_write_source_helpers
    cd "${STATE_WRITE_WORK}"
    git checkout -q -b pr-head
    printf '%s\n' '{"targets":{"integration:main":{"consecutive_failures":9}}}' > .loop/state-test.json
    printf '%s\n' '{"targets":{"forged":{}}}' > .loop/state-absent.json
    READ_BRANCH="main"
    PUSH_BRANCH="main"
    STATE_FILE=".loop/state-test.json"
    load_state_tmp
    [ "$(jq -c . "${STATE_TMP}")" = '{"targets":{}}' ]
    STATE_FILE=".loop/state-absent.json"
    load_state_tmp
    [ "$(jq -c . "${STATE_TMP}")" = '{"targets":{}}' ]
}

@test "check_state_file_path rejects a state file without the hyphen that loop-state-promote lists" {
    # shellcheck disable=SC1090
    source "${RUN_SCRIPT}"
    local path
    for path in .loop/state_foo.json .loop/state.foo.json; do
        run bash -c 'source "'"${RUN_SCRIPT}"'"; STATE_FILE='"${path}"' check_state_file_path'
        [ "$status" -eq 1 ]
    done
}

@test "check_state_file_path rejects non-loop path" {
    # shellcheck disable=SC1090
    source "${RUN_SCRIPT}"
    run bash -c 'source "'"${RUN_SCRIPT}"'"; STATE_FILE=state.json check_state_file_path'
    [ "$status" -eq 1 ]
    [[ $output == *"must match .loop/state-<name>.json"* ]]
}

@test "prepare_open_rejections clears rejections unless the outcome is rejected, pr_closed or watch" {
    # shellcheck disable=SC1090
    source "${RUN_SCRIPT}"
    local outcome
    for outcome in error pr_created unchanged unmapped_value; do
        OUTCOME="${outcome}"
        OPEN_REJECTIONS='[{"id":"r1"}]'
        prepare_open_rejections
        [ "${OPEN_REJECTIONS}" = "[]" ]
    done
    for outcome in rejected pr_closed watch; do
        OUTCOME="${outcome}"
        OPEN_REJECTIONS='[{"id":"r1"}]'
        prepare_open_rejections
        [ "${OPEN_REJECTIONS}" = '[{"id":"r1"}]' ]
    done
}

@test "prepare_open_rejections replaces invalid JSON with an empty array and warns" {
    bats_require_minimum_version 1.5.0
    # shellcheck disable=SC1090
    source "${RUN_SCRIPT}"
    OUTCOME='rejected'
    OPEN_REJECTIONS='not json'
    # Called directly (not in a command substitution) so the assignment is visible here.
    prepare_open_rejections 2> "${BATS_TEST_TMPDIR}/stderr"
    [ "${OPEN_REJECTIONS}" = "[]" ]
    grep -q "open_rejections is not valid JSON" "${BATS_TEST_TMPDIR}/stderr"
}

@test "resolve_consecutive_failures prints only the count on stdout" {
    local state_tmp="${BATS_TEST_TMPDIR}/state_tmp.json"
    printf '%s\n' '{"targets":{"integration:main":{"consecutive_failures":2}}}' > "${state_tmp}"
    # shellcheck disable=SC1090
    source "${RUN_SCRIPT}"
    STATE_TMP="${state_tmp}"
    TARGET_KEY='integration:main'
    OUTCOME='rejected'

    run resolve_consecutive_failures

    [ "$status" -eq 0 ]
    [ "$output" = "3" ]
}

@test "check_branches and check_required_inputs return a status and leave the caller running" {
    run bash -c 'source "'"${RUN_SCRIPT}"'"; READ_BRANCH="bad branch"; PUSH_BRANCH=main; if ! check_branches; then echo branches-returned; fi; TARGET_KEY=""; if ! check_required_inputs; then echo inputs-returned; fi; echo caller-continued'
    [ "$status" -eq 0 ]
    [[ $output == *"branches-returned"* ]]
    [[ $output == *"inputs-returned"* ]]
    [[ $output == *"caller-continued"* ]]
}
