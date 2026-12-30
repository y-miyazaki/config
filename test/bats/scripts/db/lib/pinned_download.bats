#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/db/lib/pinned_download.sh
#
# Use cases:
# - pinned_sha256 prints the digest of every pinned URL and fails for an unknown URL
# - is_pinned_file accepts only an existing file whose digest equals the pinned value
# - sha256_of prints the SHA-256 of a file
# - download_file installs the file when the digest matches the pinned value
# - download_file warns when it replaces an existing file
# - download_file refuses a URL without a pinned digest before downloading anything
# - download_file leaves neither the destination nor a .part file on a digest mismatch
# - download_file leaves neither the destination nor a .part file when curl fails

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    REPO_ROOT="$(bats_workspace_root)"
    # Read from the library, so a version bump by Renovate does not need a change here
    # shellcheck disable=SC1091
    PINNED_URL="$(source "${REPO_ROOT}/scripts/db/lib/pinned_download.sh" && artifact_url pgsql)"
    # shellcheck disable=SC1091
    PINNED_SUM="$(source "${REPO_ROOT}/scripts/db/lib/pinned_download.sh" && pinned_sha256 "${PINNED_URL}")"
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    CURL_LOG="${BATS_TEST_TMPDIR}/curl.log"
    DEST="${BATS_TEST_TMPDIR}/out.jar"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/curl" << 'EOF2'
#!/usr/bin/env bash
out=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        -o) out="$2"; shift 2 ;;
        *) shift ;;
    esac
done
echo called >> "${CURL_LOG}"
[[ -n ${CURL_FAIL:-} ]] && exit 22
echo content > "${out}"
EOF2
    chmod +x "${MOCK_BIN}/curl"
    export CURL_LOG
    export PATH="${MOCK_BIN}:${PATH}"
}

# run_lib: run a snippet with the library sourced (sha256_of is stubbed to print FAKE_SUM when set)
run_lib() {
    run bash -c '
        source "$1/scripts/lib/all.sh"
        source "$1/scripts/db/lib/pinned_download.sh"
        if [[ -n ${FAKE_SUM:-} ]]; then sha256_of() { echo "${FAKE_SUM}"; }; fi
        '"$1" _ "${REPO_ROOT}"
}

@test "download_file installs the file when the digest matches" {
    FAKE_SUM="${PINNED_SUM}" run_lib "download_file '${PINNED_URL}' '${DEST}'"
    [ "${status}" -eq 0 ]
    [ -f "${DEST}" ]
    [ ! -e "${DEST}.part" ]
}

@test "download_file warns when it replaces an existing file" {
    echo old > "${DEST}"
    FAKE_SUM="${PINNED_SUM}" run_lib "download_file '${PINNED_URL}' '${DEST}'"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"Replacing ${DEST}"* ]]
}

@test "download_file leaves nothing behind when curl fails" {
    CURL_FAIL=1 run_lib "download_file '${PINNED_URL}' '${DEST}'"
    [ "${status}" -ne 0 ]
    [ ! -e "${DEST}" ]
    [ ! -e "${DEST}.part" ]
}

@test "download_file leaves nothing behind on a digest mismatch" {
    FAKE_SUM="0000000000000000000000000000000000000000000000000000000000000000" run_lib "download_file '${PINNED_URL}' '${DEST}'"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"SHA-256 mismatch"* ]]
    [ ! -e "${DEST}" ]
    [ ! -e "${DEST}.part" ]
}

@test "download_file refuses an unpinned URL without downloading" {
    run_lib "download_file 'https://example.com/other.jar' '${DEST}'"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"No pinned SHA-256"* ]]
    [ ! -e "${CURL_LOG}" ]
    [ ! -e "${DEST}" ]
}

@test "pinned_sha256 fails for an unknown URL" {
    run_lib "pinned_sha256 'https://example.com/other.jar'"
    [ "${status}" -eq 1 ]
    [ -z "${output}" ]
}

@test "pinned_sha256 prints a digest for every pinned artifact" {
    for artifact in aws-sdk-core mysql pgsql redshift; do
        run_lib "pinned_sha256 \"\$(artifact_url ${artifact})\""
        [ "${status}" -eq 0 ]
        [[ ${output} =~ ^[0-9a-f]{64}$ ]]
    done
    # shellcheck disable=SC2016 # expanded inside run_lib
    run_lib 'pinned_sha256 "https://github.com/schemaspy/schemaspy/releases/download/${SCHEMASPY_DEFAULT_TAG}/schemaspy-app.jar"'
    [ "${status}" -eq 0 ]
    [[ ${output} =~ ^[0-9a-f]{64}$ ]]
}

@test "sha256_of prints the SHA-256 of a file" {
    printf 'abc' > "${BATS_TEST_TMPDIR}/abc"
    run_lib "sha256_of '${BATS_TEST_TMPDIR}/abc'"
    [ "${status}" -eq 0 ]
    [ "${output}" = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" ] # pragma: allowlist secret
}

@test "is_pinned_file accepts a file whose digest matches the pinned value" {
    echo content > "${DEST}"
    FAKE_SUM="${PINNED_SUM}" run_lib "is_pinned_file '${PINNED_URL}' '${DEST}'"
    [ "${status}" -eq 0 ]
}

@test "is_pinned_file rejects a different digest, a missing file and an unpinned URL" {
    echo content > "${DEST}"
    FAKE_SUM="0000000000000000000000000000000000000000000000000000000000000000" run_lib "is_pinned_file '${PINNED_URL}' '${DEST}'"
    [ "${status}" -eq 1 ]
    FAKE_SUM="${PINNED_SUM}" run_lib "is_pinned_file '${PINNED_URL}' '${BATS_TEST_TMPDIR}/missing.jar'"
    [ "${status}" -eq 1 ]
    FAKE_SUM="${PINNED_SUM}" run_lib "is_pinned_file 'https://example.com/other.jar' '${DEST}'"
    [ "${status}" -eq 1 ]
}
