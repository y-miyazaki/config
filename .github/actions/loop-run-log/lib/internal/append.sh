#!/bin/bash
#######################################
# Description: Append JSONL entries to the loop run log and commit to base branch
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - Rewrites run log markdown with pruned JSONL entries plus one new entry
#
# Design Rules:
# - Prune entries older than 30 days on each append
# - tokens_total is measured usage sum or 0 when execute did not run
# - Budget aggregation reads cost_usd; a tokens_total that is not a number marks the usage as unreadable
# - Push races are resolved by re-appending onto the refreshed base branch, never by
#   opening a pull request: the log file is rewritten whole, so two open log PRs
#   always conflict, and a bot cannot satisfy the review the base branch requires
#######################################

#######################################
# Global variables
#######################################
RUN_LOG_HEADER='# Loop Run Log

Append one entry per run. Prune entries older than 30 days.

## Recent Runs

<!-- Loop appends below this line -->

'

#######################################
# append_build_entry: Build one run log JSON object
#
# Description:
#   Assembles the JSONL entry for a single loop run. tokens_total is measured usage
#   or zero when execute did not run.
#
# Globals:
#   None
#
# Arguments:
#   $1  - Attempt count (empty when execute did not run)
#   $2  - Duration in seconds
#   $3  - has_changes flag (true/false, empty when execute did not run)
#   $4  - Loop name (loop_name)
#   $5  - Outcome
#   $6  - Skip reason
#   $7  - Checker verdict (optional)
#   $8  - Workflow run id
#   $9  - Measured usage JSON (optional)
#   $10 - agent_result (optional)
#   $11 - failure_stage (optional)
#   $12 - failure_message (optional)
#   $13 - target_key (optional, appended when non-empty)
#   $14 - skip_detail (optional, appended last when non-empty)
#
# Outputs:
#   JSON object to stdout
#
# Returns:
#   0 on success
#
#######################################
function append_build_entry {
    local attempts="${1-}"
    local duration_s="${2:?duration_s required}"
    local has_changes="${3-}"
    local loop_name="${4:?loop_name required}"
    local outcome="${5:?outcome required}"
    local skip_reason="${6:?skip_reason required}"
    local verdict="${7:-}"
    local workflow_run="${8:?workflow_run required}"
    local usage_json="${9:-}"
    local agent_result="${10:-}"
    local failure_stage="${11:-}"
    local failure_message="${12:-}"
    local target_key="${13:-}"
    local skip_detail="${14:-}"
    local run_id resolved_tokens resolved_cost normalized_usage

    run_id="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
    # usage_json and attempts are agent job outputs: a value of the wrong type is not logged.
    [[ ${attempts} =~ ^[0-9]+$ ]] || attempts=""
    normalized_usage="$(append_normalize_usage "${usage_json}")"
    if [[ -n ${usage_json} && ${usage_json} != "null" && -z ${normalized_usage} ]]; then
        # Unverifiable: "unknown" makes the budget check fail closed instead of counting zero tokens.
        echo "::warning::loop-run-log: usage_json is not readable; today's token usage is recorded as unknown" >&2
        usage_json=""
        resolved_tokens='"unknown"'
    else
        usage_json="${normalized_usage}"
        resolved_tokens="$(append_resolve_tokens_total "${usage_json}")"
    fi
    resolved_cost="$(append_resolve_cost_usd "${usage_json}")"

    jq -nc \
        --arg run_id "${run_id}" \
        --arg loop_name "${loop_name}" \
        --argjson duration_s "${duration_s}" \
        --arg outcome "${outcome}" \
        --arg skip_reason "${skip_reason}" \
        --argjson tokens_total "${resolved_tokens}" \
        --arg workflow_run "${workflow_run}" \
        --arg attempts "${attempts}" \
        --arg has_changes "${has_changes}" \
        --arg verdict "${verdict}" \
        --arg usage_json "${usage_json}" \
        --arg agent_result "${agent_result}" \
        --arg failure_stage "${failure_stage}" \
        --arg failure_message "${failure_message}" \
        --arg cost_usd "${resolved_cost}" \
        --arg target_key "${target_key}" \
        --arg skip_detail "${skip_detail}" \
        '{
      run_id: $run_id,
      loop_name: $loop_name,
      duration_s: $duration_s,
      outcome: $outcome,
      skip_reason: $skip_reason,
      tokens_total: $tokens_total,
      workflow_run: $workflow_run
    }
    + (if ($cost_usd | length) > 0 then {cost_usd: ($cost_usd | tonumber)} else {} end)
    + (if ($attempts | length) > 0 then {attempts: ($attempts | tonumber)} else {} end)
    + (if ($has_changes | length) > 0 then {has_changes: ($has_changes == "true")} else {} end)
    + (if ($verdict | length) > 0 then {verdict: $verdict} else {} end)
    + ((try ($usage_json | fromjson) catch null) as $usage | if $usage != null then {usage: $usage} else {} end)
    + (if ($agent_result | length) > 0 then {agent_result: $agent_result} else {} end)
    + (if ($failure_stage | length) > 0 then {failure_stage: $failure_stage} else {} end)
    + (if ($failure_message | length) > 0 then {failure_message: $failure_message} else {} end)
    + (if ($target_key | length) > 0 then {target_key: $target_key} else {} end)
    + (if ($skip_detail | length) > 0 then {skip_detail: $skip_detail} else {} end)'
}

#######################################
# append_checkout_state_branch: Check out the state branch tip before the run log is appended
#
# Description:
#   The run log is committed on the current HEAD and pushed as HEAD:<base_branch>. After a pr_push
#   landing HEAD is the PR head, so without this switch an unreviewed PR head would be pushed to the
#   state branch (and the run log would be read from the wrong tree).
#
# Globals:
#   GITHUB_TOKEN - Exported from the token argument for git auth
#
# Arguments:
#   $1 - State branch name
#   $2 - GitHub token
#
# Outputs:
#   STDOUT: a workflow warning when the branch cannot be checked out
#
# Returns:
#   0 when the state branch tip is checked out, 1 otherwise
#
#######################################
function append_checkout_state_branch {
    local base_branch="${1:?base_branch required}"
    local token="${2:?token required}"

    if ! check_names_branch "${base_branch}"; then
        echo "::warning::loop-run-log: invalid state branch ${base_branch}; the run log entry is not written"
        return 1
    fi
    export GITHUB_TOKEN="${token}"
    git_auth_configure
    if git fetch origin "${base_branch}" > /dev/null 2>&1; then
        # Finalize leftovers in the tree must not drop the entry: retry once discarding them (last step of the job).
        if git checkout -q -B "${base_branch}" "origin/${base_branch}" 2> /dev/null \
            || git checkout -q -f -B "${base_branch}" "origin/${base_branch}"; then
            return 0
        fi
    fi
    echo "::warning::loop-run-log: could not check out ${base_branch}; the run log entry is not written"
    return 1
}

#######################################
# append_commit_and_push: Commit the run log entry and push to the base branch
#
# Description:
#   Commits the run log file when changed and pushes it to base_branch. A push that
#   loses a race against a concurrent run is retried after re-fetching base_branch,
#   restoring the run log from it, and appending the entry again, so a retry never
#   carries a stale whole-file rewrite into the push.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Base branch to push to
#   $2 - Run log file path
#   $3 - GitHub token
#   $4 - JSON entry, re-appended on the refreshed file when a push is retried
#
# Outputs:
#   Push progress on stdout; a workflow warning when every attempt fails
#
# Returns:
#   0 on success, when there are no changes, and when the entry is given up on
#
#######################################
function append_commit_and_push {
    local base_branch="${1:?base_branch required}"
    local run_log_file="${2:?run_log_file required}"
    local token="${3:?token required}"
    local entry_json="${4:?entry_json required}"
    local attempt push_error=""

    export GITHUB_TOKEN="${token}"
    git_auth_configure

    for attempt in 1 2 3; do
        if [[ -z "$(git status --porcelain "${run_log_file}")" ]]; then
            echo "No run log changes to commit."
            return 0
        fi

        git add "${run_log_file}"
        git commit -m "chore(loop): append run log [skip ci]"
        if push_error="$(git push origin "HEAD:${base_branch}" 2>&1)"; then
            echo "Run log pushed to ${base_branch} on attempt ${attempt}."
            return 0
        fi
        echo "Run log push attempt ${attempt} failed: ${push_error}"

        git fetch origin "${base_branch}"
        git reset --mixed "origin/${base_branch}"
        git checkout "origin/${base_branch}" -- "${run_log_file}" 2> /dev/null || rm -f "${run_log_file}"
        append_entry "${run_log_file}" "${entry_json}"
    done

    echo "::warning::Run log entry dropped after 3 push attempts: ${push_error}"
    return 0
}

#######################################
# append_compute_duration: Compute run duration from ISO start timestamp
#
# Globals:
#   None
#
# Arguments:
#   $1 - Run start timestamp (ISO 8601, empty returns 0)
#
# Outputs:
#   Elapsed seconds to stdout
#
# Returns:
#   0 on success
#
#######################################
function append_compute_duration {
    local run_started_at="${1:-}"
    local started_epoch now_epoch

    if [[ -z ${run_started_at} ]]; then
        echo "0"
        return 0
    fi
    started_epoch="$(date -d "${run_started_at}" +%s 2> /dev/null || echo "0")"
    now_epoch="$(date -u +%s)"
    if [[ ${started_epoch} -eq 0 ]]; then
        echo "0"
        return 0
    fi
    echo $((now_epoch - started_epoch))
}

#######################################
# append_entry: Prune old entries and append one JSONL line
#
# Description:
#   Reads existing JSONL lines, drops entries older than 30 days, and writes the
#   markdown header plus kept lines plus the new entry_json.
#
# Globals:
#   RUN_LOG_HEADER - Markdown header prepended on each rewrite
#
# Arguments:
#   $1 - Run log file path
#   $2 - JSON log entry to append
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function append_entry {
    local run_log_file="${1:?run_log_file required}"
    local entry_json="${2:?entry_json required}"
    local cutoff tmp_dir kept_lines

    cutoff="$(retention_cutoff_date)"
    tmp_dir="$(mktemp -d)"
    kept_lines="${tmp_dir}/kept.jsonl"

    : > "${kept_lines}"
    if [[ -f ${run_log_file} ]]; then
        while IFS= read -r line || [[ -n ${line} ]]; do
            [[ -z ${line} ]] && continue
            [[ ${line} != \{* ]] && continue
            log_date="$(jq -r '.run_id // ""' <<< "${line}" 2> /dev/null | cut -c1-10)"
            [[ -z ${log_date} ]] && continue
            [[ ${log_date} < ${cutoff} ]] && continue
            printf '%s\n' "${line}" >> "${kept_lines}"
        done < "${run_log_file}"
    fi

    mkdir -p "$(dirname "${run_log_file}")"
    {
        printf '%s' "${RUN_LOG_HEADER}"
        cat "${kept_lines}"
        printf '%s\n' "${entry_json}"
    } > "${run_log_file}"

    rm -rf "${tmp_dir}"
}

#######################################
# append_normalize_usage: Accept the measured usage JSON only when its figures are safe to sum
#
# Globals:
#   None
#
# Arguments:
#   $1 - Measured usage JSON (optional)
#
# Outputs:
#   The compact usage object, or nothing when it is not a single object whose token counts are
#   non-negative integers and whose cost is a non-negative number
#
# Returns:
#   0 always
#
#######################################
function append_normalize_usage {
    local usage_json="${1:-}"

    [[ -n ${usage_json} ]] || return 0
    jq -cs '
        def count: . == null or (type == "number" and . >= 0 and . == floor);
        if length == 1 and (.[0] | type == "object")
           and (.[0] | [.total_input_tokens, .input_tokens, .inputTokens,
                        .total_output_tokens, .output_tokens, .outputTokens] | all(count))
           and (.[0].cost_usd | . == null or (type == "number" and . >= 0))
        then .[0] else empty end
    ' <<< "${usage_json}" 2> /dev/null || true
}

#######################################
# append_resolve_cost_usd: Echo engine-reported cost or an empty string
#
# Description:
#   Only engines that report their own cost produce this field. Cursor reports
#   token counts with no cost, so its entries carry none and only the
#   daily run cap limits that engine.
#
# Globals:
#   None
#
# Arguments:
#   $1 - usage_json from loop-execute, may be empty
#
# Outputs:
#   Cost as a decimal string, or an empty string when unavailable
#
# Returns:
#   0 on success
#
#######################################
function append_resolve_cost_usd {
    local usage_json="${1:-}"

    if [[ -n ${usage_json} ]] && jq -e . > /dev/null 2>&1 <<< "${usage_json}"; then
        jq -r '(.cost_usd // empty) | tostring' <<< "${usage_json}"
        return 0
    fi
    printf ''
}

#######################################
# append_resolve_tokens_total: Sum measured usage tokens or return zero
#
# Globals:
#   None
#
# Arguments:
#   $1 - Measured usage JSON (optional)
#
# Outputs:
#   Token count to stdout
#
# Returns:
#   0 on success
#
#######################################
function append_resolve_tokens_total {
    local usage_json="${1:-}"

    if [[ -n ${usage_json} ]] && jq -e . > /dev/null 2>&1 <<< "${usage_json}"; then
        jq -r '
            ((.total_input_tokens // .input_tokens // .inputTokens // 0)
             + (.total_output_tokens // .output_tokens // .outputTokens // 0))
        ' <<< "${usage_json}"
        return 0
    fi
    printf '0'
}
