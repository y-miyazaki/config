#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/lib/loop/handoff.sh
#
# Use cases:
# - handoff_emit_result_section prints the heading, the one marker and the explanation
# - the detect result marker has one definition, in handoff.sh
# - handoff_write_bundle writes manifest and per-target payload files
# - handoff_read_detect_result and handoff_read_verifier_context load payloads
# - handoff_resolve_detect_result_json prefers inline JSON over artifact files
# - handoff_resolve_detect_result_json falls back to artifact when DETECT_RESULT_JSON is unset
# - handoff_resolve_detect_result_json returns empty object when no source
# - handoff_write_candidate_payload rejects invalid candidate JSON
# - handoff_write_bundle keeps a verifier_context larger than the per-argument exec limit
# - handoff_write_bundle returns error when payload write fails
# - handoff_read_payload returns error when payload file is missing
# - handoff_read_payload returns error when payload is invalid JSON
# - handoff_resolve_detect_result_json returns empty object when handoff_key mismatches

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/handoff.sh"
    HANDOFF_DIR="${BATS_TEST_TMPDIR}/loop-handoff"
}

@test "handoff_emit_result_section prints the heading, the one marker and the explanation" {
    run handoff_emit_result_section
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "## Change Detection Result" ]
    [ "${lines[1]}" = "${LOOP_DETECT_RESULT_MARKER}" ]
    [ "${LOOP_DETECT_RESULT_MARKER}" = "__LOOP_DETECT_RESULT_JSON__" ]
}

@test "the detect result marker has one definition, in handoff.sh" {
    local root hits
    root="$(bats_workspace_root)/.github/actions"
    hits="$(grep -rn "__LOOP_DETECT_RESULT_JSON__" "${root}" | grep -v "lib/loop/handoff.sh" || true)"
    [ -z "${hits}" ]
}

@test "handoff_init_bundle rejects empty handoff_dir" {
    run handoff_init_bundle ""
    [ "$status" -eq 1 ]
    [[ $output == *"handoff_dir is required"* ]]
}

@test "handoff_sanitize_key encodes separators without collision" {
    local stem_a stem_b
    stem_a="$(handoff_sanitize_key "integration:main")"
    stem_b="$(handoff_sanitize_key "integration__main")"
    [ "${stem_a}" != "${stem_b}" ]
}

@test "handoff_init_bundle rejects relative handoff_dir" {
    run handoff_init_bundle "relative/handoff"
    [ "$status" -eq 1 ]
    [[ $output == *"must be an absolute path"* ]]
}

@test "handoff_read_detect_result loads payload by key" {
    local candidate

    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"","result":{"since":"abc","commits":[{"sha":"deadbeef","type":"feat","scope":"","breaking":false,"subject":"x"}]}}'
    handoff_write_bundle "${HANDOFF_DIR}" "${candidate}"

    run handoff_read_detect_result "${HANDOFF_DIR}" "integration:main"
    [ "$status" -eq 0 ]
    run jq -e '.since == "abc" and .commits[0].subject == "x"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "handoff_read_verifier_context loads markdown from payload" {
    local candidate

    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"## CI Failures","result":{"skip":false}}'
    handoff_write_bundle "${HANDOFF_DIR}" "${candidate}"

    run handoff_read_verifier_context "${HANDOFF_DIR}" "integration:main"
    [ "$status" -eq 0 ]
    [ "$output" = "## CI Failures" ]
}

@test "handoff_resolve_detect_result_json loads from handoff when inline empty" {
    local candidate

    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"","result":{"from":"artifact"}}'
    handoff_write_bundle "${HANDOFF_DIR}" "${candidate}"

    export DETECT_RESULT_JSON="{}"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export HANDOFF_KEY="integration:main"

    run handoff_resolve_detect_result_json
    [ "$status" -eq 0 ]
    run jq -e '.from == "artifact"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "handoff_resolve_detect_result_json prefers inline JSON" {
    local inline

    inline='{"inline":true}'
    export DETECT_RESULT_JSON="${inline}"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export HANDOFF_KEY="integration:main"

    run handoff_resolve_detect_result_json
    [ "$status" -eq 0 ]
    [ "$output" = "${inline}" ]
}

@test "handoff_resolve_detect_result_json falls back to artifact when DETECT_RESULT_JSON is unset" {
    local candidate

    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"","result":{"from":"artifact"}}'
    handoff_write_bundle "${HANDOFF_DIR}" "${candidate}"

    unset DETECT_RESULT_JSON
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export HANDOFF_KEY="integration:main"

    run handoff_resolve_detect_result_json
    [ "$status" -eq 0 ]
    run jq -e '.from == "artifact"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "handoff_resolve_detect_result_json returns empty object when no source" {
    unset DETECT_RESULT_JSON LOOP_HANDOFF_DIR HANDOFF_KEY

    run handoff_resolve_detect_result_json
    [ "$status" -eq 0 ]
    [ "$output" = "{}" ]
}

@test "handoff_write_candidate_payload rejects invalid candidate JSON" {
    run handoff_write_candidate_payload "${HANDOFF_DIR}" 'not-json'
    [ "$status" -eq 1 ]
}

@test "handoff_write_bundle returns error when payload write fails" {
    local handoff_dir repo_root

    handoff_dir="${BATS_TEST_TMPDIR}/loop-handoff-fail"
    repo_root="$(bats_workspace_root)"
    export HANDOFF_FAIL_CANDIDATE='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"","result":{}}'

    run bash -c '
        set -euo pipefail
        # shellcheck disable=SC1091
        source "'"${repo_root}"'/.github/actions/lib/loop/handoff.sh"
        handoff_write_candidate_payload() { return 1; }
        handoff_write_bundle "'"${handoff_dir}"'" "${HANDOFF_FAIL_CANDIDATE}"
    '
    [ "$status" -eq 1 ]
    [[ $output == *"failed to write payload"* ]]
    [ ! -f "${handoff_dir}/manifest.json" ]
}

@test "handoff_write_bundle writes manifest and per-key payloads" {
    local -a candidates=(
        '{"target_json":{"key":"integration:main"},"prompt":"p1","verifier_context":"vc1","result":{"skip":false,"commits":[]}}'
        '{"target_json":{"key":"pull_request:42"},"prompt":"p2","verifier_context":"vc2","result":{"skip":false,"failures":[]}}'
    )

    handoff_write_bundle "${HANDOFF_DIR}" "${candidates[@]}"

    [ -f "${HANDOFF_DIR}/manifest.json" ]
    run jq -e '.version == 1 and (.keys | length) == 2' "${HANDOFF_DIR}/manifest.json"
    [ "$status" -eq 0 ]
    [ -f "$(handoff_payload_path "${HANDOFF_DIR}" "integration:main")" ]
    [ -f "$(handoff_payload_path "${HANDOFF_DIR}" "pull_request:42")" ]
    run jq -e '.result.skip == false and .verifier_context == "vc1"' \
        "$(handoff_payload_path "${HANDOFF_DIR}" "integration:main")"
    [ "$status" -eq 0 ]
}

@test "handoff_read_payload returns error when payload file is missing" {
    run handoff_read_payload "${HANDOFF_DIR}" "integration:main"
    [ "$status" -eq 1 ]
}

@test "handoff_read_payload returns error when payload is invalid JSON" {
    local payload_file
    mkdir -p "${HANDOFF_DIR}/payloads"
    payload_file="$(handoff_payload_path "${HANDOFF_DIR}" "integration:main")"
    printf 'not-json' > "${payload_file}"
    run handoff_read_payload "${HANDOFF_DIR}" "integration:main"
    [ "$status" -eq 1 ]
}

@test "handoff_resolve_detect_result_json returns empty object when handoff_key mismatches" {
    local candidate

    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"","result":{"from":"artifact"}}'
    handoff_write_bundle "${HANDOFF_DIR}" "${candidate}"

    export DETECT_RESULT_JSON="{}"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export HANDOFF_KEY="integration:other"

    run handoff_resolve_detect_result_json
    [ "$status" -eq 0 ]
    [ "$output" = "{}" ]
}

@test "handoff_write_bundle keeps a verifier_context larger than the per-argument exec limit" {
    local big="${BATS_TEST_TMPDIR}/verifier.txt" candidate
    head -c 200000 /dev/zero | tr '\0' x > "${big}"
    candidate="$(jq -nc --rawfile vc "${big}" '{target_json: {key: "integration:main"}, result: {a: 1}, verifier_context: $vc}')"

    run handoff_write_bundle "${HANDOFF_DIR}" "${candidate}"
    [ "$status" -eq 0 ]

    run handoff_read_verifier_context "${HANDOFF_DIR}" "integration:main"
    [ "$status" -eq 0 ]
    [ "${#output}" -eq 200000 ]
}
