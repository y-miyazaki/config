#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/token/measure_context_mode.sh
#
# Use cases:
# - --help prints the usage and exits 0; an unknown option or an option without a value exits 1
# - a missing repository, a package directory without server.mjs / hook.mjs, a node older than
#   24.15 and a failing npm install each exit 1 with a message that names the cause
# - with --package-dir the script runs the server and the hook, prints the byte table (saved
#   percentage from the raw size), the recall verdict and the hook verdicts, and reports isolation PASS
# - a recall miss (ctx_search echoes the query without the matching line) exits 1; a tool error reply
#   exits non-zero; a hook error log is reported as error
# - npm and the server run with a temporary HOME; a repository change is reported as an isolation failure
# - a hook error is reported per call; a shell command that exits non-zero is not a tool failure
# - a relative --package-dir and a non-git --repo are handled; node 25 is accepted
# - a child process that changes ~/.context-mode is reported as an isolation FAIL and exits 1
# - a server that writes non-JSON to stdout exits 1; a non-object hookSpecificOutput is a hook error
# - the temporary work directory is removed after the run
bats_require_minimum_version 1.5.0

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/shell_tool_mock.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    SCRIPT="${ROOT}/scripts/self/token/measure_context_mode.sh"
    HOME="${BATS_TEST_TMPDIR}/home"
    export HOME
    mkdir -p "${HOME}/.claude"
    : > "${HOME}/.claude/settings.json"
    TMPDIR="${BATS_TEST_TMPDIR}/tmp"
    export TMPDIR
    mkdir -p "${TMPDIR}"
    PKG="${BATS_TEST_TMPDIR}/pkg"
    mkdir -p "${PKG}"
    : > "${PKG}/server.mjs"
    : > "${PKG}/hook.mjs"
    REPO="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${REPO}"
    printf 'a\n' > "${REPO}/a.txt"
    bats_git_commit "${REPO}" "init"
    mock_shell_tool_setup
    mock_tool_write node << 'EOF'
#!/bin/bash
if [[ $1 == --version ]]; then
    echo "${FAKE_NODE_VERSION:-v24.20.0}"
    exit 0
fi
[[ -f $1 ]] || exit 1
case "$1" in
    */server.mjs)
        if [[ -n ${FAKE_TOUCH:-} ]]; then
            mkdir -p "$(dirname "${FAKE_TOUCH}")"
            : > "${FAKE_TOUCH}"
        fi
        if [[ -n ${FAKE_WRITE_HOME:-} ]]; then
            mkdir -p "${HOME}/.context-mode"
            : > "${HOME}/.context-mode/context.db"
        fi
        while IFS= read -r line; do
            id="$(sed -n 's/.*"id": *\([0-9][0-9]*\).*/\1/p' <<< "${line}")"
            [[ -z ${id} ]] && continue
            if [[ -n ${FAKE_NON_JSON:-} ]]; then
                echo "npm warn stray line on stdout"
            fi
            if [[ -n ${FAKE_ERROR:-} ]] && grep -q ctx_execute <<< "${line}"; then
                printf '{"jsonrpc":"2.0","id":%s,"error":{"code":-1,"message":"boom"}}\n' "${id}"
                continue
            fi
            if [[ -n ${FAKE_EXIT_FAIL:-} ]] && grep -q ctx_execute <<< "${line}"; then
                printf '{"jsonrpc":"2.0","id":%s,"result":{"content":[{"type":"text","text":"exit 3 boom"}],"isError":true}}\n' "${id}"
                continue
            fi
            text="out"
            if grep -q '"intent"' <<< "${line}"; then
                text="outintent"
            fi
            if grep -q ctx_search <<< "${line}"; then
                text='Query SENTINEL-7777:'
                if [[ -z ${FAKE_NO_SENTINEL:-} ]]; then
                    text="line 1500 SENTINEL-7777 found"
                fi
            fi
            printf '{"jsonrpc":"2.0","id":%s,"result":{"content":[{"type":"text","text":"%s"}]}}\n' "${id}" "${text}"
        done
        ;;
    */hook.mjs)
        input="$(cat)"
        if [[ -n ${FAKE_HOOK_ERROR:-} ]]; then
            mkdir -p "${HOME}/.context-mode"
            echo "hook failed" >> "${HOME}/.context-mode/hook-errors.log"
        fi
        if [[ -n ${FAKE_HOOK_ERROR_ONCE:-} && ! -e "${HOME}/.context-mode/hook-errors.log" ]]; then
            mkdir -p "${HOME}/.context-mode"
            echo "hook failed" > "${HOME}/.context-mode/hook-errors.log"
        fi
        if ! grep -q offset <<< "${input}"; then
            if [[ -n ${FAKE_HOOK_STRING_OUTPUT:-} ]]; then
                echo '{"hookSpecificOutput": "deny"}'
            else
                echo '{"hookSpecificOutput": {"permissionDecision": "deny"}}'
            fi
        fi
        ;;
esac
EOF
}

teardown() {
    mock_shell_tool_teardown
}

@test "--help prints the usage and exits 0" {
    run bash "${SCRIPT}" --help
    [ "${status}" -eq 0 ]
    [[ ${output} == *"Usage: measure_context_mode.sh"* ]]
}

@test "a child process that changes ~/.context-mode is reported as an isolation failure" {
    run env FAKE_TOUCH="${HOME}/.context-mode/leak" bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"changed: FAIL"* ]]
}

@test "a failing npm install exits 1 and names the version" {
    mock_tool_write npm << 'EOF'
#!/bin/bash
exit 1
EOF
    run bash "${SCRIPT}" --repo "${REPO}" --version 9.9.9
    [ "${status}" -eq 1 ]
    [[ ${output} == *"context-mode@9.9.9 failed"* ]]
}

@test "a hook error is not carried over to the next hook call" {
    run env FAKE_HOOK_ERROR_ONCE=1 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"full Read of a 140904-byte file: error"* ]]
    [[ ${output} == *"Read with offset and limit: allow"* ]]
}

@test "a hook error log is reported as error, not allow" {
    run env FAKE_HOOK_ERROR=1 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"full Read of a 140904-byte file: error"* ]]
}

@test "a hookSpecificOutput that is not an object is reported as a hook error" {
    run env FAKE_HOOK_STRING_OUTPUT=1 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"full Read of a 140904-byte file: error"* ]]
}

@test "a missing repository exits 1" {
    run bash "${SCRIPT}" --package-dir "${PKG}" --repo "${BATS_TEST_TMPDIR}/nope"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"repository not found"* ]]
}

@test "a package directory without server.mjs exits 1" {
    rm -f "${PKG}/server.mjs"
    run bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"has no server.mjs / hook.mjs"* ]]
}

@test "a recall miss exits 1" {
    run env FAKE_NO_SENTINEL=1 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"ctx_search finds a line from the middle of the synthetic output: FAIL"* ]]
}

@test "a relative --package-dir is resolved against the caller's directory" {
    export SCRIPT REPO
    run bash -c 'cd "${BATS_TEST_TMPDIR}" && bash "${SCRIPT}" --package-dir pkg --repo "${REPO}"'
    [ "${status}" -eq 0 ]
}

@test "a repository change is reported as an isolation failure" {
    run env FAKE_TOUCH="${REPO}/new.txt" bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"changed: FAIL"* ]]
}

@test "a repository that is not a git repository exits 1" {
    mkdir -p "${BATS_TEST_TMPDIR}/plain"
    run bash "${SCRIPT}" --package-dir "${PKG}" --repo "${BATS_TEST_TMPDIR}/plain"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"not a git repository"* ]]
}

@test "a server that writes non-JSON to stdout exits 1" {
    run env FAKE_NON_JSON=1 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"non-JSON"* ]]
}

@test "a shell command that exits non-zero is a normal result, not a tool failure" {
    run env FAKE_EXIT_FAIL=1 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
}

@test "a tool error reply exits non-zero instead of counting as a saving" {
    run env FAKE_ERROR=1 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"ctx_execute failed"* ]]
}

@test "an option without a value exits 1" {
    run bash "${SCRIPT}" --version
    [ "${status}" -eq 1 ]
    [[ ${output} == *"requires a value"* ]]
}

@test "an unknown option exits 1" {
    run bash "${SCRIPT}" --bogus
    [ "${status}" -eq 1 ]
    [[ ${output} == *"Unknown option: --bogus"* ]]
}

@test "node 24.15 is accepted" {
    run env FAKE_NODE_VERSION=v24.15.0 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
}

@test "node 25 is accepted" {
    run env FAKE_NODE_VERSION=v25.0.0 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
}

@test "node older than 24.15 exits 1" {
    run env FAKE_NODE_VERSION=v24.14.9 bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"node >= 24.15 is required (found 24.14.9)"* ]]
}

@test "npm and the server run with a temporary HOME and the real HOME stays untouched" {
    mock_tool_write npm << 'EOF'
#!/bin/bash
echo "${HOME}" > "${NPM_HOME_LOG}"
while [[ $# -gt 0 ]]; do
    if [[ $1 == --prefix ]]; then
        prefix="$2"
    fi
    shift
done
mkdir -p "${prefix}/node_modules/context-mode"
: > "${prefix}/node_modules/context-mode/server.mjs"
: > "${prefix}/node_modules/context-mode/hook.mjs"
EOF
    run env NPM_HOME_LOG="${BATS_TEST_TMPDIR}/npm_home" FAKE_WRITE_HOME=1 bash "${SCRIPT}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"unchanged: PASS"* ]]
    [ ! -e "${HOME}/.context-mode" ]
    [[ "$(cat "${BATS_TEST_TMPDIR}/npm_home")" == "${TMPDIR}"/* ]]
}

@test "prints the byte table, recall and hook verdicts and keeps the environment unchanged" {
    run bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"| synthetic 2000-line log | 140904 | 3 | 9 | 100% |"* ]]
    [[ ${output} == *"ctx_search finds a line from the middle of the synthetic output: PASS"* ]]
    [[ ${output} == *"full Read of a 140904-byte file: deny"* ]]
    [[ ${output} == *"Read with offset and limit: allow"* ]]
    [[ ${output} == *"unchanged: PASS"* ]]
}

@test "removes the temporary work directory" {
    run bash "${SCRIPT}" --package-dir "${PKG}" --repo "${REPO}"
    [ "${status}" -eq 0 ]
    run find "${TMPDIR}" -mindepth 1 -not -path "${SHELL_TOOL_MOCK_DIR}*"
    [ -z "${output}" ]
}
