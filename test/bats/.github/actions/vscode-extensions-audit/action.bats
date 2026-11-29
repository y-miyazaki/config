#!/usr/bin/env bats

# Tests for .github/actions/vscode-extensions-audit/action.yml
#
# Use cases:
# - the scan gates only on the intel and ioc modules without --strict, at critical severity by default
# - the action declares its inputs in alphabetical order
# - entry reading goes through the shared lib/vscode-extensions reader, not an embedded copy

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ACTION_YML="$(bats_workspace_root)/.github/actions/vscode-extensions-audit/action.yml"
}

@test "entry reading uses the shared reader" {
    grep -q 'lib/vscode-extensions/list_entries.js' "${ACTION_YML}"
    run grep -c 'stripJsonc' "${ACTION_YML}"
    [ "${output}" = "0" ]
}

@test "the action declares inputs in alphabetical order" {
    run bash -c 'awk "/^inputs:/ { in_inputs = 1; next } /^outputs:/ { in_inputs = 0 } in_inputs && /^  [a-z_]+:\$/ { gsub(/[ :]/, \"\"); print }" "$1"' _ "${ACTION_YML}"
    [ "${status}" -eq 0 ]
    [ "${output}" = "$(sort <<< "${output}")" ]
    [ "$(wc -l <<< "${output}")" -eq 4 ]
}

@test "the scan gates on the intel and ioc modules without --strict" {
    run grep -E 'scan -r /work' "${ACTION_YML}"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"-m intel,ioc"* ]]
    [[ ${output} != *"--strict"* ]]
    [[ ${output} != *"--require-yara"* ]]
    run awk '/^  severity:$/ { getline; print }' "${ACTION_YML}"
    [[ ${output} == *"default: critical"* ]]
}
