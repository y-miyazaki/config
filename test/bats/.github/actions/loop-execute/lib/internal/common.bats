#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-execute/lib/internal/common.sh

# Use cases:
# - common_render_template replaces placeholders
# - common_render_template keeps an ampersand, quotes and backslashes of a value literally
# - common_check_agent_report_check accepts empty, paths, and commits and rejects other values
# - common_check_agent_unchanged_verdict accepts APPROVE and REJECT
# - common_check_agent_unchanged_verdict fails on empty (no REJECT default) and ignores
#   the legacy NO_CHANGES_VERDICT name
# - common_check_agent_unchanged_verdict fails on values other than APPROVE / REJECT
# - common_parse_output_field extracts legacy line fields
# - common_load_default_prompts fills empty prompt env vars and keeps a caller-set value
# - common_load_default_prompts names every checker gate in the fallback task
# - common_load_default_prompts gives the mode prompts their state placeholders
# - common_materialize_matrix_handoff_context resolves detect JSON from loop-handoff artifact
# - common_materialize_matrix_handoff_context gives an entity prompt the full detect JSON the skills read
# - common_materialize_matrix_handoff_context writes detect file and keeps prompt compact
# - common_materialize_matrix_handoff_context keeps a large verifier_context out of the child environment
# - common_materialize_matrix_handoff_context rebuilds verifier_context from detect result when artifact omits it
# - common_materialize_matrix_handoff_context fails when required artifact payload is missing

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-execute/lib/internal/_init.sh"
}

@test "common_render_template replaces placeholders" {
    result=$(common_render_template "Hello {{name}}, attempt {{n}}" name "world" n "2")
    [ "${result}" = "Hello world, attempt 2" ]
}

@test "common_render_template keeps an ampersand, quotes and backslashes of a value literally" {
    local value='run a && b "c" \& d'
    result=$(common_render_template "x {{base_prompt}} y {{n}}" base_prompt "${value}" n "2")
    [ "${result}" = "x ${value} y 2" ]
}

@test "common_parse_output_field extracts legacy line fields" {
    tmpf=$(mktemp)
    cat > "${tmpf}" << 'EOF'
VERDICT: REJECT
REASON: Missing tests
FILES: docs/a.md,src/b.go
EOF
    run common_parse_output_field "${tmpf}" "REASON"
    [ "$status" -eq 0 ]
    [ "$output" = "Missing tests" ]
    rm -f "${tmpf}"
}

@test "common_load_default_prompts fills empty prompt env vars" {
    unset PROMPT_VERIFIER_TASK
    unset PROMPT_VERIFIER_OUTPUT_CONTRACT
    common_load_default_prompts
    [[ ${PROMPT_VERIFIER_TASK} == *"loop maker"* ]]
    [[ ${PROMPT_VERIFIER_OUTPUT_CONTRACT} == *'"verdict"'* ]]
}

@test "common_load_default_prompts gives the mode prompts their state placeholders" {
    unset PROMPT_VERIFIER_FINAL PROMPT_VERIFIER_INITIAL PROMPT_VERIFIER_REGRESSION
    common_load_default_prompts
    [[ ${PROMPT_VERIFIER_FINAL} == *"last attempt"* ]]
    [[ ${PROMPT_VERIFIER_INITIAL} == *"{{attempt}} of {{max_attempts}}"* ]]
    [[ ${PROMPT_VERIFIER_REGRESSION} == *"{{attempt}} of {{max_attempts}}"* ]]
    [[ ${PROMPT_VERIFIER_REGRESSION} == *"{{open_rejections}}"* ]]
    [[ ${PROMPT_VERIFIER_REGRESSION} == *"{{attempt_delta}}"* ]]
}

@test "common_load_default_prompts names every checker gate in the fallback task" {
    unset PROMPT_VERIFIER_TASK
    common_load_default_prompts
    [[ ${PROMPT_VERIFIER_TASK} == *"secret or credential"* ]]
    [[ ${PROMPT_VERIFIER_TASK} == *"disabled or weakened"* ]]
    [[ ${PROMPT_VERIFIER_TASK} == *"stated target"* ]]
}

@test "common_load_default_prompts keeps a caller-set final notice" {
    PROMPT_VERIFIER_FINAL="custom notice"
    common_load_default_prompts
    [ "${PROMPT_VERIFIER_FINAL}" = "custom notice" ]
}

@test "common_materialize_matrix_handoff_context resolves detect JSON from loop-handoff artifact" {
    local candidate

    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"stored","result":{"commits":[{"sha":"abc1234567890","type":"feat","scope":"","breaking":false,"subject":"from artifact"}]}}' # pragma: allowlist secret
    handoff_write_bundle "${BATS_TEST_TMPDIR}/loop-handoff" "${candidate}"

    PROMPT_TEXT=$'Run skill\n\n## Change Detection Result\n__LOOP_DETECT_RESULT_JSON__\n'
    DETECT_RESULT_JSON="{}"
    LOOP_HANDOFF_DIR="${BATS_TEST_TMPDIR}/loop-handoff"
    HANDOFF_KEY="integration:main"
    VERIFIER_CONTEXT=""
    STATUS_DIR="${BATS_TEST_TMPDIR}/loop-status-artifact"
    mkdir -p "${STATUS_DIR}"

    common_materialize_matrix_handoff_context

    [ -f "${DETECT_JSON_FILE}" ]
    run jq -e '.commits[0].subject == "from artifact"' "${DETECT_JSON_FILE}"
    [ "$status" -eq 0 ]
    [ "${VERIFIER_CONTEXT}" = "stored" ]
}

@test "common_materialize_matrix_handoff_context keeps a large verifier_context out of the child environment" {
    local candidate big="${BATS_TEST_TMPDIR}/verifier.txt"

    head -c 200000 /dev/zero | tr '\0' x > "${big}"
    candidate="$(jq -nc --rawfile vc "${big}" '{target_json: {key: "integration:main"}, prompt: "p", verifier_context: $vc, result: {a: 1}}')"
    handoff_write_bundle "${BATS_TEST_TMPDIR}/loop-handoff" "${candidate}"

    PROMPT_TEXT=$'Run skill\n\n## Change Detection Result\n__LOOP_DETECT_RESULT_JSON__\n'
    DETECT_RESULT_JSON="{}"
    LOOP_HANDOFF_DIR="${BATS_TEST_TMPDIR}/loop-handoff"
    HANDOFF_KEY="integration:main"
    export VERIFIER_CONTEXT=""
    STATUS_DIR="${BATS_TEST_TMPDIR}/loop-status-big"
    mkdir -p "${STATUS_DIR}"

    common_materialize_matrix_handoff_context

    [ "${#VERIFIER_CONTEXT}" -eq 200000 ]
    run /usr/bin/env true
    [ "$status" -eq 0 ]
}

@test "common_materialize_matrix_handoff_context gives an entity prompt the full detect JSON the skills read" {
    local candidate

    # Entity shape: the handoff result is the whole detect JSON (status, skip, result.*).
    candidate='{"target_json":{"key":"entity:issue:9"},"prompt":"p","verifier_context":"Issue #9","result":{"status":"ok","skip":false,"result":{"issue_number":9,"comments":[{"body":"hello"}]}}}'
    handoff_write_bundle "${BATS_TEST_TMPDIR}/loop-handoff" "${candidate}"

    PROMPT_TEXT="$(handoff_emit_result_section)"
    DETECT_RESULT_JSON="{}"
    LOOP_HANDOFF_DIR="${BATS_TEST_TMPDIR}/loop-handoff"
    HANDOFF_KEY="entity:issue:9"
    VERIFIER_CONTEXT=""
    STATUS_DIR="${BATS_TEST_TMPDIR}/loop-status-entity"
    mkdir -p "${STATUS_DIR}"

    common_materialize_matrix_handoff_context

    [[ ${PROMPT_TEXT} == *"Structured detect JSON path: ${DETECT_JSON_FILE}"* ]]
    [[ ${PROMPT_TEXT} != *"hello"* ]]
    run jq -e '.status == "ok" and .skip == false and .result.issue_number == 9 and .result.comments[0].body == "hello"' "${DETECT_JSON_FILE}"
    [ "$status" -eq 0 ]
    [ "${VERIFIER_CONTEXT}" = "Issue #9" ]
}

@test "common_materialize_matrix_handoff_context writes detect file and keeps prompt compact" {
    local detect_json

    detect_json='{"commits":[{"sha":"abc1234567890","type":"feat","scope":"","breaking":false,"subject":"add thing"}]}' # pragma: allowlist secret
    PROMPT_TEXT=$'Run skill\n\n## Change Detection Result\n__LOOP_DETECT_RESULT_JSON__\n'
    DETECT_RESULT_JSON="${detect_json}"
    VERIFIER_CONTEXT=""
    STATUS_DIR="${BATS_TEST_TMPDIR}/loop-status"
    mkdir -p "${STATUS_DIR}"

    common_materialize_matrix_handoff_context

    [ -f "${DETECT_JSON_FILE}" ]
    run jq -e '.commits[0].subject == "add thing"' "${DETECT_JSON_FILE}"
    [ "$status" -eq 0 ]
    [[ ${PROMPT_TEXT} == *"Structured detect JSON path: ${DETECT_JSON_FILE}"* ]]
    [[ ${PROMPT_TEXT} != *'"commits"'* ]]
    [[ ${PROMPT_TEXT} != *"__LOOP_DETECT_RESULT_JSON__"* ]]
    [[ ${VERIFIER_CONTEXT} == *"## Changelog Commits"* ]]
}

@test "common_materialize_matrix_handoff_context rebuilds verifier_context from detect result when artifact omits it" {
    local candidate detect_file

    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"","result":{"commits":[{"sha":"abc1234567890","type":"feat","scope":"","breaking":false,"subject":"from artifact"}]}}' # pragma: allowlist secret
    handoff_write_bundle "${BATS_TEST_TMPDIR}/loop-handoff" "${candidate}"

    PROMPT_TEXT="Run skill"
    DETECT_RESULT_JSON="{}"
    LOOP_HANDOFF_DIR="${BATS_TEST_TMPDIR}/loop-handoff"
    HANDOFF_KEY="integration:main"
    VERIFIER_CONTEXT=""
    STATUS_DIR="${BATS_TEST_TMPDIR}/loop-status-rebuild"
    mkdir -p "${STATUS_DIR}"

    common_materialize_matrix_handoff_context

    [[ ${VERIFIER_CONTEXT} == *"## Changelog Commits"* ]]
    [[ ${VERIFIER_CONTEXT} == *"from artifact"* ]]
}

@test "common_materialize_matrix_handoff_context fails when required artifact payload is missing" {
    PROMPT_TEXT="Run skill"
    DETECT_RESULT_JSON="{}"
    LOOP_HANDOFF_DIR="${BATS_TEST_TMPDIR}/missing-handoff"
    HANDOFF_KEY="integration:main"
    mkdir -p "${LOOP_HANDOFF_DIR}/payloads"
    VERIFIER_CONTEXT=""
    STATUS_DIR="${BATS_TEST_TMPDIR}/loop-status-fail"
    mkdir -p "${STATUS_DIR}"

    run common_materialize_matrix_handoff_context
    [ "$status" -eq 1 ]
    [[ $output == *"handoff payload missing"* ]]
}

@test "common_materialize_matrix_handoff_context fails on invalid inline detect json" {
    PROMPT_TEXT="Run skill"
    DETECT_RESULT_JSON="not-json"
    unset LOOP_HANDOFF_DIR HANDOFF_KEY
    VERIFIER_CONTEXT=""
    STATUS_DIR="${BATS_TEST_TMPDIR}/loop-status-invalid-inline"
    mkdir -p "${STATUS_DIR}"

    run common_materialize_matrix_handoff_context
    [ "$status" -eq 1 ]
    [[ $output == *"inline DETECT_RESULT_JSON is invalid"* ]]
}

@test "common_check_agent_report_check accepts empty, paths, and commits and rejects other values" {
    local value
    for value in "" paths commits; do
        AGENT_REPORT_CHECK="${value}"
        run common_check_agent_report_check
        [ "${status}" -eq 0 ]
    done
    for value in path Paths none; do
        AGENT_REPORT_CHECK="${value}"
        run common_check_agent_report_check
        [ "${status}" -eq 1 ]
        [ "${output}" = "::error::agent_report_check must be empty, paths, or commits; got: '${value}'" ]
    done
}

@test "common_check_agent_unchanged_verdict accepts APPROVE and REJECT" {
    local value checked=0
    for value in APPROVE REJECT; do
        AGENT_UNCHANGED_VERDICT="${value}"
        run common_check_agent_unchanged_verdict
        [ "${status}" -eq 0 ]
        [ -z "${output}" ]
        checked=$((checked + 1))
    done
    [ "${checked}" -eq 2 ]
}

@test "common_check_agent_unchanged_verdict fails on empty and ignores NO_CHANGES_VERDICT" {
    unset AGENT_UNCHANGED_VERDICT
    NO_CHANGES_VERDICT="APPROVE"
    run common_check_agent_unchanged_verdict
    [ "${status}" -eq 1 ]
    [ "${output}" = "::error::agent_unchanged_verdict is required (APPROVE or REJECT); got: ''" ]
}

@test "common_check_agent_unchanged_verdict fails on values other than APPROVE or REJECT" {
    local value checked=0
    for value in approve reject maybe; do
        AGENT_UNCHANGED_VERDICT="${value}"
        run common_check_agent_unchanged_verdict
        [ "${status}" -eq 1 ]
        [ "${output}" = "::error::agent_unchanged_verdict is required (APPROVE or REJECT); got: '${value}'" ]
        checked=$((checked + 1))
    done
    [ "${checked}" -eq 3 ]
}
