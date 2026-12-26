#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for .github/actions/lib/loop/verifier_context.sh
#
# Use cases:
# - explicit verifier_context field is returned as-is
# - failures shape renders CI Failures markdown
# - a list shape renders its header once and one line per item (failures, commits, hints, signals with hotspots)
# - an Issue item without its own context names the Issue, so the checker knows its stated target
# - a log excerpt reaches the checker whole, including its last line
# - unknown shape returns empty string

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

VERIFIER_CONTEXT_LIB="$(bats_workspace_root)/.github/actions/lib/loop/verifier_context.sh"

setup() {
    # shellcheck disable=SC1090,SC1091
    source "${VERIFIER_CONTEXT_LIB}"
}

@test "verifier_context_build_from_result renders each header once for several items" {
    run verifier_context_build_from_result '{"failures":[{"job_name":"one"},{"job_name":"two"}]}'
    [ "$(grep -c '^## CI Failures' <<< "${output}")" -eq 1 ]
    [ "$(grep -c '^- \*\*' <<< "${output}")" -eq 2 ]

    run verifier_context_build_from_result '{"commits":[{"type":"feat","subject":"a","sha":"1234567890"},{"type":"fix","subject":"b","sha":"abcdef1234"}]}'
    [ "$(grep -c '^## Changelog Commits' <<< "${output}")" -eq 1 ]
    [ "$(grep -c '^- \*\*' <<< "${output}")" -eq 2 ]

    run verifier_context_build_from_result '{"hints":[{"kind":"k","path":"a","detail":"d"},{"kind":"k","path":"b","detail":"d"}]}'
    [ "$(grep -c '^## Refactor Hints' <<< "${output}")" -eq 1 ]
    [ "$(grep -c '^- \*\*' <<< "${output}")" -eq 2 ]

    run verifier_context_build_from_result '{"signals":[{"kind":"todo","path":"a","line":1},{"kind":"todo","path":"b","line":2},{"kind":"todo","path":"c","line":3}],"hotspots":[{"path":"x","metric":"m","value":1,"window":"w"},{"path":"y","metric":"m","value":2,"window":"w"}]}'
    [ "$(grep -c '^## Tech Debt Signals' <<< "${output}")" -eq 1 ]
    [ "$(grep -c '^## Hotspots' <<< "${output}")" -eq 1 ]
    [ "$(grep -c '^- \*\*todo' <<< "${output}")" -eq 3 ]
    [ "$(grep -c 'm=' <<< "${output}")" -eq 2 ]
}

@test "verifier_context_build_from_result returns explicit verifier_context" {
    run verifier_context_build_from_result '{"verifier_context":"custom context"}'
    [ "$status" -eq 0 ]
    [ "$output" = "custom context" ]
}

@test "verifier_context_build_from_result renders failures markdown" {
    run verifier_context_build_from_result '{"failures":[{"workflow_name":"ci","workflow_run_id":"1","job_name":"test","head_branch":"main","failure_type":"test","log_excerpt":"boom"}]}'
    [ "$status" -eq 0 ]
    [[ $output == *"## CI Failures"* ]]
    [[ $output == *"**ci** run 1 job test"* ]]
    [[ $output == *"boom"* ]]
}

@test "verifier_context_build_from_result names the source Issue of an Issue item" {
    run verifier_context_build_from_result '{"issue_number":12}'
    [ "$status" -eq 0 ]
    [[ $output == *"## Source Issue"* ]]
    [[ $output == *"gh issue view 12"* ]]
}

@test "verifier_context_build_from_result returns empty for unknown shape" {
    run verifier_context_build_from_result '{"foo":"bar"}'
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "verifier_context_build_from_result keeps the end of a long log excerpt" {
    local detect_json
    detect_json="$(jq -nc '{failures: [{log_excerpt: (("x" * 3900) + "\nlockfile is out of sync")}]}')"
    run verifier_context_build_from_result "${detect_json}"
    [ "$status" -eq 0 ]
    [[ $output == *"lockfile is out of sync"* ]]
}
