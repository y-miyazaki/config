#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

# Tests for .github/actions/loop-resolve-push-token/lib/resolve.sh
#
# Use cases:
# - the App token permissions come from inputs: read by default, no workflows permission
# - prefers App token over INPUT_GITHUB_TOKEN and GITHUB_TOKEN
# - falls back to INPUT_GITHUB_TOKEN when App token is empty and App is not configured
# - falls back to GITHUB_TOKEN when both optional tokens are empty and App is not configured
# - when App credentials are configured but mint fails: allow explicit INPUT_GITHUB_TOKEN, else fail closed

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

RESOLVE_LIB="$(bats_workspace_root)/.github/actions/loop-resolve-push-token/lib/resolve.sh"
ACTION_YML="$(bats_workspace_root)/.github/actions/loop-resolve-push-token/action.yml"

setup() {
    export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/github_output"
    : > "${GITHUB_OUTPUT}"
    export GITHUB_TOKEN="actions-default-token"
}

@test "action.yml defaults to read-only permissions and no workflows permission" {
    run python3 -c '
import re, sys
s = open(sys.argv[1]).read()
for name, want in (("contents", "read"), ("issues", "read"), ("pull_requests", "read"), ("workflows", "")):
    m = re.search(r"  permission_%s:\n    default: (.*)\n" % name, s)
    assert m and m.group(1).strip("\"") == want, name
' "${ACTION_YML}"
    [ "$status" -eq 0 ]
}

@test "action.yml never hardcodes write permissions; each permission comes from an input" {
    run ! grep -E '^[[:space:]]*permission-[a-z-]+: (read|write)$' "${ACTION_YML}"
    for name in contents issues pull-requests workflows; do
        grep -q "permission-${name}: \${{ inputs.permission_${name//-/_} }}" "${ACTION_YML}"
    done
}

@test "action.yml passes github.token as GITHUB_TOKEN for composite step fallback" {
    local line
    line="$(grep '^[[:space:]]*GITHUB_TOKEN:' "${ACTION_YML}")"
    [[ ${line} == *'github.token'* ]]
}

@test "resolve_github_token allows explicit github_token when app mint failed" {
    # shellcheck disable=SC1090
    source "${RESOLVE_LIB}"
    run bash -c 'source "'"${RESOLVE_LIB}"'"; BOT_APP_CONFIGURED=true APP_TOKEN= INPUT_GITHUB_TOKEN=override-token GITHUB_TOKEN=default-token GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" resolve_github_token'
    [ "$status" -eq 0 ]
    grep -q '^github_token=override-token$' "${GITHUB_OUTPUT}"
    [[ $output == *"GitHub App token generation failed"* ]]
}

@test "resolve_github_token fails closed when app mint failed without explicit token" {
    # shellcheck disable=SC1090
    source "${RESOLVE_LIB}"
    run bash -c 'source "'"${RESOLVE_LIB}"'"; BOT_APP_CONFIGURED=true APP_TOKEN= INPUT_GITHUB_TOKEN= GITHUB_TOKEN=default-token GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" resolve_github_token'
    [ "$status" -ne 0 ]
    [[ $output == *"GitHub App token generation failed"* ]]
    [[ $output == *"refusing to fall back to GITHUB_TOKEN"* ]]
    run ! grep -q '^github_token=' "${GITHUB_OUTPUT}"
}

@test "resolve_github_token prefers app token" {
    # shellcheck disable=SC1090
    source "${RESOLVE_LIB}"
    run bash -c 'source "'"${RESOLVE_LIB}"'"; APP_TOKEN=app-token INPUT_GITHUB_TOKEN=override-token GITHUB_TOKEN=default-token GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" resolve_github_token'
    [ "$status" -eq 0 ]
    grep -q '^github_token=app-token$' "${GITHUB_OUTPUT}"
}

@test "resolve_github_token falls back to explicit github_token input" {
    # shellcheck disable=SC1090
    source "${RESOLVE_LIB}"
    run bash -c 'source "'"${RESOLVE_LIB}"'"; APP_TOKEN= INPUT_GITHUB_TOKEN=override-token GITHUB_TOKEN=default-token GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" resolve_github_token'
    [ "$status" -eq 0 ]
    grep -q '^github_token=override-token$' "${GITHUB_OUTPUT}"
}

@test "resolve_github_token falls back to GITHUB_TOKEN" {
    # shellcheck disable=SC1090
    source "${RESOLVE_LIB}"
    run bash -c 'source "'"${RESOLVE_LIB}"'"; APP_TOKEN= INPUT_GITHUB_TOKEN= GITHUB_TOKEN=default-token GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" resolve_github_token'
    [ "$status" -eq 0 ]
    grep -q '^github_token=default-token$' "${GITHUB_OUTPUT}"
}
