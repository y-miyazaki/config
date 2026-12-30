#!/usr/bin/env bats

# Tests for .github/workflows/on-ci-schemaspy-update-checksum.yaml
#
# Use cases:
# - the App token does not exist yet when the script of the pushed tree runs
# - the only trigger is a push to a Renovate branch that changes the JAR pins

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    WORKFLOW="${ROOT}/.github/workflows/on-ci-schemaspy-update-checksum.yaml"
}

@test "the App token is created after the script ran" {
    local script_line token_line
    script_line=$(grep -nF 'run: bash scripts/self/ci/update_jar_checksums.sh' "${WORKFLOW}" | cut -d: -f1)
    token_line=$(grep -nF 'uses: actions/create-github-app-token@' "${WORKFLOW}" | cut -d: -f1)
    [ -n "${script_line}" ]
    [ "${script_line}" -lt "${token_line}" ]
    # No secret is read before the token step
    ! head -n "${script_line}" "${WORKFLOW}" | grep -F 'secrets.' || return 1
}

@test "the only trigger is a push to a Renovate branch that changes pinned_download.sh" {
    local triggers
    triggers=$(sed -n '/^on:$/,/^concurrency:$/p' "${WORKFLOW}")
    [ "$(grep -cE '^  [a-z_]+:' <<< "${triggers}")" -eq 1 ]
    grep -qx '  push:' <<< "${triggers}"
    [ "$(sed -n '/^    branches:$/,/^    paths:$/p' <<< "${triggers}" | grep -c '^      - ')" -eq 1 ]
    # Covers the group branches and the branches of security updates (renovate/maven-<package>-vulnerability)
    grep -qxF '      - "renovate/**"' <<< "${triggers}"
    [ "$(sed -n '/^    paths:$/,/^concurrency:$/p' <<< "${triggers}" | grep -c '^      - ')" -eq 1 ]
    grep -qxF '      - "scripts/db/lib/pinned_download.sh"' <<< "${triggers}"
}
