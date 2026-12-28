#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/ci/update_tool_checksums.sh
#
# Use cases:
# - --help exits successfully and unknown options, missing files and bad --min-age-days values fail
# - a missing required tool is reported before any work
# - version, checksum and URL comment of one tool are rewritten together, keeping a leading v
# - a release exactly --min-age-days old is adopted, one second younger is not
# - drafts and prereleases are never adopted
# - a tool already on the newest eligible version is left unchanged
# - --dry-run reports the update without downloading or editing
# - a failed download exits non-zero and leaves the file untouched
# - the same asset URL shared by several files is downloaded once

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/shell_tool_mock.bash"

UPDATE_SCRIPT="$(bats_workspace_root)/scripts/self/ci/update_tool_checksums.sh"
# 2026-01-01T00:00:00Z; the 7-day cutoff is 2025-12-25T00:00:00Z
NOW_EPOCH=1767225600
OLD_HASH="0000000000000000000000000000000000000000000000000000000000000000"

setup() {
    command -v jq > /dev/null 2>&1 || skip "jq is required"
    mock_shell_tool_setup
    export UPDATE_TOOL_CHECKSUMS_NOW="${NOW_EPOCH}"
    export CURL_LOG="${BATS_TEST_TMPDIR}/curl.log"
    export GH_LOG="${BATS_TEST_TMPDIR}/gh.log"
    export RELEASES_JSON="${BATS_TEST_TMPDIR}/releases.json"
    : > "${CURL_LOG}"
    : > "${GH_LOG}"

    mock_tool_write gh << 'EOF'
#!/usr/bin/env bash
echo "$*" >> "${GH_LOG}"
[[ -n ${GH_FAIL:-} ]] && exit 1
cat "${RELEASES_JSON}"
EOF
    mock_tool_write curl << 'EOF'
#!/usr/bin/env bash
echo "$*" >> "${CURL_LOG}"
[[ -n ${CURL_FAIL:-} ]] && exit 22
printf 'asset-bytes'
EOF

    WORKFLOW="${BATS_TEST_TMPDIR}/ci-tool.yaml"
    cat > "${WORKFLOW}" << EOF
name: ci-tool
on:
  workflow_call:
    inputs:
      tool_checksum:
        default: "${OLD_HASH}" # pragma: allowlist secret
        # To get checksum: curl -sL "https://github.com/acme/tool/releases/download/v1.0.0/tool_1.0.0_linux_amd64.tar.gz" | sha256sum | awk '{print \$1}'
        description: "SHA256 checksum for tool"
        required: false
        type: string
      tool_version:
        default: "1.0.0"
        description: "tool version"
        required: false
        type: string
      vtool_checksum:
        default: "${OLD_HASH}" # pragma: allowlist secret
        # To get checksum: curl -sL "https://github.com/acme/vtool/releases/download/v2.0.0/vtool.tar.gz" | sha256sum | awk '{print \$1}'
        description: "SHA256 checksum for vtool"
        required: false
        type: string
      vtool_version:
        default: "v2.0.0"
        description: "vtool version"
        required: false
        type: string
EOF
}

teardown() {
    mock_shell_tool_teardown
}

# release_json <tag> <published_at> [draft] [prerelease]
release_json() {
    printf '[{"tag_name":"%s","published_at":"%s","draft":%s,"prerelease":%s}]' "$1" "$2" "${3:-false}" "${4:-false}" > "${RELEASES_JSON}"
}

expected_hash() {
    printf 'asset-bytes' | sha256sum | cut -d' ' -f1
}

@test "{version} in the asset name is filled for the download and kept in the comment" {
    release_json "v3.0.0" "2025-12-01T00:00:00Z"
    sed -i 's|tool_1.0.0_linux_amd64|tool_{version}_linux_amd64|' "${WORKFLOW}"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    grep -q 'releases/download/v3.0.0/tool_3.0.0_linux_amd64.tar.gz' "${CURL_LOG}"
    grep -q 'releases/download/v3.0.0/tool_{version}_linux_amd64.tar.gz' "${WORKFLOW}"
}

@test "--dry-run reports the update without downloading or editing" {
    release_json "v1.1.0" "2025-12-01T00:00:00Z"
    before=$(cat "${WORKFLOW}")
    run bash "${UPDATE_SCRIPT}" --dry-run "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [[ $output == *"would update"*"tool 1.0.0 -> 1.1.0"* ]]
    [ ! -s "${CURL_LOG}" ]
    [ "$(cat "${WORKFLOW}")" = "${before}" ]
}

@test "--help exits successfully" {
    run bash "${UPDATE_SCRIPT}" --help
    [ "$status" -eq 0 ]
    [[ $output == *"--min-age-days"* ]]
}

@test "--min-age-days 0 adopts a release published right now" {
    release_json "v1.1.0" "2026-01-01T00:00:00Z"
    run bash "${UPDATE_SCRIPT}" --min-age-days 0 "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [[ $output == *"updated"*"tool 1.0.0 -> 1.1.0"* ]]
}

@test "--min-age-days without a value fails" {
    run bash "${UPDATE_SCRIPT}" --min-age-days
    [ "$status" -eq 1 ]
    [[ $output == *"requires a value"* ]]
}

@test "a comment URL that does not contain the pinned version fails without editing" {
    release_json "v3.0.0" "2025-12-01T00:00:00Z"
    sed -i 's|download/v1.0.0/tool_1.0.0_linux_amd64|download/v0.5.0/tool_0.5.0_linux_amd64|' "${WORKFLOW}"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 1 ]
    [[ $output == *"does not contain version 1.0.0"* ]]
    [ "$(grep -c "${OLD_HASH}" "${WORKFLOW}")" -eq 1 ]
    grep -q 'default: "1.0.0"' "${WORKFLOW}"
}

@test "a comment URL that is not a GitHub release asset is skipped" {
    release_json "v9.0.0" "2025-01-01T00:00:00Z"
    sed -i 's|https://github.com/acme/tool/releases/download|https://example.com/acme/tool/releases/download|' "${WORKFLOW}"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [[ $output == *"skipped"*"tool"* ]]
}

@test "a download failure exits non-zero and leaves the file untouched" {
    release_json "v1.1.0" "2025-12-01T00:00:00Z"
    before=$(cat "${WORKFLOW}")
    CURL_FAIL=1 run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 1 ]
    [[ $output == *"cannot download"* ]]
    [ "$(cat "${WORKFLOW}")" = "${before}" ]
}

@test "a draft or prerelease is never adopted" {
    printf '[{"tag_name":"v9.0.0","published_at":"2025-01-01T00:00:00Z","draft":true,"prerelease":false},{"tag_name":"v9.1.0","published_at":"2025-01-01T00:00:00Z","draft":false,"prerelease":true}]' > "${RELEASES_JSON}"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [[ $output == *"current"* ]]
    [[ $output != *"updated"* ]]
}

@test "a malformed checksum default fails without editing the file" {
    release_json "v3.0.0" "2025-12-01T00:00:00Z"
    sed -i "0,/${OLD_HASH}/s//not-a-hash/" "${WORKFLOW}"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 1 ]
    [[ $output == *"not a 64-hex value"* ]]
    # the malformed tool keeps checksum, URL comment and version
    grep -q "not-a-hash" "${WORKFLOW}"
    grep -q 'releases/download/v1.0.0/tool_1.0.0_linux_amd64.tar.gz' "${WORKFLOW}"
    grep -q 'default: "1.0.0"' "${WORKFLOW}"
}

@test "a missing file argument fails" {
    run bash "${UPDATE_SCRIPT}" "${BATS_TEST_TMPDIR}/nope.yaml"
    [ "$status" -eq 1 ]
    [[ $output == *"file not found"* ]]
}

@test "a missing required tool is reported before any work" {
    # PATH holding every required tool except gh
    mkdir -p "${BATS_TEST_TMPDIR}/nogh"
    for t in awk bash curl date git jq sed sha256sum sort; do
        ln -s "$(command -v "$t")" "${BATS_TEST_TMPDIR}/nogh/$t"
    done
    run env PATH="${BATS_TEST_TMPDIR}/nogh" bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 1 ]
    [[ $output == *"required command not found: gh"* ]]
}

@test "a non-numeric --min-age-days fails" {
    run bash "${UPDATE_SCRIPT}" --min-age-days abc "${WORKFLOW}"
    [ "$status" -eq 1 ]
    [[ $output == *"--min-age-days"* ]]
}

@test "a release exactly 7 days old is adopted" {
    release_json "v1.1.0" "2025-12-25T00:00:00Z"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [[ $output == *"updated"*"tool 1.0.0 -> 1.1.0"* ]]
}

@test "a release one second younger than 7 days is not adopted" {
    release_json "v1.1.0" "2025-12-25T00:00:01Z"
    before=$(cat "${WORKFLOW}")
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [[ $output == *"current"* ]]
    [ "$(cat "${WORKFLOW}")" = "${before}" ]
}

@test "a tool already on the newest eligible version is left unchanged" {
    release_json "v1.0.0" "2025-01-01T00:00:00Z"
    before=$(cat "${WORKFLOW}")
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [ "$(cat "${WORKFLOW}")" = "${before}" ]
    [ ! -s "${CURL_LOG}" ]
}

@test "a tool without a v in tag and URL is updated (shellspec shape)" {
    release_json "0.29.0" "2025-12-01T00:00:00Z"
    cat > "${WORKFLOW}" << EOF
name: ci-plain
on:
  workflow_call:
    inputs:
      plain_checksum:
        default: "${OLD_HASH}" # pragma: allowlist secret
        # To get checksum: curl -sL "https://github.com/acme/plain/releases/download/0.28.1/plain-dist.tar.gz" | sha256sum | awk '{print \$1}'
        description: "SHA256 checksum"
        type: string
      plain_other:
        default: "x"
        type: string
      plain_version:
        default: "0.28.1"
        type: string
EOF
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    grep -q 'releases/download/0.29.0/plain-dist.tar.gz' "${WORKFLOW}"
    grep -q 'default: "0.29.0"' "${WORKFLOW}"
}

@test "an older eligible release never downgrades the pinned version" {
    release_json "v0.9.0" "2025-01-01T00:00:00Z"
    before=$(cat "${WORKFLOW}")
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [ "$(cat "${WORKFLOW}")" = "${before}" ]
}

@test "an unknown option fails" {
    run bash "${UPDATE_SCRIPT}" --bogus
    [ "$status" -eq 1 ]
    [[ $output == *"unknown option"* ]]
}

@test "an unreadable release list fails the run" {
    GH_FAIL=1 run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 1 ]
    [[ $output == *"cannot list releases of acme/tool"* ]]
}

@test "tags that are not plain versions are ignored" {
    printf '[{"tag_name":"cli/v9.0.0","published_at":"2025-01-01T00:00:00Z","draft":false,"prerelease":false},{"tag_name":"v9.0.0-rc1","published_at":"2025-01-01T00:00:00Z","draft":false,"prerelease":false}]' > "${RELEASES_JSON}"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [[ $output != *"updated"* ]]
}

@test "the newest eligible release wins over a newer one that is too young" {
    printf '[{"tag_name":"v2.5.0","published_at":"2025-12-31T00:00:00Z","draft":false,"prerelease":false},{"tag_name":"v2.0.0","published_at":"2025-12-01T00:00:00Z","draft":false,"prerelease":false},{"tag_name":"v1.5.0","published_at":"2025-11-01T00:00:00Z","draft":false,"prerelease":false}]' > "${RELEASES_JSON}"
    run bash "${UPDATE_SCRIPT}" --dry-run "${WORKFLOW}"
    [ "$status" -eq 0 ]
    [[ $output == *"tool 1.0.0 -> 2.0.0"* ]]
}

@test "the releases of the repository named in the comment URL are requested" {
    release_json "v1.0.0" "2025-01-01T00:00:00Z"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    grep -q 'repos/acme/tool/releases' "${GH_LOG}"
    grep -q 'repos/acme/vtool/releases' "${GH_LOG}"
}

@test "the same asset URL shared by two files is downloaded once" {
    release_json "v3.0.0" "2025-12-01T00:00:00Z"
    second="${BATS_TEST_TMPDIR}/cd-tool.yaml"
    cp "${WORKFLOW}" "${second}"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}" "${second}"
    [ "$status" -eq 0 ]
    # two assets (tool, vtool), each fetched once for both files
    [ "$(wc -l < "${CURL_LOG}")" -eq 2 ]
    grep -q 'default: "3.0.0"' "${second}"
}

@test "version, checksum and URL comment are rewritten together and a v prefix is kept" {
    release_json "v3.0.0" "2025-12-01T00:00:00Z"
    run bash "${UPDATE_SCRIPT}" "${WORKFLOW}"
    [ "$status" -eq 0 ]
    hash=$(expected_hash)
    grep -q "default: \"${hash}\" # pragma: allowlist secret" "${WORKFLOW}"
    grep -q 'releases/download/v3.0.0/tool_3.0.0_linux_amd64.tar.gz' "${WORKFLOW}"
    grep -q 'default: "3.0.0"' "${WORKFLOW}"
    grep -q 'releases/download/v3.0.0/vtool.tar.gz' "${WORKFLOW}"
    grep -q 'default: "v3.0.0"' "${WORKFLOW}"
    [ "$(grep -c "${OLD_HASH}" "${WORKFLOW}" || true)" -eq 0 ]
}
