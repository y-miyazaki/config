#!/usr/bin/env bats

# Tests for the "Materialize State Paths" step in .github/actions/loop-finalize/action.yml
#
# Use cases:
# - the step runs right before Run Finalize Hook whenever finalize_commit_paths is non-empty, with or without a finalize_script
# - the step writes the state branch copies over the checked-out copies and removes paths the branch does not have
# - the step outputs the state branch commit the copies came from, for Write State
# - the step fails on an unsafe finalize_commit_paths entry

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

ACTION_YML="$(bats_workspace_root)/.github/actions/loop-finalize/action.yml"

setup() {
    STEP_SCRIPT="${BATS_TEST_TMPDIR}/materialize.sh"
    awk '
        /^    - name: / { in_step = ($0 == "    - name: Materialize State Paths"); in_run = 0; next }
        in_step && /^      run: \|$/ { in_run = 1; next }
        in_run && /^        / { sub(/^        /, ""); print; next }
        in_run && /^$/ { print; next }
        in_run { in_run = 0 }
    ' "${ACTION_YML}" > "${STEP_SCRIPT}"

    MS_BARE="${BATS_TEST_TMPDIR}/origin.git"
    MS_WORK="${BATS_TEST_TMPDIR}/work"
    git init -q --bare -b main "${MS_BARE}"
    git clone -q "${MS_BARE}" "${MS_WORK}" 2> /dev/null
    git -C "${MS_WORK}" config user.email "t@example.com"
    git -C "${MS_WORK}" config user.name "t"
    git -C "${MS_WORK}" checkout -q -b main
    mkdir -p "${MS_WORK}/.loop"
    printf '{"v":"state"}\n' > "${MS_WORK}/.loop/ledger.json"
    git -C "${MS_WORK}" add -A
    git -C "${MS_WORK}" commit -q -m state
    git -C "${MS_WORK}" push -q origin main
    git -C "${MS_WORK}" checkout -q -b other
    printf '{"v":"stale"}\n' > "${MS_WORK}/.loop/ledger.json"
    printf '{"v":"stray"}\n' > "${MS_WORK}/.loop/absent.json"
}

# run_step runs the extracted step script in MS_WORK with the given FINALIZE_COMMIT_PATHS.
run_step() {
    run bash -c "cd '${MS_WORK}' && FINALIZE_COMMIT_PATHS='$1' STATE_BRANCH=main GITHUB_OUTPUT='${BATS_TEST_TMPDIR}/output' GITHUB_ACTION_PATH='$(dirname "${ACTION_YML}")' bash '${STEP_SCRIPT}'"
}

@test "materialize step runs right before the finalize hook whenever finalize_commit_paths is set" {
    local names if_line
    names="$(grep -E '^    - name: ' "${ACTION_YML}" | sed 's/^    - name: //')"
    [ "$(grep -A1 -x 'Materialize State Paths' <<< "${names}" | tail -1)" = "Run Finalize Hook" ]
    if_line="$(awk '/^    - name: / { s = ($0 == "    - name: Materialize State Paths"); next } s && /^      if: / { sub(/^      if: /, ""); print }' "${ACTION_YML}")"
    [ "${if_line}" = "inputs.finalize_commit_paths != '' && steps.agent_push.outputs.failed != 'true'" ]
}

@test "materialize step writes the state branch copies and removes paths the branch does not have" {
    run_step " .loop/ledger.json , .loop/absent.json"
    [ "$status" -eq 0 ]
    [ "$(cat "${MS_WORK}/.loop/ledger.json")" = '{"v":"state"}' ]
    [ ! -e "${MS_WORK}/.loop/absent.json" ]
    [ "$(cat "${BATS_TEST_TMPDIR}/output")" = "base_sha=$(git -C "${MS_BARE}" rev-parse main)" ]
    # shellcheck disable=SC2016 # literal GitHub Actions expression
    grep -qF 'STATE_PATHS_BASE_SHA: ${{ steps.state_paths.outputs.base_sha }}' "${ACTION_YML}"
}

@test "materialize step fails on an unsafe path" {
    run_step ".loop/ledger.json,../escape.json"
    [ "$status" -ne 0 ]
    [[ $output == *"unsafe state path"* ]]
    [ "$(cat "${MS_WORK}/.loop/ledger.json")" = '{"v":"stale"}' ]
}
