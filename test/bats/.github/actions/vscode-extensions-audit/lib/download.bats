#!/usr/bin/env bats

# Tests for .github/actions/vscode-extensions-audit/lib/download.sh
#
# Use cases:
# - the openvsx download uses the universal build when it exists, else linux-x64 for extensions published only as platform builds
# - the openvsx download queries the latest version when no version is pinned
# - the openvsx download fails when no usable build exists or the download URL is not on open-vsx.org
# - the marketplace download goes through vsix-audit download and never calls curl
# - the marketplace download does not change the mode of files the container wrote (owned by another uid on a runner)

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TARGET_SCRIPT="$(bats_workspace_root)/.github/actions/vscode-extensions-audit/lib/download.sh"

setup() {
    command -v jq > /dev/null 2>&1 || skip "jq is required"
    FIXTURE_DIR="${BATS_TEST_TMPDIR}/fixture"
    mkdir -p "${FIXTURE_DIR}/bin" "${FIXTURE_DIR}/tmp"
    cat > "${FIXTURE_DIR}/bin/docker" << 'STUB'
#!/bin/bash
echo "docker $*" >> "${CALLS_LOG}"
STUB
    cat > "${FIXTURE_DIR}/bin/curl" << 'STUB'
#!/bin/bash
out=""
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    [[ ${args[i]} == "-o" ]] && out="${args[i + 1]}"
done
echo "curl ${args[*]: -1}" >> "${CALLS_LOG}"
if [[ -n ${out} ]]; then echo vsix > "${out}"; else cat "${API_JSON}"; fi
STUB
    chmod +x "${FIXTURE_DIR}/bin/docker" "${FIXTURE_DIR}/bin/curl"
}

# run_download <registry> <entry> <api_json>: run the script with docker and curl stubbed.
# The API stub returns <api_json>; a curl with -o writes a placeholder VSIX; calls are logged.
run_download() {
    printf '%s\n' "$2" > "${FIXTURE_DIR}/tmp/vsix-ids.txt"
    printf '%s' "$3" > "${FIXTURE_DIR}/api.json"
    : > "${FIXTURE_DIR}/calls.log"
    run env PATH="${FIXTURE_DIR}/bin:${PATH}" CALLS_LOG="${FIXTURE_DIR}/calls.log" API_JSON="${FIXTURE_DIR}/api.json" \
        RUNNER_TEMP="${FIXTURE_DIR}/tmp" REGISTRY="$1" VSIX_AUDIT_DIGEST="sha256:abc" bash "${TARGET_SCRIPT}"
}

@test "marketplace goes through vsix-audit download and never calls curl" {
    run_download marketplace "a.b@1.0.0" '{}'
    [ "${status}" -eq 0 ]
    grep -q "download a.b@1.0.0 -o /work" "${FIXTURE_DIR}/calls.log"
    run grep -q "^curl" "${FIXTURE_DIR}/calls.log"
    [ "${status}" -eq 1 ]
}

@test "marketplace leaves files written by the container untouched" {
    cat > "${FIXTURE_DIR}/bin/docker" << 'STUB'
#!/bin/bash
echo "docker $*" >> "${CALLS_LOG}"
if [[ $* == *" download "* ]]; then echo vsix > "${RUNNER_TEMP}/vsix/a.b-1.0.0.vsix"; fi
STUB
    cat > "${FIXTURE_DIR}/bin/chmod" << 'STUB'
#!/bin/bash
for arg in "$@"; do
    # a file owned by another uid cannot be changed by the runner user, so neither a direct nor a recursive change may reach it
    [[ ${arg} == *.vsix || ${arg} == -R ]] && exit 1
done
exec /bin/chmod "$@"
STUB
    chmod +x "${FIXTURE_DIR}/bin/docker" "${FIXTURE_DIR}/bin/chmod"
    run_download marketplace "a.b@1.0.0" '{}'
    [ "${status}" -eq 0 ]
}

@test "openvsx downloads are readable by other users" {
    run_download openvsx "a.b@1.0.0" '{"downloads":{"universal":"https://open-vsx.org/d/b.vsix"}}'
    [ "${status}" -eq 0 ]
    [[ "$(stat -c '%a' "${FIXTURE_DIR}/tmp/vsix/a.b-1.0.0.vsix")" == *4 ]]
}

@test "openvsx fails when the download URL is not on open-vsx.org" {
    run_download openvsx "a.b@1.0.0" '{"downloads":{"universal":"https://example.invalid/b.vsix"}}'
    [ "${status}" -eq 1 ]
    [[ ${output} == *"unexpected Open VSX download URL"* ]]
    [ ! -e "${FIXTURE_DIR}/tmp/vsix/a.b-1.0.0.vsix" ]
}

@test "openvsx fails when the extension has neither a universal nor a linux-x64 build" {
    run_download openvsx "a.b@1.0.0" '{"downloads":{"darwin-arm64":"https://open-vsx.org/d/b.vsix"}}'
    [ "${status}" -eq 1 ]
    [[ ${output} == *"no universal or linux-x64 build on Open VSX: a.b@1.0.0"* ]]
}

@test "openvsx falls back to linux-x64 when the extension has no universal build" {
    run_download openvsx "anthropic.claude-code@2.1.326" \
        '{"downloads":{"darwin-arm64":"https://open-vsx.org/d/darwin.vsix","linux-x64":"https://open-vsx.org/d/linux-x64.vsix"}}'
    [ "${status}" -eq 0 ]
    grep -q "curl https://open-vsx.org/api/anthropic/claude-code/2.1.326$" "${FIXTURE_DIR}/calls.log"
    grep -q "curl https://open-vsx.org/d/linux-x64.vsix$" "${FIXTURE_DIR}/calls.log"
    run grep -q "download" "${FIXTURE_DIR}/calls.log"
    [ "${status}" -eq 1 ]
    [ -f "${FIXTURE_DIR}/tmp/vsix/anthropic.claude-code-2.1.326.vsix" ]
}

@test "openvsx queries the latest version when no version is pinned" {
    run_download openvsx "a.b" '{"downloads":{"universal":"https://open-vsx.org/d/b.vsix"}}'
    [ "${status}" -eq 0 ]
    grep -q "curl https://open-vsx.org/api/a/b$" "${FIXTURE_DIR}/calls.log"
    [ -f "${FIXTURE_DIR}/tmp/vsix/a.b.vsix" ]
}

@test "openvsx uses the universal build when it exists" {
    run_download openvsx "a.b@1.0.0" \
        '{"downloads":{"universal":"https://open-vsx.org/d/universal.vsix","linux-x64":"https://open-vsx.org/d/linux-x64.vsix"}}'
    [ "${status}" -eq 0 ]
    grep -q "curl https://open-vsx.org/d/universal.vsix$" "${FIXTURE_DIR}/calls.log"
    run grep -q "linux-x64" "${FIXTURE_DIR}/calls.log"
    [ "${status}" -eq 1 ]
}
