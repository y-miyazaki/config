#!/bin/bash
#######################################
# Description: Token usage capture for agent engine sessions (loop-execute, loop-agent-once)
#
# Usage: loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#
# Output:
# - None (library file, sourced by _all.sh)
#
# Design Rules:
# - Cursor stream-json: sum terminal result events; model from system init
# - Measured usage is aggregated across maker and checker sessions
# - Claude stream-json is measured too (usage_accumulate_claude_stream); other engines are estimate-only
#######################################

#######################################
# Global variables
#######################################
# Cumulative measured token totals across all agent sessions in one loop run
USAGE_INPUT_TOTAL=0
USAGE_OUTPUT_TOTAL=0
USAGE_CACHE_READ_TOTAL=0
USAGE_CACHE_WRITE_TOTAL=0
USAGE_COST_USD=""
USAGE_MODEL=""
# Per-session records (role/model/token/cost breakdown) for one loop run
USAGE_SESSIONS_JSON="[]"
# Session scope: role/attempt plus the totals snapshot taken at session start
USAGE_SESSION_ROLE=""
USAGE_SESSION_ATTEMPT=""
# Why the claude CLI ended the session, verbatim (completed, max_turns, api_error, ...); empty = not reported
USAGE_SESSION_END_REASON=""
USAGE_SESSION_BASE_INPUT=0
USAGE_SESSION_BASE_OUTPUT=0
USAGE_SESSION_BASE_CACHE_READ=0
USAGE_SESSION_BASE_CACHE_WRITE=0
USAGE_SESSION_BASE_COST=""

#######################################
# usage_accumulate_claude_line: Fold one claude stream-json line into totals
#
# Description:
#   Ignores non-JSON lines. Reads the model from the system init event and the
#   token counts and end reason from the result event.
#
# Globals:
#   USAGE_INPUT_TOTAL - Incremented when result usage is present
#   USAGE_OUTPUT_TOTAL - Incremented when result usage is present
#   USAGE_MODEL - Set from system init or result metadata
#   USAGE_SESSION_END_REASON - Set from the result event
#
# Arguments:
#   $1 - Single NDJSON line from claude stream-json output
#
# Outputs:
#   None
#
# Returns:
#   0 on success
#
#######################################
function usage_accumulate_claude_line {
    local line="${1:-}"
    local event_type input output cache_write cache_read cost model

    [[ -z ${line} || ${line} != \{* ]] && return 0

    event_type="$(jq -r '.type // empty' <<< "${line}" 2> /dev/null || true)"
    if [[ ${event_type} == "system" ]]; then
        model="$(jq -r '.model // empty' <<< "${line}" 2> /dev/null || true)"
        if [[ -n ${model} && -z ${USAGE_MODEL} ]]; then
            USAGE_MODEL="${model}"
        fi
        return 0
    fi
    [[ ${event_type} == "result" ]] || return 0

    # terminal_reason is the finer value; a CLI that omits it still sends subtype
    USAGE_SESSION_END_REASON="$(jq -r '.terminal_reason // .subtype // empty' <<< "${line}" 2> /dev/null || true)"
    input="$(jq -r '(.usage.input_tokens // 0)' <<< "${line}" 2> /dev/null || echo "0")"
    output="$(jq -r '(.usage.output_tokens // 0)' <<< "${line}" 2> /dev/null || echo "0")"
    cache_write="$(jq -r '(.usage.cache_creation_input_tokens // 0)' <<< "${line}" 2> /dev/null || echo "0")"
    cache_read="$(jq -r '(.usage.cache_read_input_tokens // 0)' <<< "${line}" 2> /dev/null || echo "0")"
    cost="$(jq -r '(.total_cost_usd // empty)' <<< "${line}" 2> /dev/null || true)"
    model="$(jq -r '(.modelUsage // {} | keys | first) // empty' <<< "${line}" 2> /dev/null || true)"

    if [[ ${input} =~ ^[0-9]+$ ]]; then
        USAGE_INPUT_TOTAL=$((USAGE_INPUT_TOTAL + input))
    fi
    if [[ ${output} =~ ^[0-9]+$ ]]; then
        USAGE_OUTPUT_TOTAL=$((USAGE_OUTPUT_TOTAL + output))
    fi
    if [[ ${cache_write} =~ ^[0-9]+$ ]]; then
        USAGE_CACHE_WRITE_TOTAL=$((USAGE_CACHE_WRITE_TOTAL + cache_write))
    fi
    if [[ ${cache_read} =~ ^[0-9]+$ ]]; then
        USAGE_CACHE_READ_TOTAL=$((USAGE_CACHE_READ_TOTAL + cache_read))
    fi
    usage_accumulate_cost_usd "${cost}"
    if [[ -n ${model} ]]; then
        USAGE_MODEL="${model}"
    fi
}

#######################################
# usage_accumulate_claude_stream: Sum usage from a claude stream-json capture file
#
# Description:
#   Claude Code emits one NDJSON event per line in stream-json mode and reports
#   token usage once, on the terminal result event. Cache creation and cache
#   read tokens are totaled separately from input tokens (cache_read_tokens,
#   cache_write_tokens) because they are priced differently.
#
# Globals:
#   USAGE_INPUT_TOTAL - Running total of input tokens
#   USAGE_OUTPUT_TOTAL - Running total of output tokens
#   USAGE_MODEL - Model name reported by the CLI
#
# Arguments:
#   $1 - Path to the captured NDJSON stream file
#
# Outputs:
#   None
#
# Returns:
#   0 on success
#
#######################################
function usage_accumulate_claude_stream {
    local stream_file="${1:?stream_file required}"
    local line

    [[ -f ${stream_file} ]] || return 0

    while IFS= read -r line || [[ -n ${line} ]]; do
        usage_accumulate_claude_line "${line}"
    done < "${stream_file}"
}

#######################################
# usage_accumulate_cost_usd: Add one engine-reported cost figure to the run total
#
# Description:
#   Cost arrives as a decimal, so the running total is kept in awk rather than
#   bash integer arithmetic. Engines that report no cost leave the total empty,
#   which is what tells the budget guard to fall back to token counting.
#
# Globals:
#   USAGE_COST_USD - Running cost total, empty when no engine reported one
#
# Arguments:
#   $1 - Cost for this session as reported by the CLI, may be empty
#
# Outputs:
#   None
#
# Returns:
#   0 on success
#
#######################################
function usage_accumulate_cost_usd {
    local cost="${1:-}"

    [[ -z ${cost} ]] && return 0
    [[ ${cost} =~ ^[0-9]+([.][0-9]+)?$ ]] || return 0
    USAGE_COST_USD="$(awk -v a="${USAGE_COST_USD:-0}" -v b="${cost}" 'BEGIN { printf "%.6f", a + b }')"
}

#######################################
# usage_accumulate_cursor_line: Parse one stream-json line into usage totals
#
# Description:
#   Ignores non-JSON lines. Handles system init (model) and result (usage) events.
#   Accepts camelCase and snake_case usage field names from Cursor CLI versions.
#
# Globals:
#   USAGE_INPUT_TOTAL - Incremented when result usage is present
#   USAGE_OUTPUT_TOTAL - Incremented when result usage is present
#   USAGE_MODEL - Set from system init or result metadata
#
# Arguments:
#   $1 - Single NDJSON line from cursor stream-json output
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function usage_accumulate_cursor_line {
    local line="${1:-}"
    local event_type input output cache_read cache_write model

    [[ -z ${line} || ${line} != \{* ]] && return 0

    event_type="$(jq -r '.type // empty' <<< "${line}" 2> /dev/null || true)"
    if [[ ${event_type} == "system" ]]; then
        model="$(jq -r '.model // empty' <<< "${line}" 2> /dev/null || true)"
        if [[ -n ${model} && -z ${USAGE_MODEL} ]]; then
            USAGE_MODEL="${model}"
        fi
        return 0
    fi
    [[ ${event_type} == "result" ]] || return 0

    input="$(jq -r '
      (.usage.inputTokens // .usage.input_tokens // .usage.total_input_tokens // .usage.prompt_tokens // 0)
    ' <<< "${line}" 2> /dev/null || echo "0")"
    output="$(jq -r '
      (.usage.outputTokens // .usage.output_tokens // .usage.total_output_tokens // .usage.completion_tokens // 0)
    ' <<< "${line}" 2> /dev/null || echo "0")"
    cache_read="$(jq -r '
      (.usage.cacheReadTokens // .usage.cache_read_tokens // 0)
    ' <<< "${line}" 2> /dev/null || echo "0")"
    cache_write="$(jq -r '
      (.usage.cacheWriteTokens // .usage.cache_write_tokens // 0)
    ' <<< "${line}" 2> /dev/null || echo "0")"
    model="$(jq -r '.model // .usage.model // empty' <<< "${line}" 2> /dev/null || true)"

    if [[ ${input} =~ ^[0-9]+$ ]]; then
        USAGE_INPUT_TOTAL=$((USAGE_INPUT_TOTAL + input))
    fi
    if [[ ${output} =~ ^[0-9]+$ ]]; then
        USAGE_OUTPUT_TOTAL=$((USAGE_OUTPUT_TOTAL + output))
    fi
    if [[ ${cache_read} =~ ^[0-9]+$ ]]; then
        USAGE_CACHE_READ_TOTAL=$((USAGE_CACHE_READ_TOTAL + cache_read))
    fi
    if [[ ${cache_write} =~ ^[0-9]+$ ]]; then
        USAGE_CACHE_WRITE_TOTAL=$((USAGE_CACHE_WRITE_TOTAL + cache_write))
    fi
    # Cursor reports no cost field at all, so USAGE_COST_USD stays empty and
    # the budget guard falls back to tokens for this engine.
    if [[ -n ${model} ]]; then
        USAGE_MODEL="${model}"
    fi
}

#######################################
# usage_accumulate_cursor_stream: Sum usage from a cursor stream-json capture file
#
# Description:
#   Reads NDJSON lines from a Cursor CLI --output-format stream-json capture.
#   Adds input/output token counts from terminal result events and records the
#   model name from system init or result metadata when present.
#
# Globals:
#   USAGE_INPUT_TOTAL - Running total of input tokens
#   USAGE_OUTPUT_TOTAL - Running total of output tokens
#   USAGE_MODEL - Last known model name from the stream
#
# Arguments:
#   $1 - Path to captured stream-json output file
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function usage_accumulate_cursor_stream {
    local stream_file="${1:?stream_file required}"
    local line

    [[ -f ${stream_file} ]] || return 0

    while IFS= read -r line || [[ -n ${line} ]]; do
        usage_accumulate_cursor_line "${line}"
    done < "${stream_file}"
}

#######################################
# usage_build_json: Serialize accumulated usage for workflow outputs
#
# Description:
#   Emits a compact JSON object for the usage_json output and run log.
#   Returns an empty string when no measured tokens were captured.
#
# Globals:
#   USAGE_INPUT_TOTAL - Total input tokens captured
#   USAGE_OUTPUT_TOTAL - Total output tokens captured
#   USAGE_MODEL - Model name when reported by the CLI
#
# Arguments:
#   None
#
# Outputs:
#   JSON object to stdout, or empty string when usage is unavailable
#
# Returns:
#   0 on success
#
#######################################
function usage_build_json {
    if [[ ${USAGE_INPUT_TOTAL} -eq 0 && ${USAGE_OUTPUT_TOTAL} -eq 0 ]]; then
        printf ''
        return 0
    fi
    # Cache counts are reported for visibility but deliberately left out of the
    # token totals: a cache read is billed at a fraction of a fresh input token,
    # and that fraction is a pricing decision that changes without notice, so
    # folding it in with a hardcoded weight would be wrong by an unknown factor.
    # cost_usd is the figure to budget against wherever the engine reports one.
    jq -nc \
        --argjson total_input_tokens "${USAGE_INPUT_TOTAL}" \
        --argjson total_output_tokens "${USAGE_OUTPUT_TOTAL}" \
        --argjson cache_read_tokens "${USAGE_CACHE_READ_TOTAL}" \
        --argjson cache_write_tokens "${USAGE_CACHE_WRITE_TOTAL}" \
        --argjson sessions "${USAGE_SESSIONS_JSON:-[]}" \
        --arg cost_usd "${USAGE_COST_USD}" \
        --arg model "${USAGE_MODEL}" \
        '($sessions | map(select(.model != null))) as $modeled
         | ($modeled | map(.model) | unique) as $models
         | {total_input_tokens: $total_input_tokens, total_output_tokens: $total_output_tokens,
            cache_read_tokens: $cache_read_tokens, cache_write_tokens: $cache_write_tokens}
         + (if ($cost_usd | length) > 0 then {cost_usd: ($cost_usd | tonumber)} else {} end)
         # model stays single-valued only when the run used exactly one model;
         # a mixed maker/checker run would otherwise label every token with
         # whichever model happened to run last. by_model is the real answer.
         + (if ($models | length) == 1 then {model: $models[0]}
            elif ($models | length) > 1 then {models: $models}
            elif ($model | length) > 0 then {model: $model}
            else {} end)
         + (if ($modeled | length) > 0 then
              {by_model: ($modeled | group_by(.model) | map({
                 key: .[0].model,
                 value: ({tokens: (map(.input + .output) | add),
                          cache_read_tokens: (map(.cache_read) | add),
                          cache_write_tokens: (map(.cache_write) | add)}
                   + (if any(.[]; has("cost_usd"))
                      then {cost_usd: (map(.cost_usd // 0) | add | . * 1000000 | round / 1000000)}
                      else {} end))
               }) | from_entries)}
            else {} end)
         + (if ($sessions | length) > 0 then {sessions: $sessions} else {} end)'
}

#######################################
# usage_cursor_stream_tool_summary_line: Format one tool_call started event for logs
#
# Globals:
#   None
#
# Arguments:
#   $1 - Single NDJSON line
#
# Outputs:
#   One-line tool summary to stdout, or nothing when not a started tool call
#
# Returns:
#   0 on success
#
#######################################
function usage_cursor_stream_tool_summary_line {
    local line="${1:-}"
    local subtype path command

    [[ ${line} == \{* ]] || return 1
    subtype="$(jq -r '.subtype // empty' <<< "${line}" 2> /dev/null || true)"
    [[ ${subtype} == "started" ]] || return 1

    if jq -e '.tool_call.readToolCall' > /dev/null 2>&1 <<< "${line}"; then
        path="$(jq -r '.tool_call.readToolCall.args.path // "unknown"' <<< "${line}")"
        printf '  read %s\n' "${path}"
        return 0
    fi
    if jq -e '.tool_call.writeToolCall' > /dev/null 2>&1 <<< "${line}"; then
        path="$(jq -r '.tool_call.writeToolCall.args.path // "unknown"' <<< "${line}")"
        printf '  write %s\n' "${path}"
        return 0
    fi
    if jq -e '.tool_call.grepToolCall' > /dev/null 2>&1 <<< "${line}"; then
        command="$(jq -r '.tool_call.grepToolCall.args.pattern // "pattern"' <<< "${line}")"
        printf '  grep %s\n' "${command}"
        return 0
    fi
    if jq -e '.tool_call.shellToolCall' > /dev/null 2>&1 <<< "${line}"; then
        command="$(jq -r '.tool_call.shellToolCall.args.command // "command"' <<< "${line}")"
        printf '  shell %s\n' "${command:0:120}"
        return 0
    fi
    if jq -e '.tool_call.runTerminalCommand' > /dev/null 2>&1 <<< "${line}"; then
        command="$(jq -r '.tool_call.runTerminalCommand.args.command // "command"' <<< "${line}")"
        printf '  shell %s\n' "${command:0:120}"
        return 0
    fi
    return 1
}

#######################################
# usage_extract_cursor_stream_text: Reconstruct assistant text from stream-json
#
# Description:
#   Concatenates assistant message text and falls back to the terminal result
#   field so downstream parsers can read fenced JSON verdict blocks.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Path to stream-json capture file
#
# Outputs:
#   Extracted assistant text to stdout
#
# Returns:
#   0 on success
#
#######################################
function usage_extract_cursor_stream_text {
    local stream_file="${1:?stream_file required}"
    local line event_type chunk assistant_text="" result_text=""

    [[ -f ${stream_file} ]] || return 0

    while IFS= read -r line || [[ -n ${line} ]]; do
        [[ -z ${line} || ${line} != \{* ]] && continue
        event_type="$(jq -r '.type // empty' <<< "${line}" 2> /dev/null || true)"
        case "${event_type}" in
            assistant)
                chunk="$(jq -r '
                  [.message.content[]? | select((.type // "text") == "text") | .text] | join("")
                ' <<< "${line}" 2> /dev/null || true)"
                if [[ -n ${chunk} ]]; then
                    assistant_text="${assistant_text}${chunk}"$'\n'
                fi
                ;;
            result)
                chunk="$(jq -r '.result // empty' <<< "${line}" 2> /dev/null || true)"
                if [[ -n ${chunk} ]]; then
                    result_text="${chunk}"
                fi
                ;;
        esac
    done < "${stream_file}"

    if [[ -n ${assistant_text} ]]; then
        printf '%s' "${assistant_text}"
    elif [[ -n ${result_text} ]]; then
        printf '%s' "${result_text}"
    fi
}

#######################################
# usage_is_cursor_stream_json_file: Detect Cursor CLI stream-json capture files
#
# Globals:
#   None
#
# Arguments:
#   $1 - Path to candidate capture file
#
# Outputs:
#   None
#
# Returns:
#   0 when the file looks like NDJSON stream-json, 1 otherwise
#
#######################################
function usage_is_cursor_stream_json_file {
    local stream_file="${1:?stream_file required}"
    local first_line event_type

    [[ -f ${stream_file} ]] || return 1
    first_line="$(grep -m1 '^{' "${stream_file}" 2> /dev/null || true)"
    [[ -n ${first_line} ]] || return 1
    event_type="$(jq -r '.type // empty' <<< "${first_line}" 2> /dev/null || true)"
    [[ ${event_type} =~ ^(system|assistant|tool_call|result|user)$ ]]
}

#######################################
# usage_render_agent_line: Print the usage line for the session just finished
#
# Description:
#   Reports this session's own tokens and cost. Before sessions existed the
#   line printed the run totals, so a checker line silently included the maker
#   that ran before it.
#
# Globals:
#   USAGE_* - Read
#
# Arguments:
#   None
#
# Outputs:
#   Usage line to stdout
#
# Returns:
#   0 on success
#
#######################################
function usage_render_agent_line {
    local cost="unreported"

    if [[ -n ${USAGE_SESSION_ROLE} ]]; then
        cost="$(usage_session_cost_delta)"
    else
        cost="${USAGE_COST_USD}"
    fi
    echo "Agent usage:" \
        "input=$(usage_session_or_total "${USAGE_INPUT_TOTAL}" "${USAGE_SESSION_BASE_INPUT}")" \
        "output=$(usage_session_or_total "${USAGE_OUTPUT_TOTAL}" "${USAGE_SESSION_BASE_OUTPUT}")" \
        "cache_read=$(usage_session_or_total "${USAGE_CACHE_READ_TOTAL}" "${USAGE_SESSION_BASE_CACHE_READ}")" \
        "cache_write=$(usage_session_or_total "${USAGE_CACHE_WRITE_TOTAL}" "${USAGE_SESSION_BASE_CACHE_WRITE}")" \
        "cost_usd=${cost:-unreported}"
}

#######################################
# usage_render_claude_stream_log_summary: Print claude run summary and final text
#
# Description:
#   Replaces the plain text that --bare used to put on stdout. The final result
#   text must still reach stdout verbatim because the loop parses the agent
#   report out of it.
#
# Globals:
#   USAGE_INPUT_TOTAL - Input token total for the summary line
#   USAGE_OUTPUT_TOTAL - Output token total for the summary line
#   USAGE_MODEL - Model name for the summary line
#   USAGE_SESSION_END_REASON - End reason for the summary line and the warning
#
# Arguments:
#   $1 - Path to the captured NDJSON stream file
#
# Outputs:
#   Summary line, usage line, a warning annotation when the session ended early,
#   a permission_denials warning annotation when any tool call was denied, then
#   the agent's final text
#
# Returns:
#   0 on success
#
#######################################
function usage_render_claude_stream_log_summary {
    local stream_file="${1:?stream_file required}"
    local tool_count duration_ms num_turns result_text permission_denials

    [[ -f ${stream_file} ]] || return 0

    # fromjson? per line, not slurp: the CLI interleaves plain warning lines and
    # a slurped parse would abort on the first one, zeroing every field.
    tool_count="$(jq -rR 'fromjson? | select(.type == "assistant")
        | .message.content[]? | select(.type == "tool_use") | .name' \
        "${stream_file}" 2> /dev/null | wc -l | tr -d ' ')"
    duration_ms="$(jq -rR 'fromjson? | select(.type == "result") | .duration_ms // 0' \
        "${stream_file}" 2> /dev/null | tail -1)"
    num_turns="$(jq -rR 'fromjson? | select(.type == "result") | .num_turns // 0' \
        "${stream_file}" 2> /dev/null | tail -1)"
    permission_denials="$(jq -cR 'fromjson? | select(.type == "result") | .permission_denials // []' \
        "${stream_file}" 2> /dev/null | tail -1)"

    echo "Agent summary: role=${USAGE_SESSION_ROLE:-agent} model=${USAGE_MODEL:-unknown}" \
        "tools=${tool_count:-0} turns=${num_turns:-0} duration_ms=${duration_ms:-0}" \
        "end_reason=${USAGE_SESSION_END_REASON:-unknown}"
    usage_render_agent_line
    # The caller only sees a non-zero exit, which looks the same for a turn limit and an API error.
    case "${USAGE_SESSION_END_REASON}" in
        "" | completed | success) ;;
        *)
            echo "::warning::Agent ended early: role=${USAGE_SESSION_ROLE:-agent}" \
                "end_reason=${USAGE_SESSION_END_REASON} turns=${num_turns:-0}"
            ;;
    esac
    # A denial means the session silently skipped work it was asked to do, and the
    # run still exits zero; surface it as an annotation so it is not buried in logs.
    if [[ -n ${permission_denials} && ${permission_denials} != "[]" ]]; then
        echo "::warning::Agent permission_denials: ${permission_denials}"
    fi

    result_text="$(jq -rR 'fromjson? | select(.type == "result") | .result // empty' \
        "${stream_file}" 2> /dev/null || true)"
    if [[ -n ${result_text} ]]; then
        echo ""
        printf '%s\n' "${result_text}"
    fi
}

#######################################
# usage_render_cursor_stream_log_summary: Print concise CI log for a stream-json capture
#
# Description:
#   Emits model, tool call summaries, token usage, and the extracted assistant
#   text so tee'd artifacts remain parseable by the checker.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Path to stream-json capture file
#
# Outputs:
#   Human-readable summary to stdout
#
# Returns:
#   0 on success
#
#######################################
function usage_render_cursor_stream_log_summary {
    local stream_file="${1:?stream_file required}"
    local line event_type model="" duration_ms="0"
    local tool_count=0 assistant_text="" tool_summary="" summary_line

    [[ -f ${stream_file} ]] || return 0

    while IFS= read -r line || [[ -n ${line} ]]; do
        [[ -z ${line} || ${line} != \{* ]] && continue
        event_type="$(jq -r '.type // empty' <<< "${line}" 2> /dev/null || true)"
        case "${event_type}" in
            system)
                if [[ -z ${model} ]]; then
                    model="$(jq -r '.model // empty' <<< "${line}" 2> /dev/null || true)"
                fi
                ;;
            tool_call)
                if summary_line="$(usage_cursor_stream_tool_summary_line "${line}")"; then
                    tool_summary+="${summary_line}"$'\n'
                    tool_count=$((tool_count + 1))
                fi
                ;;
            result)
                duration_ms="$(jq -r '.duration_ms // 0' <<< "${line}" 2> /dev/null || true)"
                ;;
        esac
    done < "${stream_file}"

    assistant_text="$(usage_extract_cursor_stream_text "${stream_file}")"

    echo "Agent summary: role=${USAGE_SESSION_ROLE:-agent} model=${model:-unknown}" \
        "tools=${tool_count} duration_ms=${duration_ms}"
    usage_render_agent_line
    if [[ -n ${tool_summary} ]]; then
        printf '%s' "${tool_summary}"
    fi
    if [[ -n ${assistant_text} ]]; then
        echo ""
        printf '%s\n' "${assistant_text}"
    fi
}

#######################################
# usage_reset_totals: Clear accumulated usage counters
#
# Description:
#   Resets module globals at the start of each agent run.
#
# Globals:
#   USAGE_INPUT_TOTAL - Reset to 0
#   USAGE_OUTPUT_TOTAL - Reset to 0
#   USAGE_MODEL - Reset to empty string
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function usage_reset_totals {
    USAGE_INPUT_TOTAL=0
    USAGE_OUTPUT_TOTAL=0
    USAGE_CACHE_READ_TOTAL=0
    USAGE_CACHE_WRITE_TOTAL=0
    USAGE_COST_USD=""
    USAGE_MODEL=""
    USAGE_SESSIONS_JSON="[]"
    USAGE_SESSION_ROLE=""
    USAGE_SESSION_ATTEMPT=""
    USAGE_SESSION_END_REASON=""
}

#######################################
# usage_run_claude_agent: Run Claude Code CLI and capture stream-json usage
#
# Description:
#   Invokes the CLI in stream-json mode, captures raw NDJSON for usage
#   accounting, then prints the summary and the agent's final text so the
#   downstream report parser sees the same stdout --bare used to produce.
#
# Globals:
#   USAGE_INPUT_TOTAL, USAGE_OUTPUT_TOTAL, USAGE_MODEL - Updated after run
#
# Arguments:
#   $@ - Arguments forwarded to the claude CLI
#
# Outputs:
#   Summary, usage, and the agent's final text on stdout
#
# Returns:
#   Claude CLI exit code
#
#######################################
function usage_run_claude_agent {
    local stream_file rc=0

    stream_file="$(mktemp)"
    claude "$@" > "${stream_file}" 2>&1 || rc=$?
    usage_accumulate_claude_stream "${stream_file}"
    usage_render_claude_stream_log_summary "${stream_file}"
    rm -f "${stream_file}"
    return "${rc}"
}

#######################################
# usage_run_cursor_agent: Run Cursor CLI and capture stream-json usage
#
# Description:
#   Invokes the Cursor agent in headless stream-json mode, captures raw NDJSON
#   for usage accounting, and prints a concise summary for CI logs.
#
# Globals:
#   USAGE_INPUT_TOTAL, USAGE_OUTPUT_TOTAL, USAGE_MODEL - Updated after run
#
# Arguments:
#   $1 - Agent binary name (agent or cursor-agent)
#   $@ - Remaining arguments forwarded to the Cursor CLI
#
# Outputs:
#   None
#
# Returns:
#   Cursor CLI exit code
#
#######################################
function usage_run_cursor_agent {
    local agent_bin="${1:?agent_bin required}"
    shift
    local stream_file rc=0

    stream_file="$(mktemp)"
    "${agent_bin}" "$@" > "${stream_file}" 2>&1 || rc=$?
    usage_accumulate_cursor_stream "${stream_file}"
    usage_render_cursor_stream_log_summary "${stream_file}"
    rm -f "${stream_file}"
    return "${rc}"
}

#######################################
# usage_session_begin: Open a session scope for one agent invocation
#
# Description:
#   Snapshots the cumulative totals so usage_session_end can derive this
#   session's own figures by difference. The engine accumulators keep writing
#   to the run totals unchanged; only the breakdown is new. USAGE_MODEL is
#   cleared because it names the model of the session currently running, and a
#   stale value would make the next session inherit the previous model.
#
# Globals:
#   USAGE_SESSION_* - Written
#   USAGE_MODEL - Cleared
#   USAGE_*_TOTAL, USAGE_COST_USD - Read for the snapshot
#
# Arguments:
#   $1 - Role for this session (maker|checker|agent)
#   $2 - Attempt number (optional)
#
# Outputs:
#   None
#
# Returns:
#   0 on success
#
#######################################
function usage_session_begin {
    USAGE_SESSION_ROLE="${1:-agent}"
    USAGE_SESSION_ATTEMPT="${2:-}"
    USAGE_SESSION_END_REASON=""
    USAGE_SESSION_BASE_INPUT="${USAGE_INPUT_TOTAL}"
    USAGE_SESSION_BASE_OUTPUT="${USAGE_OUTPUT_TOTAL}"
    USAGE_SESSION_BASE_CACHE_READ="${USAGE_CACHE_READ_TOTAL}"
    USAGE_SESSION_BASE_CACHE_WRITE="${USAGE_CACHE_WRITE_TOTAL}"
    USAGE_SESSION_BASE_COST="${USAGE_COST_USD}"
    USAGE_MODEL=""
}

#######################################
# usage_session_capped: Return 0 when the last session was stopped by its turn or spend cap
#
# Description:
#   Such a session did not finish: a maker leaves partial work and a checker no
#   verdict to trust. Only the claude CLI reports an end reason.
#
# Globals:
#   USAGE_SESSION_END_REASON - End reason of the last session (read)
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   0 when capped, 1 otherwise
#
#######################################
function usage_session_capped {
    # The first two are terminal_reason values, the last two the subtype fallback
    case "${USAGE_SESSION_END_REASON:-}" in
        max_turns | budget_exhausted | error_max_turns | error_max_budget_usd) return 0 ;;
        *) return 1 ;;
    esac
}

#######################################
# usage_session_cost_delta: Cost spent by the open session
#
# Description:
#   Subtracts the session-start cost snapshot from the run total in awk so the
#   decimal arithmetic matches usage_accumulate_cost_usd. Prints an empty string when
#   the engine reports no cost at all.
#
# Globals:
#   USAGE_COST_USD, USAGE_SESSION_BASE_COST - Read
#
# Arguments:
#   None
#
# Outputs:
#   Session cost as a decimal string, or an empty string when unreported
#
# Returns:
#   0 on success
#
#######################################
function usage_session_cost_delta {
    [[ -z ${USAGE_COST_USD} ]] && return 0
    awk -v a="${USAGE_COST_USD}" -v b="${USAGE_SESSION_BASE_COST:-0}" \
        'BEGIN { printf "%.6f", a - b }'
}

#######################################
# usage_session_end: Close the open session and record its breakdown
#
# Description:
#   Appends one record to USAGE_SESSIONS_JSON holding the delta between the
#   snapshot and the current totals. Sessions are what make per-model cost
#   visible: a run mixing a sonnet maker with an opus checker reports one
#   blended total, and only the records say which model spent what.
#
# Globals:
#   USAGE_SESSIONS_JSON - Appended to
#   USAGE_SESSION_* - Read and cleared
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   0 on success
#
#######################################
function usage_session_end {
    local cost

    [[ -z ${USAGE_SESSION_ROLE} ]] && return 0
    cost="$(usage_session_cost_delta)"
    USAGE_SESSIONS_JSON="$(jq -c \
        --arg role "${USAGE_SESSION_ROLE}" \
        --arg attempt "${USAGE_SESSION_ATTEMPT}" \
        --arg model "${USAGE_MODEL}" \
        --arg cost_usd "${cost}" \
        --arg end_reason "${USAGE_SESSION_END_REASON}" \
        --argjson input "$((USAGE_INPUT_TOTAL - USAGE_SESSION_BASE_INPUT))" \
        --argjson output "$((USAGE_OUTPUT_TOTAL - USAGE_SESSION_BASE_OUTPUT))" \
        --argjson cache_read "$((USAGE_CACHE_READ_TOTAL - USAGE_SESSION_BASE_CACHE_READ))" \
        --argjson cache_write "$((USAGE_CACHE_WRITE_TOTAL - USAGE_SESSION_BASE_CACHE_WRITE))" \
        '. + [{role: $role, input: $input, output: $output,
               cache_read: $cache_read, cache_write: $cache_write}
              + (if ($attempt | length) > 0 then {attempt: ($attempt | tonumber)} else {} end)
              + (if ($model | length) > 0 then {model: $model} else {} end)
              + (if ($cost_usd | length) > 0 then {cost_usd: ($cost_usd | tonumber)} else {} end)
              + (if ($end_reason | length) > 0 then {end_reason: $end_reason} else {} end)]' \
        <<< "${USAGE_SESSIONS_JSON}")"
    USAGE_SESSION_ROLE=""
    USAGE_SESSION_ATTEMPT=""
}

#######################################
# usage_session_or_total: Session-scoped figure, falling back to the run total
#
# Description:
#   CI log summaries print one line per agent session, so they must report what
#   that session spent rather than the running total.
#
# Globals:
#   USAGE_SESSION_ROLE - Read to detect an open session
#
# Arguments:
#   $1 - Current run total
#   $2 - Session-start snapshot of the same counter
#
# Outputs:
#   Token count to stdout
#
# Returns:
#   0 on success
#
#######################################
function usage_session_or_total {
    local total="${1:-0}" base="${2:-0}"

    if [[ -n ${USAGE_SESSION_ROLE} ]]; then
        echo "$((total - base))"
        return 0
    fi
    echo "${total}"
}
