#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154
bats_require_minimum_version 1.5.0

# Tests for .github/actions/claude-plugins-update-pins/lib/run.sh
#
# Use cases:
# - a pinned marketplace moves to the newest stable tag and its commit SHA, keeping the tag comment
# - pre-release tags are skipped, and a tag younger than --min-age-days is skipped (exactly the minimum age is allowed)
# - a pin is never downgraded and an up-to-date pin is left unchanged
# - comments, plugin lines, unpinned and branch-pinned marketplaces stay unchanged
# - --dry-run reports the update without rewriting the file
# - an unresolvable repository keeps its pin and exits 2 while the other pins are still updated
# - tags with and without a leading v compare by version, and a v-less newer tag wins
# - --min-age-days 0 adopts a tag from the same second; GH_TOKEN is sent as a bearer header only when set
# - a failing commit request keeps the pin and exits 2
# - missing FILE argument or file, unknown options and malformed --min-age-days fail; --help succeeds

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

PIN_SCRIPT="$(bats_workspace_root)/.github/actions/claude-plugins-update-pins/lib/run.sh"
OLD_SHA="1111111111111111111111111111111111111111"
SHA_V2="2222222222222222222222222222222222222222"
SHA_V3="3333333333333333333333333333333333333333"
SHA_V4="4444444444444444444444444444444444444444"

setup() {
    FIXTURE_DIR="$(mktemp -d)"
    LIST="${FIXTURE_DIR}/plugins.txt"
    export FAKE_DIR="${FIXTURE_DIR}/api"
    mkdir -p "${FAKE_DIR}" "${FIXTURE_DIR}/bin"
    # 2026-11-17T00:00:00Z: the 7-day cutoff is 2026-11-10T00:00:00Z
    export NOW_EPOCH=1794873600
    export GITHUB_API_URL="https://api.invalid"

    # curl stub: maps the last argument (URL) to a fixture file under FAKE_DIR; a missing file fails like --fail does
    cat > "${FIXTURE_DIR}/bin/curl" << 'EOF'
#!/bin/bash
url="${*: -1}"
path="${url#https://api.invalid}"
file="${FAKE_DIR}/$(echo "${path}" | tr '/?=' '___').json"
[[ -f ${file} ]] || exit 22
cat "${file}"
EOF
    chmod +x "${FIXTURE_DIR}/bin/curl"
    export PATH="${FIXTURE_DIR}/bin:${PATH}"
}

teardown() {
    rm -rf "${FIXTURE_DIR}"
}

# fake_tags: Write the tags fixture of a repository ("name:sha" arguments)
fake_tags() {
    local repo="$1"
    shift
    local entry json="["
    for entry in "$@"; do
        json+="{\"name\":\"${entry%%:*}\",\"commit\":{\"sha\":\"${entry##*:}\"}},"
    done
    printf '%s]' "${json%,}" > "${FAKE_DIR}/_repos_${repo//\//_}_tags_per_page_100.json"
}

# fake_commit: Write the commit fixture of a repository ("sha" and an ISO date)
fake_commit() {
    printf '{"commit":{"committer":{"date":"%s"}}}' "$3" > "${FAKE_DIR}/_repos_${1//\//_}_commits_$2.json"
}

@test "run.sh adopts a v-less newer tag over a v-prefixed pin" {
    fake_tags o/r "2.0.0:${SHA_V2}" "v1.0.0:${OLD_SHA}"
    fake_commit o/r "${SHA_V2}" "2026-10-01T00:00:00Z"
    printf 'marketplace o/r#%s # v1.0.0\n' "${OLD_SHA}" > "${LIST}"
    run bash "${PIN_SCRIPT}" "${LIST}"
    [ "$status" -eq 0 ]
    grep -qx "marketplace o/r#${SHA_V2} # 2.0.0" "${LIST}"
}

@test "run.sh --dry-run reports the update and leaves the file unchanged" {
    fake_tags o/r "v2.0.0:${SHA_V2}"
    fake_commit o/r "${SHA_V2}" "2026-10-01T00:00:00Z"
    printf 'marketplace o/r#%s # v1.0.0\n' "${OLD_SHA}" > "${LIST}"
    cp "${LIST}" "${FIXTURE_DIR}/before.txt"
    run bash "${PIN_SCRIPT}" --dry-run "${LIST}"
    [ "$status" -eq 0 ]
    [[ $output == *"o/r v1.0.0 -> v2.0.0"* ]]
    cmp -s "${LIST}" "${FIXTURE_DIR}/before.txt"
}

@test "run.sh --help succeeds and unknown options or a bad --min-age-days fail" {
    run bash "${PIN_SCRIPT}" --help
    [ "$status" -eq 0 ]
    run bash "${PIN_SCRIPT}" --bogus "${LIST}"
    [ "$status" -eq 1 ]
    run bash "${PIN_SCRIPT}" --min-age-days x "${LIST}"
    [ "$status" -eq 1 ]
}

@test "run.sh exits 1 without a FILE argument or for a missing file" {
    run bash "${PIN_SCRIPT}"
    [ "$status" -eq 1 ]
    run bash "${PIN_SCRIPT}" "${FIXTURE_DIR}/missing.txt"
    [ "$status" -eq 1 ]
}

@test "run.sh keeps the pin and exits 2 for an unresolvable repository while updating the others" {
    fake_tags o/ok "v2.0.0:${SHA_V2}"
    fake_commit o/ok "${SHA_V2}" "2026-10-01T00:00:00Z"
    printf 'marketplace o/gone#%s # v1.0.0\nmarketplace o/ok#%s # v1.0.0\n' "${OLD_SHA}" "${OLD_SHA}" > "${LIST}"
    run bash "${PIN_SCRIPT}" "${LIST}"
    [ "$status" -eq 2 ]
    grep -qx "marketplace o/gone#${OLD_SHA} # v1.0.0" "${LIST}"
    grep -qx "marketplace o/ok#${SHA_V2} # v2.0.0" "${LIST}"
}

@test "run.sh leaves comments, plugin lines, unpinned and branch-pinned marketplaces unchanged" {
    printf '# comment\nmarketplace o/r\nmarketplace o/r#main\nplugin a@b\nmarketplace o/r#%s\n' "${OLD_SHA}" > "${LIST}"
    cp "${LIST}" "${FIXTURE_DIR}/before.txt"
    run bash "${PIN_SCRIPT}" "${LIST}"
    [ "$status" -eq 0 ]
    cmp -s "${LIST}" "${FIXTURE_DIR}/before.txt"
}

@test "run.sh moves a pin to the newest stable tag and its commit SHA keeping the tag comment" {
    fake_tags o/r "v1.0.0:${OLD_SHA}" "v3.0.0:${SHA_V3}" "v2.0.0:${SHA_V2}"
    fake_commit o/r "${SHA_V3}" "2026-10-01T00:00:00Z"
    printf '# head\nmarketplace o/r#%s # v1.0.0 \nplugin x@r\n' "${OLD_SHA}" > "${LIST}"
    run bash "${PIN_SCRIPT}" "${LIST}"
    [ "$status" -eq 0 ]
    [[ $output == *"o/r v1.0.0 -> v3.0.0"* ]]
    grep -qx "marketplace o/r#${SHA_V3} # v3.0.0" "${LIST}"
    grep -qx "# head" "${LIST}"
    grep -qx "plugin x@r" "${LIST}"
}

@test "run.sh never downgrades and reports an up-to-date pin" {
    fake_tags o/r "v1.0.0:${OLD_SHA}" "v0.9.0:${SHA_V2}"
    fake_commit o/r "${OLD_SHA}" "2026-10-01T00:00:00Z"
    fake_commit o/r "${SHA_V2}" "2026-09-01T00:00:00Z"
    printf 'marketplace o/r#%s # v1.0.0\n' "${OLD_SHA}" > "${LIST}"
    run bash "${PIN_SCRIPT}" "${LIST}"
    [ "$status" -eq 0 ]
    [[ $output == *"(up to date)"* ]]
    grep -qx "marketplace o/r#${OLD_SHA} # v1.0.0" "${LIST}"
}

@test "run.sh skips pre-release tags and tags younger than the minimum age but allows exactly 7 days" {
    fake_tags o/r "v4.0.0-rc1:${SHA_V4}" "v3.0.0:${SHA_V3}" "v2.0.0:${SHA_V2}"
    fake_commit o/r "${SHA_V4}" "2026-10-01T00:00:00Z"
    fake_commit o/r "${SHA_V3}" "2026-11-10T00:00:01Z"
    fake_commit o/r "${SHA_V2}" "2026-11-10T00:00:00Z"
    printf 'marketplace o/r#%s # v1.0.0\n' "${OLD_SHA}" > "${LIST}"
    run bash "${PIN_SCRIPT}" "${LIST}"
    [ "$status" -eq 0 ]
    grep -qx "marketplace o/r#${SHA_V2} # v2.0.0" "${LIST}"
}

@test "run.sh --min-age-days 0 adopts a tag committed at the current time" {
    fake_tags o/r "v2.0.0:${SHA_V2}"
    fake_commit o/r "${SHA_V2}" "2026-11-17T00:00:00Z"
    printf 'marketplace o/r#%s # v1.0.0\n' "${OLD_SHA}" > "${LIST}"
    run bash "${PIN_SCRIPT}" --min-age-days 0 "${LIST}"
    [ "$status" -eq 0 ]
    grep -qx "marketplace o/r#${SHA_V2} # v2.0.0" "${LIST}"
}

@test "run.sh keeps the pin and exits 2 when the commit request fails" {
    fake_tags o/r "v2.0.0:${SHA_V2}"
    printf 'marketplace o/r#%s # v1.0.0\n' "${OLD_SHA}" > "${LIST}"
    run bash "${PIN_SCRIPT}" "${LIST}"
    [ "$status" -eq 2 ]
    grep -qx "marketplace o/r#${OLD_SHA} # v1.0.0" "${LIST}"
}

@test "run.sh sends the token as a bearer header only when GH_TOKEN is set" {
    cat > "${FIXTURE_DIR}/bin/curl" << 'EOF'
#!/bin/bash
echo "$*" >> "${CALL_LOG}"
exit 22
EOF
    export CALL_LOG="${FIXTURE_DIR}/calls.log"
    printf 'marketplace o/r#%s # v1.0.0\n' "${OLD_SHA}" > "${LIST}"
    unset GH_TOKEN
    run bash "${PIN_SCRIPT}" "${LIST}"
    run ! grep -q "Authorization" "${CALL_LOG}"
    : > "${CALL_LOG}"
    GH_TOKEN="placeholder-token" run bash "${PIN_SCRIPT}" "${LIST}"
    grep -q "Authorization: Bearer placeholder-token" "${CALL_LOG}"
}
