#!/usr/bin/env bats

# Tests for .apm/packages/python-hooks-*/.apm/hooks/scripts/ruff_check.sh
#
# Use cases:
# - a changed .py file is checked, with `--` before the file list, and a ruff failure blocks with its output
# - a passing ruff run lets the agent stop
# - no changed Python file or no ruff on PATH skips the check
# - a Cursor stop event gets the failure as followup_message
# - every agent package ships the same script and wires it to its stop event

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    HOOK="${ROOT}/.apm/packages/python-hooks-claude/.apm/hooks/scripts/ruff_check.sh"
    REPO="${BATS_TEST_TMPDIR}/repo"
    STOP_JSON='{"hook_event_name":"Stop","stop_hook_active":false,"session_id":"s1"}'
    export TMPDIR="${BATS_TEST_TMPDIR}/state-tmp"
    bats_git_fresh_repo "${REPO}"
    mkdir -p "${TMPDIR}" "${BATS_TEST_TMPDIR}/bin" "${REPO}/pkg"
    unset HOOK_BLOCK_LIMIT

    # Stub that records the checked files and fails so the hook reports them
    cat > "${BATS_TEST_TMPDIR}/bin/ruff" << 'STUB'
#!/bin/bash
echo "RUFF: $*"
exit 1
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/ruff"

    printf 'x\n' > "${REPO}/readme.md"
    bats_git_commit "${REPO}" init
}

run_hook() {
    run bash -c "cd '${REPO}' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH bash '${HOOK}' <<< '${1:-${STOP_JSON}}'"
}

@test "a Cursor stop event gets the failure as followup_message" {
    printf 'import os\n' > "${REPO}/pkg/a.py"
    run_hook '{"hook_event_name":"stop","conversation_id":"c1","cursor_version":"3.13.25","workspace_roots":["/w"]}'
    [ "$status" -eq 0 ]
    [[ ${output} == *'"followup_message": "ruff check found issues in Python files: RUFF: check --force-exclude -- pkg/a.py"'* ]]
}

@test "a changed py file is checked and a ruff failure blocks with its output" {
    printf 'import os\n' > "${REPO}/pkg/a.py"
    run_hook
    [ "$status" -eq 0 ]
    [[ ${output} == *'"decision": "block"'* ]]
    [[ ${output} == *'RUFF: check --force-exclude -- pkg/a.py'* ]]
}

@test "a passing ruff run lets the agent stop" {
    printf '#!/bin/bash\nexit 0\n' > "${BATS_TEST_TMPDIR}/bin/ruff"
    printf 'x = 1\n' > "${REPO}/pkg/a.py"
    run_hook
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}

@test "every agent package ships the same script and wires it to its stop event" {
    local agent
    for agent in copilot cursor; do
        cmp "${HOOK}" "${ROOT}/.apm/packages/python-hooks-${agent}/.apm/hooks/scripts/ruff_check.sh"
    done
    jq -e '.hooks.Stop[0].hooks[0].command == "./scripts/ruff_check.sh"' "${ROOT}/.apm/packages/python-hooks-claude/.apm/hooks/ruff-check.json"
    jq -e '.hooks.agentStop[0].bash == "./scripts/ruff_check.sh"' "${ROOT}/.apm/packages/python-hooks-copilot/.apm/hooks/ruff-check.json"
    jq -e '.hooks.stop[0].command == "./scripts/ruff_check.sh"' "${ROOT}/.apm/packages/python-hooks-cursor/.apm/hooks/ruff-check.json"
}

@test "no changed Python file skips the check" {
    printf 'echo hi\n' > "${REPO}/run.sh"
    printf 'y\n' > "${REPO}/readme.md"
    run_hook
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}

@test "no ruff on PATH skips the check" {
    if PATH=/usr/bin:/bin command -v ruff > /dev/null 2>&1; then
        skip "ruff is installed in a system directory"
    fi
    printf 'import os\n' > "${REPO}/pkg/a.py"
    run bash -c "cd '${REPO}' && PATH=/usr/bin:/bin bash '${HOOK}' <<< '${STOP_JSON}'"
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}
