#!/usr/bin/env bats

# Tests for .github/actions/lib/vscode-extensions/check_registry.sh
#
# Use cases:
# - marketplace and openvsx are accepted
# - any other value, including an empty one, is rejected with a status and a message, without exiting the shell
# - running the file as a script checks its first argument

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TARGET_LIB="$(bats_workspace_root)/.github/actions/lib/vscode-extensions/check_registry.sh"

setup() {
    # shellcheck disable=SC1090
    source "${TARGET_LIB}"
}

@test "check_registry accepts marketplace and openvsx" {
    run check_registry marketplace
    [ "${status}" -eq 0 ]
    run check_registry openvsx
    [ "${status}" -eq 0 ]
}

@test "check_registry rejects other values and returns instead of exiting" {
    run check_registry npm
    [ "${status}" -eq 1 ]
    [[ ${output} == *"registry must be marketplace or openvsx: npm"* ]]
    run check_registry ""
    [ "${status}" -eq 1 ]
}

@test "the file runs as a script" {
    run bash "${TARGET_LIB}" openvsx
    [ "${status}" -eq 0 ]
    run bash "${TARGET_LIB}" bogus
    [ "${status}" -eq 1 ]
}
