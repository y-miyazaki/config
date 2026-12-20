#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for install.sh

# Use cases:
# - every download URL is pinned to the REPO_REF commit, not a branch
# - the next-steps message tells the user to run prek install
# - --type go fetches the Go pre-commit variant and golangci config only
# - --type terraform fetches the Terraform pre-commit variant and tflint config only
# - a missing or unknown --type exits non-zero without downloading
# - existing files are skipped without any download
# - a failed download leaves neither the destination nor a .part file, so a re-run retries it
# - a target directory that does not exist exits non-zero without downloading
# - a second target_dir argument exits non-zero without downloading
# - an unknown option exits non-zero without downloading
# - --help exits zero

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    REPO_ROOT="$(bats_workspace_root)"
    SCRIPT="${REPO_ROOT}/install.sh"
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    CURL_LOG="${BATS_TEST_TMPDIR}/curl.log"
    TARGET="${BATS_TEST_TMPDIR}/target"
    mkdir -p "${MOCK_BIN}" "${TARGET}"
    cat > "${MOCK_BIN}/curl" << 'EOF2'
#!/usr/bin/env bash
url=""
out=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        -o) out="$2"; shift 2 ;;
        http*) url="$1"; shift ;;
        *) shift ;;
    esac
done
echo "${url}" >> "${CURL_LOG}"
if [[ -n ${CURL_FAIL:-} ]]; then
    echo partial > "${out}"
    exit 22
fi
: > "${out}"
EOF2
    chmod +x "${MOCK_BIN}/curl"
    export CURL_LOG
    export PATH="${MOCK_BIN}:${PATH}"
}

@test "install: --help exits zero" {
    run bash "${SCRIPT}" --help
    [ "${status}" -eq 0 ]
    [[ ${output} == *"Usage: install.sh --type"* ]]
}

@test "install: a failed download leaves no destination or part file" {
    CURL_FAIL=1 run bash "${SCRIPT}" --type go "${TARGET}"
    [ "${status}" -ne 0 ]
    [ -z "$(ls -A "${TARGET}")" ]
    : > "${CURL_LOG}"
    run bash "${SCRIPT}" --type go "${TARGET}"
    [ "${status}" -eq 0 ]
    [ -s "${CURL_LOG}" ]
    [ -f "${TARGET}/.editorconfig" ]
}

@test "install: existing files are skipped without download" {
    run bash "${SCRIPT}" --type go "${TARGET}"
    [ "${status}" -eq 0 ]
    : > "${CURL_LOG}"
    run bash "${SCRIPT}" --type go "${TARGET}"
    [ "${status}" -eq 0 ]
    [ ! -s "${CURL_LOG}" ]
}

@test "install: every download URL is pinned to REPO_REF" {
    ref="$(sed -n 's/^readonly REPO_REF="\([0-9a-f]\{40\}\)".*/\1/p' "${SCRIPT}")"
    [ -n "${ref}" ]
    run bash "${SCRIPT}" --type go "${TARGET}"
    [ "${status}" -eq 0 ]
    [ -s "${CURL_LOG}" ]
    while IFS= read -r url; do
        [ "${url#https://raw.githubusercontent.com/y-miyazaki/config/"${ref}"/}" != "${url}" ]
        [[ ${url} != *"?"* ]]
    done < "${CURL_LOG}"
}

@test "install: --type go fetches the Go variants only" {
    run bash "${SCRIPT}" --type go "${TARGET}"
    [ "${status}" -eq 0 ]
    grep -Eq '/\.pre-commit-config-go\.yaml$' "${CURL_LOG}"
    grep -Eq '/\.golangci\.yaml$' "${CURL_LOG}"
    run ! grep -Eq 'tflint|pre-commit-config-terraform' "${CURL_LOG}"
}

@test "install: --type terraform fetches the Terraform variants only" {
    run bash "${SCRIPT}" --type terraform "${TARGET}"
    [ "${status}" -eq 0 ]
    grep -Eq '/\.pre-commit-config-terraform\.yaml$' "${CURL_LOG}"
    grep -Eq '/\.tflint\.hcl$' "${CURL_LOG}"
    run ! grep -Eq 'golangci|pre-commit-config-go' "${CURL_LOG}"
}

@test "install: missing --type exits non-zero without download" {
    run bash "${SCRIPT}" "${TARGET}"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"--type is required"* ]]
    [ ! -s "${CURL_LOG}" ]
}

@test "install: missing target directory exits non-zero without download" {
    run bash "${SCRIPT}" --type go "${BATS_TEST_TMPDIR}/no-such-dir"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"target directory not found"* ]]
    [ ! -s "${CURL_LOG}" ]
}

@test "install: a second target_dir argument exits non-zero without download" {
    run bash "${SCRIPT}" --type go "${TARGET}" "${BATS_TEST_TMPDIR}/other"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"Unexpected argument"* ]]
    [ ! -s "${CURL_LOG}" ]
}

@test "install: unknown option exits non-zero without download" {
    run bash "${SCRIPT}" --type go --frce "${TARGET}"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"Unknown option: --frce"* ]]
    [ ! -s "${CURL_LOG}" ]
}

@test "install: unknown type exits non-zero without download" {
    run bash "${SCRIPT}" --type rust "${TARGET}"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"Unknown type: rust"* ]]
    [ ! -s "${CURL_LOG}" ]
}

@test "install: next steps tell the user to run prek install" {
    run bash "${SCRIPT}" --type go "${TARGET}"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"prek install && prek install --hook-type commit-msg"* ]]
}
