#!/usr/bin/env bats
# shellcheck disable=SC2034,SC2154

# Tests for .github/actions/vscode-extensions-update-pins/lib/pin_versions.sh
#
# Use cases:
# - engine_allows accepts everything without a VS Code version and compares the engines.vscode minimum otherwise (equal is allowed)
# - extract_pins lists uncommented "publisher.name@version" entries only
# - rewrite_pin changes one pin and leaves commented and other entries unchanged

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TARGET_LIB="$(bats_workspace_root)/.github/actions/vscode-extensions-update-pins/lib/pin_versions.sh"

setup() {
    command -v node > /dev/null 2>&1 || skip "node is required"
    # shellcheck disable=SC1090
    source "${TARGET_LIB}"
    FILE="${BATS_TEST_TMPDIR}/devcontainer.json"
    cat > "${FILE}" << 'JSON'
{ "customizations": { "vscode": { "extensions": [
  "a.one@1.0.0",
  "b.two",
  // "a.one@0.1.0",
  "c.three@3.0.0" // note
] } } }
JSON
}

@test "engine_allows accepts a range without a VS Code version" {
    run engine_allows "^1.200.0" ""
    [ "${status}" -eq 0 ]
}

@test "engine_allows allows an equal minimum and rejects a newer one" {
    run engine_allows "^1.99.3" "1.99.3"
    [ "${status}" -eq 0 ]
    run engine_allows ">=1.100.0" "1.99.3"
    [ "${status}" -eq 1 ]
}

@test "engine_allows ignores an unparsable range" {
    run engine_allows "*" "1.99.3"
    [ "${status}" -eq 0 ]
}

@test "extract_pins lists only uncommented pinned entries" {
    run extract_pins "${FILE}"
    [ "${status}" -eq 0 ]
    [ "${output}" = $'a.one@1.0.0\nc.three@3.0.0' ]
}

@test "rewrite_pin changes one pin and keeps commented and unpinned entries" {
    rewrite_pin "${FILE}" "a.one" "1.0.0" "1.1.0"
    grep -q '"a.one@1.1.0",' "${FILE}"
    grep -q '// "a.one@0.1.0",' "${FILE}"
    grep -q '"b.two",' "${FILE}"
    grep -q '"c.three@3.0.0" // note' "${FILE}"
}
