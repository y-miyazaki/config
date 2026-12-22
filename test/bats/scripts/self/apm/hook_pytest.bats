#!/usr/bin/env bats

# Tests for .apm/packages/python-hooks-*/.apm/hooks/scripts/pytest.sh
#
# Use cases:
# - a changed .py file runs pytest, and a pytest failure blocks with its output
# - a passing pytest run, or one that collects no tests (exit 5), lets the agent stop
# - no changed Python file or no pytest on PATH skips pytest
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
    HOOK="${ROOT}/.apm/packages/python-hooks-claude/.apm/hooks/scripts/pytest.sh"
    REPO="${BATS_TEST_TMPDIR}/repo"
    STOP_JSON='{"hook_event_name":"Stop","stop_hook_active":false,"session_id":"s1"}'
    export TMPDIR="${BATS_TEST_TMPDIR}/state-tmp"
    bats_git_fresh_repo "${REPO}"
    mkdir -p "${TMPDIR}" "${BATS_TEST_TMPDIR}/bin" "${REPO}/pkg"
    unset HOOK_BLOCK_LIMIT

    # Stub that records the checked files and fails so the hook reports them
    cat > "${BATS_TEST_TMPDIR}/bin/pytest" << 'STUB'
#!/bin/bash
echo "PYTEST: $*"
exit 1
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/pytest"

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
    [[ ${output} == *'"followup_message": "pytest failed: PYTEST:'* ]]
}

@test "a changed py file runs pytest and a pytest failure blocks with its output" {
    printf 'import os\n' > "${REPO}/pkg/a.py"
    run_hook
    [ "$status" -eq 0 ]
    [[ ${output} == *'"decision": "block"'* ]]
    [[ ${output} == *'PYTEST:'* ]]
}

@test "a passing pytest run lets the agent stop" {
    printf '#!/bin/bash\nexit 0\n' > "${BATS_TEST_TMPDIR}/bin/pytest"
    printf 'x = 1\n' > "${REPO}/pkg/a.py"
    run_hook
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}

@test "every agent package ships the same script and wires it to its stop event" {
    local agent
    for agent in copilot cursor; do
        cmp "${HOOK}" "${ROOT}/.apm/packages/python-hooks-${agent}/.apm/hooks/scripts/pytest.sh"
    done
    jq -e '.hooks.Stop[0].hooks[0].command == "./scripts/pytest.sh"' "${ROOT}/.apm/packages/python-hooks-claude/.apm/hooks/pytest.json"
    jq -e '.hooks.agentStop[0].bash == "./scripts/pytest.sh"' "${ROOT}/.apm/packages/python-hooks-copilot/.apm/hooks/pytest.json"
    jq -e '.hooks.stop[0].command == "./scripts/pytest.sh"' "${ROOT}/.apm/packages/python-hooks-cursor/.apm/hooks/pytest.json"
}

@test "no changed Python file skips pytest" {
    printf 'echo hi\n' > "${REPO}/run.sh"
    printf 'y\n' > "${REPO}/readme.md"
    run_hook
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}

@test "no pytest on PATH skips pytest" {
    if PATH=/usr/bin:/bin command -v pytest > /dev/null 2>&1; then
        skip "pytest is installed in a system directory"
    fi
    printf 'import os\n' > "${REPO}/pkg/a.py"
    run bash -c "cd '${REPO}' && PATH=/usr/bin:/bin bash '${HOOK}' <<< '${STOP_JSON}'"
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}

@test "pytest finding no tests lets the agent stop" {
    printf '#!/bin/bash\nexit 5\n' > "${BATS_TEST_TMPDIR}/bin/pytest"
    printf 'x = 1\n' > "${REPO}/pkg/a.py"
    run_hook
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}
