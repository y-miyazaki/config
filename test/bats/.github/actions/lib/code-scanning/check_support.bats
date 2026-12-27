#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/lib/code-scanning/check_support.sh
#
# Use cases:
# - a private repository is supported only when Code Security is enabled
# - a public repository is supported
# - a failed or unreadable API answer returns 2 with a warning, never "not enabled"

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    export GITHUB_REPOSITORY="owner/repo"
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    printf '%s\n' '#!/bin/bash' \
        'if [[ $* == *code_security* ]]; then printf "%s" "${MOCK_CODE_SECURITY:-}"; exit "${MOCK_SECURITY_RC:-0}"; fi' \
        'printf "%s" "${MOCK_PRIVATE:-}"; exit "${MOCK_PRIVATE_RC:-0}"' > "${BATS_TEST_TMPDIR}/bin/gh"
    chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
    bats_source_rel ".github/actions/lib/code-scanning/check_support.sh"
}

@test "check_support accepts a private repository only with Code Security enabled" {
    export MOCK_PRIVATE=true MOCK_CODE_SECURITY=enabled
    run check_support
    [ "$status" -eq 0 ]
    [ "${output}" = "private" ]
    for MOCK_CODE_SECURITY in "" disabled; do
        run check_support
        [ "$status" -eq 1 ]
    done
}

@test "check_support accepts a public repository" {
    export MOCK_PRIVATE=false
    run check_support
    [ "$status" -eq 0 ]
    [ "${output}" = "public" ]
}

@test "check_support returns 2 with a warning when the API cannot answer" {
    export MOCK_PRIVATE="" MOCK_PRIVATE_RC=1
    run check_support
    [ "$status" -eq 2 ]
    [[ ${output} == *"::warning"* ]]
    export MOCK_PRIVATE_RC=0
    run check_support
    [ "$status" -eq 2 ]
    export MOCK_PRIVATE=true MOCK_SECURITY_RC=1
    run check_support
    [ "$status" -eq 2 ]
    [[ ${output} == *"security settings"* ]]
}
