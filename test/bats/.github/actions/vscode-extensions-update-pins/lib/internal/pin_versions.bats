#!/usr/bin/env bats
# shellcheck disable=SC2034,SC2154

# Tests for .github/actions/vscode-extensions-update-pins/lib/internal/pin_versions.sh
#
# Use cases:
# - pin_versions_engine_allows accepts everything without a VS Code version and compares the engines.vscode minimum otherwise (equal is allowed)
# - pin_versions_extract lists uncommented "publisher.name@version" entries only
# - pin_versions_rewrite changes one pin and leaves commented and other entries unchanged

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TARGET_LIB="$(bats_workspace_root)/.github/actions/vscode-extensions-update-pins/lib/internal/_init.sh"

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

@test "pin_versions_engine_allows accepts a range without a VS Code version" {
    run pin_versions_engine_allows "^1.200.0" ""
    [ "${status}" -eq 0 ]
}

@test "pin_versions_engine_allows allows an equal minimum and rejects a newer one" {
    run pin_versions_engine_allows "^1.99.3" "1.99.3"
    [ "${status}" -eq 0 ]
    run pin_versions_engine_allows ">=1.100.0" "1.99.3"
    [ "${status}" -eq 1 ]
}

@test "pin_versions_engine_allows ignores an unparsable range" {
    run pin_versions_engine_allows "*" "1.99.3"
    [ "${status}" -eq 0 ]
}

@test "pin_versions_extract lists only uncommented pinned entries" {
    run pin_versions_extract "${FILE}"
    [ "${status}" -eq 0 ]
    [ "${output}" = $'a.one@1.0.0\nc.three@3.0.0' ]
}

@test "pin_versions_rewrite changes one pin and keeps commented and unpinned entries" {
    pin_versions_rewrite "${FILE}" "a.one" "1.0.0" "1.1.0"
    grep -q '"a.one@1.1.0",' "${FILE}"
    grep -q '// "a.one@0.1.0",' "${FILE}"
    grep -q '"b.two",' "${FILE}"
    grep -q '"c.three@3.0.0" // note' "${FILE}"
}
