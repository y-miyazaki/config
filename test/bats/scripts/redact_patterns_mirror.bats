#!/usr/bin/env bats
# shellcheck disable=SC2034

# Tests for .github/actions/lib/loop/redact.sh and .apm/packages/repo-maintenance/.apm/skills/ci-sweeper/scripts/detect_ci_failures.sh
#
# Use cases:
# - sanitize_log_excerpt (portable skill copy) has the same body as redact_sensitive_text (owner), so one pattern list serves both

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

# Print the body of function $2 in file $1 (lines after its opening line up to the closing brace)
function_body() {
    awk -v name="$2" '$0 == "function " name " {" { on = 1; next } on && $0 == "}" { exit } on { print }' "$1"
}

@test "sanitize_log_excerpt has the same body as redact_sensitive_text" {
    local owner copy
    owner="$(function_body "$(bats_workspace_root)/.github/actions/lib/loop/redact.sh" redact_sensitive_text)"
    copy="$(function_body "$(apm_skill_script_path ci-sweeper detect_ci_failures.sh)" sanitize_log_excerpt)"
    [[ -n ${owner} ]]
    [[ ${owner} == "${copy}" ]]
}
