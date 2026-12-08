#!/usr/bin/env bats

# Tests for .github/actions/loop-detect/lib/internal/detect_script.sh
#
# Use cases:
# - detect_script_resolve_path resolves a relative path against the current directory
# - detect_script_resolve_path keeps an absolute path
# - detect_script_resolve_path prints the real path of a symlinked script
# - detect_script_resolve_path fails with an error annotation when the file is missing
# - detect_script_resolve_path fails for a directory
# - detect_script_resolve_path fails for an empty path

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-detect/lib/internal/_init.sh"
    WORK="$(cd "${BATS_TEST_TMPDIR}" && pwd -P)/work"
    mkdir -p "${WORK}/.agents"
    : > "${WORK}/.agents/detect.sh"
    export WORK
}

@test "detect_script_resolve_path fails for a directory" {
    run bash -c 'cd "${WORK}" && source "$1" && detect_script_resolve_path .agents' _ "$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"::error::DETECT_SCRIPT not found: ${WORK}/.agents"* ]]
}

@test "detect_script_resolve_path fails for an empty path" {
    run bash -c 'cd "${WORK}" && source "$1" && detect_script_resolve_path ""' _ "$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"::error::DETECT_SCRIPT not found"* ]]
}

@test "detect_script_resolve_path fails with an error annotation when the file is missing" {
    run bash -c 'cd "${WORK}" && source "$1" && detect_script_resolve_path .agents/missing.sh' _ "$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"::error::DETECT_SCRIPT not found: ${WORK}/.agents/missing.sh"* ]]
}

@test "detect_script_resolve_path keeps an absolute path" {
    run detect_script_resolve_path "${WORK}/.agents/detect.sh"
    [ "${status}" -eq 0 ]
    [ "${output}" = "${WORK}/.agents/detect.sh" ]
}

@test "detect_script_resolve_path prints the real path of a symlinked script" {
    ln -s "${WORK}/.agents/detect.sh" "${WORK}/link.sh"
    run detect_script_resolve_path "${WORK}/link.sh"
    [ "${status}" -eq 0 ]
    [ "${output}" = "${WORK}/.agents/detect.sh" ]
}

@test "detect_script_resolve_path resolves a relative path against the current directory" {
    run bash -c 'cd "${WORK}" && source "$1" && detect_script_resolve_path .agents/detect.sh' _ "$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    [ "${status}" -eq 0 ]
    [ "${output}" = "${WORK}/.agents/detect.sh" ]
}
