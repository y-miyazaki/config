#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/lib/loop/usage.sh

# Use cases:
# - usage_session_capped is true only for a session its turn or spend cap stopped
# - usage_reset_totals clears module globals
# - usage_accumulate_cursor_line sums result usage
# - usage_accumulate_cursor_stream reads model from system init
# - usage_build_json returns empty when no usage captured
# - usage_build_json serializes measured totals
# - usage_accumulate_cursor_stream parses fixture stream-json with camelCase usage
# - usage_is_cursor_stream_json_file detects stream-json captures
# - usage_extract_cursor_stream_text returns assistant markdown with json fence
# - usage_render_cursor_stream_log_summary omits raw ndjson and includes tool summary
# - usage_run_cursor_agent captures usage from live cursor stream-json
# - usage_accumulate_claude_line keeps cache tokens out of the token totals
# - usage_accumulate_claude_line and usage_accumulate_cursor_line ignore a blank line
# - usage_accumulate_cost_usd sums across sessions and ignores junk
# - usage_accumulate_cursor_line records cache tokens and no cost
# - usage_build_json reports cache and cost without folding them into totals
# - usage_build_json omits cost when the engine reports none
# - usage_accumulate_claude_stream reads model from system init
# - usage_accumulate_claude_stream ignores non-json lines
# - usage_render_claude_stream_log_summary prints final text and hides ndjson
# - usage_render_claude_stream_log_summary surfaces non-empty permission_denials
# - usage_render_claude_stream_log_summary warns when the session ended early
# - usage_render_claude_stream_log_summary stays quiet when the session completed or gave no reason
# - usage_run_claude_agent captures usage and forwards exit code
# - usage_session_begin clears the model so the next session does not inherit it
# - usage_session_end records only the session's own tokens and cost
# - usage_session_end records each session's own end reason
# - usage_build_json reports by_model and sessions for a maker/checker run
# - usage_build_json keeps a single model field when one model ran
# - usage_render_agent_line reports session figures, not run totals
# - usage_render_cursor_stream_log_summary prints one line per tool call

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/_all.sh"
    usage_reset_totals
}

@test "usage_reset_totals clears module globals" {
    USAGE_INPUT_TOTAL=100
    USAGE_OUTPUT_TOTAL=50
    USAGE_MODEL="composer-2.5"
    usage_reset_totals
    [ "${USAGE_INPUT_TOTAL}" -eq 0 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 0 ]
    [ "${USAGE_MODEL}" = "" ]
}

@test "usage_accumulate_cursor_line sums result usage" {
    local line='{"type":"result","usage":{"inputTokens":1200,"outputTokens":300},"model":"composer-2.5"}'
    usage_accumulate_cursor_line "${line}"
    [ "${USAGE_INPUT_TOTAL}" -eq 1200 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 300 ]
    [ "${USAGE_MODEL}" = "composer-2.5" ]
}

@test "usage_accumulate_cursor_stream reads model from system init" {
    local tmpf
    tmpf="$(mktemp)"
    printf '%s\n' \
        '{"type":"system","subtype":"init","model":"cursor-grok-4.5-low"}' \
        '{"type":"result","usage":{"total_input_tokens":500,"total_output_tokens":100}}' \
        > "${tmpf}"
    usage_accumulate_cursor_stream "${tmpf}"
    rm -f "${tmpf}"
    [ "${USAGE_INPUT_TOTAL}" -eq 500 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 100 ]
    [ "${USAGE_MODEL}" = "cursor-grok-4.5-low" ]
}

@test "usage_build_json returns empty when no usage captured" {
    result="$(usage_build_json)"
    [ -z "${result}" ]
}

@test "usage_build_json serializes measured totals" {
    USAGE_INPUT_TOTAL=1000
    USAGE_OUTPUT_TOTAL=250
    USAGE_MODEL="composer-2.5"
    result="$(usage_build_json)"
    [ "$(jq -r '.total_input_tokens' <<< "${result}")" = "1000" ]
    [ "$(jq -r '.total_output_tokens' <<< "${result}")" = "250" ]
    [ "$(jq -r '.model' <<< "${result}")" = "composer-2.5" ]
}

@test "usage_accumulate_cursor_stream parses fixture stream-json with camelCase usage" {
    local fixture="test/fixtures/loop-execute/cursor-stream-json-usage.ndjson"
    [ -f "${fixture}" ]
    usage_accumulate_cursor_stream "${fixture}"
    [ "${USAGE_INPUT_TOTAL}" -eq 1842 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 17 ]
    [ "${USAGE_MODEL}" = "composer-2.5" ]
    result="$(usage_build_json)"
    [ "$(jq -r '.total_input_tokens' <<< "${result}")" = "1842" ]
}

@test "usage_is_cursor_stream_json_file detects stream-json captures" {
    usage_is_cursor_stream_json_file test/fixtures/loop-execute/cursor-stream-json-usage.ndjson
    tmpf="$(mktemp)"
    echo "plain text output" > "${tmpf}"
    run usage_is_cursor_stream_json_file "${tmpf}"
    [ "$status" -ne 0 ]
    rm -f "${tmpf}"
}

@test "usage_extract_cursor_stream_text returns assistant markdown with json fence" {
    local fixture="test/fixtures/loop-execute/cursor-stream-json-verifier.ndjson"
    result="$(usage_extract_cursor_stream_text "${fixture}")"
    [[ ${result} == *'```json'* ]]
    [[ ${result} == *'"verdict": "REJECT"'* ]]
}

@test "usage_render_cursor_stream_log_summary omits raw ndjson and includes tool summary" {
    local fixture="test/fixtures/loop-execute/cursor-stream-json-verifier.ndjson"
    usage_accumulate_cursor_stream "${fixture}"
    result="$(usage_render_cursor_stream_log_summary "${fixture}")"
    [[ ${result} == *"Agent summary:"* ]]
    [[ ${result} == *"read docs/explanation/architecture.md"* ]]
    [[ ${result} == *'"verdict": "REJECT"'* ]]
    [[ ${result} != *'"type":"tool_call"'* ]]
}

@test "usage_run_cursor_agent captures usage from live cursor stream-json" {
    if [[ -z ${CURSOR_API_KEY:-} ]]; then
        skip "CURSOR_API_KEY not set; export it to run live Cursor usage verification"
    fi
    if ! command -v agent > /dev/null 2>&1; then
        skip "Cursor agent CLI not installed"
    fi

    local rc=0
    usage_run_cursor_agent agent \
        -p "Reply with exactly the single word: ok" \
        --print \
        --output-format stream-json \
        --trust || rc=$?

    [ "${rc}" -eq 0 ]
    [ "${USAGE_INPUT_TOTAL}" -gt 0 ]
    [ "${USAGE_OUTPUT_TOTAL}" -gt 0 ]
    result="$(usage_build_json)"
    [ -n "${result}" ]
    [ "$(jq -r '.total_input_tokens' <<< "${result}")" -gt 0 ]
}

@test "usage_accumulate_claude_line keeps cache tokens out of the token totals" {
    local line='{"type":"result","total_cost_usd":0.865485,"usage":{"input_tokens":4815,"output_tokens":14276,"cache_creation_input_tokens":72780,"cache_read_input_tokens":2107374},"modelUsage":{"claude-sonnet-5":{}}}'
    usage_accumulate_claude_line "${line}"
    [ "${USAGE_INPUT_TOTAL}" -eq 4815 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 14276 ]
    [ "${USAGE_CACHE_WRITE_TOTAL}" -eq 72780 ]
    [ "${USAGE_CACHE_READ_TOTAL}" -eq 2107374 ]
    [ "${USAGE_COST_USD}" = "0.865485" ]
    [ "${USAGE_MODEL}" = "claude-sonnet-5" ]
}

@test "usage_accumulate_claude_line and usage_accumulate_cursor_line ignore a blank line" {
    run usage_accumulate_claude_line ""
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    run usage_accumulate_cursor_line ""
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "usage_accumulate_cost_usd sums across sessions and ignores junk" {
    usage_accumulate_cost_usd "0.500000"
    usage_accumulate_cost_usd "0.250000"
    usage_accumulate_cost_usd "not-a-number"
    usage_accumulate_cost_usd ""
    [ "${USAGE_COST_USD}" = "0.750000" ]
}

@test "usage_accumulate_cursor_line records cache tokens and no cost" {
    local line='{"type":"result","usage":{"inputTokens":4841,"outputTokens":31,"cacheReadTokens":5888,"cacheWriteTokens":120},"model":"composer-2.5"}'
    usage_accumulate_cursor_line "${line}"
    [ "${USAGE_INPUT_TOTAL}" -eq 4841 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 31 ]
    [ "${USAGE_CACHE_READ_TOTAL}" -eq 5888 ]
    [ "${USAGE_CACHE_WRITE_TOTAL}" -eq 120 ]
    [ "${USAGE_COST_USD}" = "" ]
}

@test "usage_build_json reports cache and cost without folding them into totals" {
    local out
    USAGE_INPUT_TOTAL=4815
    USAGE_OUTPUT_TOTAL=14276
    USAGE_CACHE_READ_TOTAL=2107374
    USAGE_CACHE_WRITE_TOTAL=72780
    USAGE_COST_USD="0.865485"
    USAGE_MODEL="claude-sonnet-5"
    out="$(usage_build_json)"
    [ "$(jq -r '.total_input_tokens' <<< "${out}")" = "4815" ]
    [ "$(jq -r '.cache_read_tokens' <<< "${out}")" = "2107374" ]
    [ "$(jq -r '.cache_write_tokens' <<< "${out}")" = "72780" ]
    [ "$(jq -r '.cost_usd' <<< "${out}")" = "0.865485" ]
}

@test "usage_build_json omits cost when the engine reports none" {
    local out
    USAGE_INPUT_TOTAL=4841
    USAGE_OUTPUT_TOTAL=31
    USAGE_COST_USD=""
    out="$(usage_build_json)"
    [ "$(jq -r 'has("cost_usd")' <<< "${out}")" = "false" ]
}

@test "usage_accumulate_claude_stream reads model from system init" {
    local tmpf
    tmpf="$(mktemp)"
    printf '%s\n' \
        '{"type":"system","subtype":"init","model":"claude-sonnet-5"}' \
        '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read"}]}}' \
        '{"type":"result","subtype":"success","usage":{"input_tokens":100,"output_tokens":20}}' \
        > "${tmpf}"
    usage_accumulate_claude_stream "${tmpf}"
    rm -f "${tmpf}"
    [ "${USAGE_INPUT_TOTAL}" -eq 100 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 20 ]
    [ "${USAGE_MODEL}" = "claude-sonnet-5" ]
}

@test "usage_accumulate_claude_stream ignores non-json lines" {
    local tmpf
    tmpf="$(mktemp)"
    printf '%s\n' \
        'npm warn something noisy' \
        '{"type":"result","usage":{"input_tokens":7,"output_tokens":3}}' \
        > "${tmpf}"
    usage_accumulate_claude_stream "${tmpf}"
    rm -f "${tmpf}"
    [ "${USAGE_INPUT_TOTAL}" -eq 7 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 3 ]
}

@test "usage_render_claude_stream_log_summary prints final text and hides ndjson" {
    local tmpf out
    tmpf="$(mktemp)"
    printf '%s\n' \
        '{"type":"system","subtype":"init","model":"claude-sonnet-5"}' \
        '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Edit"}]}}' \
        '{"type":"result","subtype":"success","num_turns":12,"duration_ms":4321,"result":"REASON: done","usage":{"input_tokens":5,"output_tokens":2}}' \
        > "${tmpf}"
    usage_accumulate_claude_stream "${tmpf}"
    out="$(usage_render_claude_stream_log_summary "${tmpf}")"
    rm -f "${tmpf}"
    [[ ${out} == *"turns=12"* ]]
    [[ ${out} == *"tools=1"* ]]
    [[ ${out} == *"REASON: done"* ]]
    [[ ${out} != *'"type":"result"'* ]]
    [[ ${out} != *"permission_denials"* ]]
}

@test "usage_render_claude_stream_log_summary surfaces non-empty permission_denials" {
    local tmpf out
    tmpf="$(mktemp)"
    printf '%s\n' \
        '{"type":"system","subtype":"init","model":"claude-sonnet-5"}' \
        '{"type":"result","subtype":"success","num_turns":3,"duration_ms":100,"result":"done","permission_denials":[{"tool_name":"Bash","tool_input":{"command":"gh issue edit 1"}}],"usage":{"input_tokens":5,"output_tokens":2}}' \
        > "${tmpf}"
    usage_accumulate_claude_stream "${tmpf}"
    out="$(usage_render_claude_stream_log_summary "${tmpf}")"
    rm -f "${tmpf}"
    [[ ${out} == *"::warning::Agent permission_denials:"* ]]
    [[ ${out} == *"gh issue edit 1"* ]]
}

@test "usage_render_claude_stream_log_summary warns when the session ended early" {
    local tmpf="${BATS_TEST_TMPDIR}/stream.ndjson" out

    printf '%s\n' '{"type":"result","subtype":"error_max_turns","terminal_reason":"max_turns","num_turns":100,"usage":{"input_tokens":5,"output_tokens":2}}' > "${tmpf}"
    usage_accumulate_claude_stream "${tmpf}"
    out="$(usage_render_claude_stream_log_summary "${tmpf}")"
    [[ ${out} == *"end_reason=max_turns"* ]]
    [[ ${out} == *"::warning::Agent ended early: role=agent end_reason=max_turns turns=100"* ]]

    # A CLI that sends no terminal_reason still reports the subtype.
    usage_reset_totals
    printf '%s\n' '{"type":"result","subtype":"error_max_turns","num_turns":100,"usage":{"input_tokens":5,"output_tokens":2}}' > "${tmpf}"
    usage_accumulate_claude_stream "${tmpf}"
    out="$(usage_render_claude_stream_log_summary "${tmpf}")"
    [[ ${out} == *"::warning::Agent ended early: role=agent end_reason=error_max_turns turns=100"* ]]
}

@test "usage_render_claude_stream_log_summary stays quiet when the session completed or gave no reason" {
    local tmpf="${BATS_TEST_TMPDIR}/stream.ndjson" out fields

    for fields in '"subtype":"success","terminal_reason":"completed",' '"subtype":"success",' ''; do
        usage_reset_totals
        printf '{"type":"result",%s"num_turns":3,"usage":{"input_tokens":5,"output_tokens":2}}\n' "${fields}" > "${tmpf}"
        usage_accumulate_claude_stream "${tmpf}"
        out="$(usage_render_claude_stream_log_summary "${tmpf}")"
        [[ ${out} == *"Agent summary:"* ]]
        [[ ${out} != *"Agent ended early"* ]]
    done
}

@test "usage_run_claude_agent captures usage and forwards exit code" {
    local out rc=0

    function claude {
        printf '%s\n' \
            '{"type":"system","subtype":"init","model":"claude-sonnet-5"}' \
            '{"type":"result","subtype":"success","num_turns":3,"result":"REASON: ok","usage":{"input_tokens":11,"output_tokens":4}}'
        return 0
    }
    # Redirect rather than command-substitute: a subshell would discard USAGE_*,
    # which is why agent_run_capture writes to a file.
    local out_file
    out_file="${BATS_TEST_TMPDIR}/claude-usage-out.txt"
    usage_run_claude_agent -p "prompt" > "${out_file}" || rc=$?
    out="$(cat "${out_file}")"
    [ "${rc}" -eq 0 ]
    [ "${USAGE_INPUT_TOTAL}" -eq 11 ]
    [ "${USAGE_OUTPUT_TOTAL}" -eq 4 ]
    [[ ${out} == *"REASON: ok"* ]]
}

@test "usage_session_begin clears the model so the next session does not inherit it" {
    usage_session_begin "maker" 1
    USAGE_MODEL="claude-sonnet-5"
    usage_session_end

    usage_session_begin "checker" 1
    [ "${USAGE_MODEL}" = "" ]
}

@test "usage_session_end records only the session's own tokens and cost" {
    usage_session_begin "maker" 1
    usage_accumulate_claude_line '{"type":"result","total_cost_usd":0.435638,"usage":{"input_tokens":26,"output_tokens":10642,"cache_read_input_tokens":724245,"cache_creation_input_tokens":73727}}'
    USAGE_MODEL="claude-sonnet-5"
    usage_session_end

    usage_session_begin "checker" 1
    usage_accumulate_claude_line '{"type":"result","total_cost_usd":0.746415,"usage":{"input_tokens":22,"output_tokens":6410,"cache_read_input_tokens":463673,"cache_creation_input_tokens":56675}}'
    USAGE_MODEL="claude-opus-5"
    usage_session_end

    # The checker record must not absorb the maker session that ran before it.
    [ "$(jq -r '.[1].role' <<< "${USAGE_SESSIONS_JSON}")" = "checker" ]
    [ "$(jq -r '.[1].model' <<< "${USAGE_SESSIONS_JSON}")" = "claude-opus-5" ]
    [ "$(jq -r '.[1].input' <<< "${USAGE_SESSIONS_JSON}")" -eq 22 ]
    [ "$(jq -r '.[1].output' <<< "${USAGE_SESSIONS_JSON}")" -eq 6410 ]
    [ "$(jq -r '.[1].cost_usd' <<< "${USAGE_SESSIONS_JSON}")" = "0.746415" ]
    [ "$(jq -r '.[0].attempt' <<< "${USAGE_SESSIONS_JSON}")" -eq 1 ]
}

@test "usage_session_end records each session's own end reason" {
    usage_session_begin "maker" 1
    usage_accumulate_claude_line '{"type":"result","terminal_reason":"max_turns","usage":{"input_tokens":5,"output_tokens":2}}'
    usage_session_end

    # A session that died before its result event must not inherit the maker's reason.
    usage_session_begin "checker" 1
    usage_session_end

    [ "$(jq -r '.[0].end_reason' <<< "${USAGE_SESSIONS_JSON}")" = "max_turns" ]
    [ "$(jq -r '.[1] | has("end_reason")' <<< "${USAGE_SESSIONS_JSON}")" = "false" ]
}

@test "usage_build_json reports by_model and sessions for a maker/checker run" {
    local out

    usage_session_begin "maker" 1
    usage_accumulate_claude_line '{"type":"result","total_cost_usd":0.435638,"usage":{"input_tokens":26,"output_tokens":10642}}'
    USAGE_MODEL="claude-sonnet-5"
    usage_session_end

    usage_session_begin "checker" 1
    usage_accumulate_claude_line '{"type":"result","total_cost_usd":0.746415,"usage":{"input_tokens":22,"output_tokens":6410}}'
    USAGE_MODEL="claude-opus-5"
    usage_session_end

    out="$(usage_build_json)"
    [ "$(jq -r '.total_input_tokens' <<< "${out}")" -eq 48 ]
    [ "$(jq -r '.total_output_tokens' <<< "${out}")" -eq 17052 ]
    [ "$(jq -r '.cost_usd' <<< "${out}")" = "1.182053" ]
    # A mixed run must not claim one model for every token.
    [ "$(jq -r 'has("model")' <<< "${out}")" = "false" ]
    [ "$(jq -r '.models | join(",")' <<< "${out}")" = "claude-opus-5,claude-sonnet-5" ]
    [ "$(jq -r '.by_model["claude-sonnet-5"].tokens' <<< "${out}")" -eq 10668 ]
    [ "$(jq -r '.by_model["claude-sonnet-5"].cost_usd' <<< "${out}")" = "0.435638" ]
    [ "$(jq -r '.by_model["claude-opus-5"].tokens' <<< "${out}")" -eq 6432 ]
    [ "$(jq -r '.by_model["claude-opus-5"].cost_usd' <<< "${out}")" = "0.746415" ]
    [ "$(jq -r '.sessions | length' <<< "${out}")" -eq 2 ]
    [ "$(jq -r '.sessions[0].role' <<< "${out}")" = "maker" ]
}

@test "usage_build_json keeps a single model field when one model ran" {
    local out

    usage_session_begin "agent" ""
    usage_accumulate_claude_line '{"type":"result","usage":{"input_tokens":10,"output_tokens":5}}'
    USAGE_MODEL="claude-sonnet-5"
    usage_session_end

    out="$(usage_build_json)"
    [ "$(jq -r '.model' <<< "${out}")" = "claude-sonnet-5" ]
    [ "$(jq -r 'has("models")' <<< "${out}")" = "false" ]
    [ "$(jq -r '.sessions[0] | has("attempt")' <<< "${out}")" = "false" ]
}

@test "usage_render_agent_line reports session figures, not run totals" {
    local out

    usage_session_begin "maker" 1
    usage_accumulate_claude_line '{"type":"result","total_cost_usd":0.4,"usage":{"input_tokens":26,"output_tokens":10642}}'
    usage_session_end

    usage_session_begin "checker" 1
    usage_accumulate_claude_line '{"type":"result","total_cost_usd":1.1,"usage":{"input_tokens":22,"output_tokens":6410}}'
    out="$(usage_render_agent_line)"
    usage_session_end

    [[ ${out} == *"input=22"* ]]
    [[ ${out} == *"output=6410"* ]]
    [[ ${out} == *"cost_usd=1.100000"* ]]
}

@test "usage_render_cursor_stream_log_summary prints one line per tool call" {
    local stream="${BATS_TEST_TMPDIR}/tools.ndjson"
    printf '%s\n' '{"type":"tool_call","n":"one"}' '{"type":"tool_call","n":"two"}' > "${stream}"
    usage_cursor_stream_tool_summary_line() { printf 'tool %s' "$(jq -r '.n' <<< "$1")"; }

    run usage_render_cursor_stream_log_summary "${stream}"
    [ "$status" -eq 0 ]
    [[ $'\n'"${output}"$'\n' == *$'\ntool one\ntool two\n'* ]]
}

@test "usage_session_capped is true only for a turn or spend cap" {
    local value
    for value in max_turns budget_exhausted error_max_turns error_max_budget_usd; do
        USAGE_SESSION_END_REASON="${value}"
        usage_session_capped
    done
    for value in "" completed success api_error error_during_execution; do
        USAGE_SESSION_END_REASON="${value}"
        run usage_session_capped
        [ "${status}" -eq 1 ]
    done
}
