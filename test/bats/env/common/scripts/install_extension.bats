#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154
bats_require_minimum_version 1.5.0

# Tests for env/common/scripts/install_extension.sh
#
# Use cases:
# - installs the pinned gh-aw and gh-actions-lock when both are missing, and honours GH_AW_VERSION and GH_ACTIONS_LOCK_VERSION
# - skips extensions that gh already lists
# - warns once per failed install and still exits 0
# - is silent without gh
# - prints usage on --help and rejects an unknown argument

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    REPO_ROOT="$(bats_workspace_root)"
    SCRIPT="${REPO_ROOT}/env/common/scripts/install_extension.sh"
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    CALL_LOG="${BATS_TEST_TMPDIR}/calls.log"
    mkdir -p "${MOCK_BIN}"
    : > "${CALL_LOG}"
}

# write_gh_mock: Install a gh mock; $1 = installed extension list output, $2 = install exit status
write_gh_mock() {
    cat > "${MOCK_BIN}/gh" << EOF
#!/usr/bin/env bash
echo "\$*" >> "${CALL_LOG}"
if [[ "\$1 \$2" == "extension list" ]]; then
    printf '%s' "$1"
    exit 0
fi
exit $2
EOF
    chmod +x "${MOCK_BIN}/gh"
}

@test "honours GH_ACTIONS_LOCK_VERSION" {
    write_gh_mock "" 0
    run env PATH="${MOCK_BIN}:${PATH}" GH_ACTIONS_LOCK_VERSION=v9.9.9 bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    grep -qx "extension install github/gh-actions-lock --pin v9.9.9" "${CALL_LOG}"
}

@test "honours GH_AW_VERSION" {
    write_gh_mock "" 0
    run env PATH="${MOCK_BIN}:${PATH}" GH_AW_VERSION=v9.9.9 bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    grep -qx "extension install github/gh-aw --pin v9.9.9" "${CALL_LOG}"
}

@test "installs gh-aw and the pinned gh-actions-lock when both are missing" {
    write_gh_mock "" 0
    run env PATH="${MOCK_BIN}:${PATH}" bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    grep -qx "extension install github/gh-aw --pin v1.5.0" "${CALL_LOG}"
    grep -qx "extension install github/gh-actions-lock --pin v0.5.1" "${CALL_LOG}"
}

@test "is silent without gh" {
    if PATH=/usr/bin:/bin command -v gh > /dev/null 2>&1; then
        skip "gh is on the system PATH"
    fi
    run env PATH=/usr/bin:/bin bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "prints usage on --help and rejects an unknown argument" {
    run bash "${SCRIPT}" --help
    [ "$status" -eq 0 ]
    [[ $output == *"Usage: install_extension.sh"* ]]
    run --separate-stderr bash "${SCRIPT}" --bogus
    [ "$status" -eq 1 ]
    [[ $stderr == *"Unknown argument: --bogus"* ]]
}

@test "skips extensions that are already installed" {
    write_gh_mock "gh aw	github/gh-aw	v1
gh actions-lock	github/gh-actions-lock	v0.5.1
" 0
    run env PATH="${MOCK_BIN}:${PATH}" bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    run ! grep -q "extension install" "${CALL_LOG}"
}

@test "warns once per failed install and still exits 0" {
    write_gh_mock "" 1
    run --separate-stderr env PATH="${MOCK_BIN}:${PATH}" bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    [[ $stderr == *"failed: github/gh-aw"* ]]
    [[ $stderr == *"failed: github/gh-actions-lock"* ]]
}
