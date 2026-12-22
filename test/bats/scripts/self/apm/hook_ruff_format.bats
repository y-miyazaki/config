#!/usr/bin/env bats

# Tests for .apm/packages/python-hooks-*/.apm/hooks/scripts/ruff_format.sh
#
# Use cases:
# - a changed .py file is formatted, with `--` before the file list, and a clean run prints nothing
# - a ruff format failure is reported to Claude Code PostToolUse as additionalContext
# - no changed Python file or no ruff on PATH skips the formatter
# - the formatter keeps no blocked state
# - every agent package ships the same script and wires it to its post-edit event

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    HOOK="${ROOT}/.apm/packages/python-hooks-claude/.apm/hooks/scripts/ruff_format.sh"
    REPO="${BATS_TEST_TMPDIR}/repo"
    CALLS="${BATS_TEST_TMPDIR}/ruff.calls"
    POST_JSON='{"hook_event_name":"PostToolUse","tool_name":"Edit","session_id":"s1"}'
    export TMPDIR="${BATS_TEST_TMPDIR}/state-tmp"
    bats_git_fresh_repo "${REPO}"
    mkdir -p "${TMPDIR}" "${BATS_TEST_TMPDIR}/bin" "${REPO}/pkg"

    # Stub that records its arguments and succeeds
    cat > "${BATS_TEST_TMPDIR}/bin/ruff" << STUB
#!/bin/bash
echo "\$*" >> '${CALLS}'
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/ruff"

    printf 'x\n' > "${REPO}/readme.md"
    bats_git_commit "${REPO}" init
}

run_hook() {
    run bash -c "cd '${REPO}' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH bash '${HOOK}' <<< '${POST_JSON}'"
}

@test "a changed py file is formatted and a clean run prints nothing" {
    printf 'x=1\n' > "${REPO}/pkg/a.py"
    run_hook
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
    [ "$(cat "${CALLS}")" = "format --force-exclude -- pkg/a.py" ]
}

@test "a ruff format failure is reported to Claude Code PostToolUse as additionalContext" {
    printf '#!/bin/bash\necho "error: Failed to parse pkg/a.py"\nexit 2\n' > "${BATS_TEST_TMPDIR}/bin/ruff"
    printf 'def (\n' > "${REPO}/pkg/a.py"
    run_hook
    [ "$status" -eq 0 ]
    [ "$(jq -r '.hookSpecificOutput.hookEventName' <<< "${output}")" = "PostToolUse" ]
    [[ $(jq -r '.hookSpecificOutput.additionalContext' <<< "${output}") == *'ruff format failed on Python files:'*'Failed to parse pkg/a.py'* ]]
}

@test "every agent package ships the same script and wires it to its post-edit event" {
    local agent
    for agent in copilot cursor; do
        cmp "${HOOK}" "${ROOT}/.apm/packages/python-hooks-${agent}/.apm/hooks/scripts/ruff_format.sh"
    done
    jq -e '.hooks.PostToolUse[0].matcher == "Edit|Write" and .hooks.PostToolUse[0].hooks[0].command == "./scripts/ruff_format.sh"' "${ROOT}/.apm/packages/python-hooks-claude/.apm/hooks/ruff-format.json"
    jq -e '.hooks.postToolUse[0].bash == "./scripts/ruff_format.sh"' "${ROOT}/.apm/packages/python-hooks-copilot/.apm/hooks/ruff-format.json"
    jq -e '.hooks.afterFileEdit[0].command == "./scripts/ruff_format.sh"' "${ROOT}/.apm/packages/python-hooks-cursor/.apm/hooks/ruff-format.json"
}

@test "no changed Python file skips the formatter" {
    printf 'y\n' > "${REPO}/readme.md"
    run_hook
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
    [ ! -e "${CALLS}" ]
}

@test "no ruff on PATH skips the formatter" {
    if PATH=/usr/bin:/bin command -v ruff > /dev/null 2>&1; then
        skip "ruff is installed in a system directory"
    fi
    printf 'x=1\n' > "${REPO}/pkg/a.py"
    run bash -c "cd '${REPO}' && PATH=/usr/bin:/bin bash '${HOOK}' <<< '${POST_JSON}'"
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}

@test "the formatter keeps no blocked state" {
    printf '#!/bin/bash\nexit 1\n' > "${BATS_TEST_TMPDIR}/bin/ruff"
    printf 'x=1\n' > "${REPO}/pkg/a.py"
    run_hook
    run_hook
    run_hook
    [[ ${output} == *'additionalContext'* ]]
    [ ! -d "${TMPDIR}/hook-state-$(id -u)" ]
}
