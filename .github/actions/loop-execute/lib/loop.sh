#!/bin/bash
#######################################
# Description: Run the bounded Agent→Verify loop for loop-execute
#
# Usage: bash lib/loop.sh
#
# Environment:
#   Required env vars are injected by action.yml (AGENT_*, PROMPT_*, WORKTREE_PATH, etc.)
#
# Output:
#   Writes verdict, attempts, has_changes, reason, open_rejections to GITHUB_OUTPUT
#
# Design Rules:
#   - Maker and checker run as separate agent sessions per attempt
#   - Path guards run before the LLM checker
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Load initialization library
# shellcheck source=./internal/_init.sh disable=SC1091
source "${SCRIPT_DIR}/internal/_init.sh"

#######################################
# Global variables
#######################################
ATTEMPT=0
VERDICT="REJECT"
REASON="No attempts completed"
HAS_CHANGES="false"
DENYLIST_BLOCKED="false"
OPEN_REJECTIONS_JSON='[]'
REJECT_FEEDBACK=""
FINALIZE_OUTCOME_OVERRIDE=""
MAKER_CAPPED="false"
MAKER_EXIT_NONZERO="false"
MAKER_TOKENS_SPENT=0

#######################################
# initialize_loop_state: Prepare status directory and prompt defaults
#
# Globals:
#   AGENT_REPORT_CHECK - Empty, paths, or commits (read; validated)
#   AGENT_UNCHANGED_VERDICT - Required APPROVE or REJECT (read; validated)
#   STATUS_DIR - Caller env directory for attempt artifacts (read)
#
# Arguments:
#   None
#
# Outputs:
#   Error annotation on stderr when AGENT_UNCHANGED_VERDICT or AGENT_REPORT_CHECK is invalid
#
# Returns:
#   0 on success; 1 when AGENT_UNCHANGED_VERDICT or AGENT_REPORT_CHECK is invalid
#
#######################################
function initialize_loop_state {
    mkdir -p "${STATUS_DIR}"
    common_check_agent_unchanged_verdict || return 1
    common_check_agent_report_check || return 1
    common_materialize_matrix_handoff_context
    common_load_default_prompts
    edit_paths_apply_platform_denylist_default
    usage_reset_totals
}

#######################################
# parse_outcome_override_from_agent_output: Detect Skill watch outcome from maker text
#
# Globals:
#   None
#
# Arguments:
#   $1 - Maker agent output text
#
# Outputs:
#   None
#
# Returns:
#   0 when finalize_outcome_override should be watch, 1 otherwise
#
#######################################
function parse_outcome_override_from_agent_output {
    local agent_out="$1"
    # Skill reports use either bold or plain Outcome lines, often as a list item.
    if grep -qiE '^[[:space:]]*(-[[:space:]]+)?\*\*Outcome:\*\*[[:space:]]*(watch|deferred|no actionable|escalat)' <<< "${agent_out}"; then
        return 0
    fi
    if grep -qiE '^[[:space:]]*(-[[:space:]]+)?Outcome:[[:space:]]*(watch|deferred|no actionable|escalat)' <<< "${agent_out}"; then
        return 0
    fi
    return 1
}

#######################################
# permission_denial_note: Describe denied tool calls found in maker output
#
# Globals:
#   None
#
# Arguments:
#   $1 - Path to the maker agent output file
#
# Outputs:
#   "; N tool call(s) denied by permission settings" on stdout, nothing when none
#
# Returns:
#   0 always
#
#######################################
function permission_denial_note {
    local output_file="${1:?output_file required}"
    local json count

    [[ -f ${output_file} ]] || return 0
    json="$(sed -n 's/^::warning::Agent permission_denials: //p' "${output_file}" | tail -1)"
    [[ -n ${json} ]] || return 0
    count="$(jq -r 'if type == "array" then length else 0 end' <<< "${json}" 2> /dev/null || echo 0)"
    if [[ ${count} =~ ^[0-9]+$ && ${count} -gt 0 ]]; then
        printf '; %s tool call(s) denied by permission settings' "${count}"
    fi
    return 0
}

#######################################
# promote_has_changes_after_attempt: Set HAS_CHANGES from this attempt only
#
# Description:
#   Attempt 1 must not treat an already-ahead PR branch as new work.
#   Attempt 2+ keeps branch-ahead promotion so checker retries work.
#
# Globals:
#   BASE_BRANCH - Integration branch name (read)
#   HAS_CHANGES - Product-change flag (write)
#   WORKTREE_PATH - Isolated git worktree (read)
#
# Arguments:
#   $1 - Attempt number (1-based)
#   $2 - HEAD SHA recorded before the maker
#   $3 - true when maker_commit_worktree_if_needed created a commit
#
# Outputs:
#   Warning when attempt 2+ promotes from branch-ahead files
#
# Returns:
#   0 on success
#
#######################################
function promote_has_changes_after_attempt {
    local attempt="$1"
    local pre_head="$2"
    local attempt_committed="$3"
    local post_head branch_ahead_files

    post_head="$(git -C "${WORKTREE_PATH}" rev-parse HEAD)"
    if [[ ${attempt_committed} == "true" || ${post_head} != "${pre_head}" ]]; then
        HAS_CHANGES="true"
        return 0
    fi
    if [[ ${attempt} -gt 1 ]]; then
        branch_ahead_files="$(paths_list_non_loop_branch_files "${WORKTREE_PATH}" "${BASE_BRANCH}")"
        if [[ -n ${branch_ahead_files} ]]; then
            HAS_CHANGES="true"
            echo "Worktree is clean; ${BASE_BRANCH}...HEAD still has product files — running checker"
        fi
    fi
    return 0
}

#######################################
# run_bounded_loop: Execute maker→checker attempts until APPROVE or max attempts
#
# Globals:
#   AGENT_COMMIT_MESSAGE - Commit message prefix for attempt commits (read)
#   AGENT_REPORT_CHECK - Caller report check mode; empty skips the fix-report checks (read)
#   AGENT_UNCHANGED_VERDICT - Verdict when the maker produces no changes (read)
#   ATTEMPT - Current attempt counter (read/write)
#   DENYLIST_BLOCKED - Whether the latest checked attempt hit the denylist (write)
#   HAS_CHANGES - Whether this run or HEAD vs base has product changes (read/write)
#   OPEN_REJECTIONS_JSON - Open rejection array JSON (read/write)
#   FINALIZE_OUTCOME_OVERRIDE - watch (skill) or error (maker exited non-zero with no tokens and no diff) when set (write)
#   MAKER_CAPPED - Whether the current attempt's maker hit its turn or spend cap (write; read by verifier_run)
#   MAKER_EXIT_NONZERO - Whether the current attempt's maker exited non-zero (write)
#   MAKER_TOKENS_SPENT - Tokens the current attempt's maker spent (write)
#   REASON - Verdict reason for current attempt (read/write)
#   REJECT_FEEDBACK - Checker feedback for retry prompt (read)
#   VERDICT - Loop verdict for current attempt (read/write)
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
function run_bounded_loop {
    local attempt_dir agent_prompt attempt_committed branch_ahead_files pre_head tokens_before commit_rc

    while [[ ${ATTEMPT} -lt ${AGENT_LOOP_MAX_ATTEMPTS} ]]; do
        ATTEMPT=$((ATTEMPT + 1))
        echo "::group::Loop attempt ${ATTEMPT}/${AGENT_LOOP_MAX_ATTEMPTS}"
        attempt_dir="${STATUS_DIR}/attempt-${ATTEMPT}"
        mkdir -p "${attempt_dir}"
        attempt_committed="false"
        MAKER_EXIT_NONZERO="false"
        rejections_sync_feedback

        synthesis_block=""
        if check_agent_report_requires_check "${AGENT_REPORT_CHECK:-}" \
            && { [[ ${HAS_CHANGES} == "true" ]] || [[ ${ATTEMPT} -gt 1 ]]; }; then
            local pre_branch_files
            pre_branch_files="$(paths_list_non_loop_branch_files "${WORKTREE_PATH}" "${BASE_BRANCH}")"
            if [[ -n ${pre_branch_files} ]]; then
                synthesis_block="$(maker_build_branch_diff_synthesis_block "${pre_branch_files}")"
            fi
        fi

        agent_prompt="$(maker_build_agent_prompt "${REJECT_FEEDBACK}" "${synthesis_block}")"
        printf '%s\n' "${agent_prompt}" > "${attempt_dir}/agent-prompt.txt"
        if [[ -n ${REJECT_FEEDBACK} ]]; then
            echo "::group::Checker feedback injected for attempt ${ATTEMPT}"
            printf '%s\n' "${REJECT_FEEDBACK}"
            echo "::endgroup::"
        fi

        PROMPT="${agent_prompt}"
        EFFORT="${AGENT_MAKER_EFFORT:-}"
        MAX_BUDGET_USD="${AGENT_MAKER_MAX_BUDGET_USD:-}"
        MAX_TURNS="${AGENT_MAKER_MAX_TURNS}"
        MODEL="${AGENT_MAKER_MODEL}"
        USAGE_ROLE="maker"
        WORKING_DIRECTORY="${WORKTREE_PATH}"
        export PROMPT EFFORT MAX_BUDGET_USD MAX_TURNS MODEL USAGE_ROLE WORKING_DIRECTORY

        echo "Running maker agent (fresh session)..."
        pre_head="$(git -C "${WORKTREE_PATH}" rev-parse HEAD)"
        tokens_before="$(usage_tokens_total)"
        if ! agent_run_capture "${attempt_dir}/agent-output.txt" "true"; then
            echo "::warning::Maker agent exited non-zero on attempt ${ATTEMPT}"
            MAKER_EXIT_NONZERO="true"
        fi
        MAKER_CAPPED="false"
        ! usage_session_capped || MAKER_CAPPED="true"
        MAKER_TOKENS_SPENT=$(($(usage_tokens_total) - tokens_before))

        if ! maker_harvest_workspace_into_worktree; then
            echo "::error::Failed to harvest maker edits from GITHUB_WORKSPACE into worktree"
            VERDICT="REJECT"
            REASON="Failed to harvest maker edits from GITHUB_WORKSPACE into worktree"
            echo "Verdict: ${VERDICT} — ${REASON}"
            echo "::endgroup::"
            continue
        fi

        commit_rc=0
        maker_commit_worktree_if_needed "${AGENT_COMMIT_MESSAGE} (attempt ${ATTEMPT})" || commit_rc=$?
        if [[ ${commit_rc} -gt 1 ]]; then
            # The edits are not in the branch, so the checker would review an older diff.
            echo "::error::Failed to commit maker edits in the worktree"
            VERDICT="REJECT"
            REASON="Failed to commit maker edits in the worktree"
            echo "Verdict: ${VERDICT} — ${REASON}"
            echo "::endgroup::"
            continue
        fi
        if [[ ${commit_rc} -eq 0 ]]; then
            HAS_CHANGES="true"
            attempt_committed="true"
        elif [[ ${ATTEMPT} -gt 1 && -n ${REJECT_FEEDBACK} ]]; then
            local branch_changed_files branch_violations
            branch_changed_files="$(paths_list_non_loop_branch_files "${WORKTREE_PATH}" "${BASE_BRANCH}")"
            branch_violations="$(edit_paths_collect_denylist_violations "${branch_changed_files}")"
            if [[ -z ${branch_violations} ]]; then
                branch_violations="$(edit_paths_collect_allowlist_violations "${branch_changed_files}")"
            fi
            if [[ -n ${branch_violations} ]]; then
                echo "::error::Attempt ${ATTEMPT} produced no file changes while open rejections remain"
                rejections_record_structured "${attempt_dir}" "${ATTEMPT}" "" \
                    "Maker produced no file changes on retry" \
                    "Edit the files listed in prior open rejections and commit the fixes" \
                    "No file changes produced on retry; open rejections were not addressed"
                VERDICT="REJECT"
                REASON="No file changes produced on retry; open rejections were not addressed"
                echo "Verdict: ${VERDICT} — ${REASON}"
                echo "::endgroup::"
                continue
            fi
            echo "::warning::Attempt ${ATTEMPT} produced no new commit; branch diff passes path guards — running checker"
        elif [[ ${ATTEMPT} -gt 1 ]]; then
            echo "::warning::Attempt ${ATTEMPT} produced no file changes; checker will review the same diff as the previous attempt"
        fi

        promote_has_changes_after_attempt "${ATTEMPT}" "${pre_head}" "${attempt_committed}"

        if [[ ${HAS_CHANGES} != "true" ]]; then
            if [[ ${MAKER_CAPPED} == "true" ]]; then
                # An unfinished session proves nothing: neither "no changes needed" nor watch
                VERDICT="REJECT"
                REASON="Maker stopped at its cap (${USAGE_SESSION_END_REASON}) with no file changes"
            elif [[ -f ${attempt_dir}/agent-output.txt ]] \
                && parse_outcome_override_from_agent_output "$(cat "${attempt_dir}/agent-output.txt")"; then
                FINALIZE_OUTCOME_OVERRIDE="watch"
                REASON="Skill classified as watch with no file changes"
            else
                VERDICT="${AGENT_UNCHANGED_VERDICT}"
                REASON="No file changes produced$(permission_denial_note "${attempt_dir}/agent-output.txt")"
                if [[ ${MAKER_EXIT_NONZERO} == "true" && ${MAKER_TOKENS_SPENT} -le 0 ]] \
                    && usage_is_measured "${AGENT_ENGINE:-}"; then
                    # A maker that failed before spending any tokens (engine or credential
                    # failure) is a bug, not wasted work: error is not counted toward the
                    # circuit breaker. A non-zero exit after spending tokens (turn limit,
                    # timeout) is wasted cost and stays rejected, and so does any exit on
                    # an engine whose usage is not measured (the zero would mean "unknown")
                    FINALIZE_OUTCOME_OVERRIDE="error"
                    REASON="${REASON}; maker agent exited non-zero without spending tokens"
                fi
            fi
            echo "No changes; verdict=${VERDICT} finalize_outcome_override=${FINALIZE_OUTCOME_OVERRIDE:-none}."
            echo "::endgroup::"
            break
        fi

        echo "::endgroup::"

        echo "::group::Checker attempt ${ATTEMPT}/${AGENT_LOOP_MAX_ATTEMPTS}"
        echo "Running checker (fresh session)..."
        verifier_run "${attempt_dir}" "${ATTEMPT}" "${attempt_committed}"
        VERDICT="$(cat "${attempt_dir}/verdict")"
        REASON="$(cat "${attempt_dir}/reason")"
        if [[ -f ${attempt_dir}/denylist_blocked ]]; then
            DENYLIST_BLOCKED="true"
        else
            DENYLIST_BLOCKED="false"
        fi
        if [[ ${DENYLIST_BLOCKED} == "true" ]]; then
            # The denylisted files stay in the worktree, so a retry would run the
            # maker on top of them (for example a planted .mcp.json). Stop here.
            echo "Verdict: ${VERDICT} — ${REASON}"
            echo "::endgroup::"
            break
        fi
        if [[ -f ${attempt_dir}/checker_tampered || -f ${attempt_dir}/checker_capped ]]; then
            # Tampered: the checker changed the tree; no later attempt may build on it or approve it.
            # Capped: there is no review to act on, so another maker session would only spend more.
            echo "Verdict: ${VERDICT} — ${REASON}"
            echo "::endgroup::"
            break
        fi
        echo "Verdict: ${VERDICT} — ${REASON}"
        if [[ ${VERDICT} == "REJECT" && -f ${attempt_dir}/reject-files ]]; then
            echo "Reject files: $(tr '\n' ',' < "${attempt_dir}/reject-files" | sed 's/,$//')"
            echo "Reject fix: $(tr '\n' ' ' < "${attempt_dir}/reject-fix")"
        fi
        echo "::endgroup::"

        if [[ ${VERDICT} == "APPROVE" ]]; then
            OPEN_REJECTIONS_JSON='[]'
            break
        fi
    done

    if [[ ${VERDICT} == "APPROVE" ]]; then
        OPEN_REJECTIONS_JSON='[]'
    fi
    # The note points at this run's branch, which finalize deletes on REJECT
    rejections_resolve_open "${REJECTIONS_ISSUE_MAKER_CAPPED}"
}

#######################################
# usage_is_measured: Return 0 when token usage is recorded for the engine
#
# Description:
#   Only the claude and cursor wrappers fill the USAGE_* counters; for copilot and
#   codex a token delta of 0 means "unknown", not "nothing spent".
#
# Globals:
#   None
#
# Arguments:
#   $1 - Engine name
#
# Outputs:
#   None
#
# Returns:
#   0 for claude and cursor, 1 otherwise
#
#######################################
function usage_is_measured {
    [[ $1 == "claude" || $1 == "cursor" ]]
}

#######################################
# usage_tokens_total: Run-wide token total recorded so far
#
# Globals:
#   USAGE_CACHE_READ_TOTAL - Cache read tokens (read; 0 when unset)
#   USAGE_CACHE_WRITE_TOTAL - Cache write tokens (read; 0 when unset)
#   USAGE_INPUT_TOTAL - Input tokens (read; 0 when unset)
#   USAGE_OUTPUT_TOTAL - Output tokens (read; 0 when unset)
#
# Arguments:
#   None
#
# Outputs:
#   Token total to stdout
#
# Returns:
#   0 always
#
#######################################
function usage_tokens_total {
    echo $((${USAGE_INPUT_TOTAL:-0} + ${USAGE_OUTPUT_TOTAL:-0} + ${USAGE_CACHE_READ_TOTAL:-0} + ${USAGE_CACHE_WRITE_TOTAL:-0}))
}

#######################################
# write_loop_outputs: Write step outputs to GITHUB_OUTPUT
#
# Globals:
#   ATTEMPT - Final attempt count (read)
#   DENYLIST_BLOCKED - Whether the final attempt's diff hit the denylist (read)
#   GITHUB_OUTPUT - GitHub Actions output file path (read)
#   HAS_CHANGES - Whether this run or HEAD vs base has product changes (read)
#   OPEN_REJECTIONS_JSON - Open rejection array JSON (read)
#   FINALIZE_OUTCOME_OVERRIDE - Skill watch override when set (read)
#   REASON - Final verdict reason (read)
#   VERDICT - Final loop verdict (read)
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
function write_loop_outputs {
    local delim usage_json
    usage_json="$(usage_build_json)"
    {
        echo "verdict=${VERDICT}"
        echo "attempts=${ATTEMPT}"
        echo "denylist_blocked=${DENYLIST_BLOCKED}"
        echo "has_changes=${HAS_CHANGES}"
        delim="REASON_$(openssl rand -hex 8)"
        echo "reason<<${delim}"
        echo "${REASON}"
        echo "${delim}"
        delim="OPEN_REJECTIONS_$(openssl rand -hex 8)"
        echo "open_rejections<<${delim}"
        echo "${OPEN_REJECTIONS_JSON}"
        echo "${delim}"
        if [[ -n ${usage_json} ]]; then
            delim="USAGE_JSON_$(openssl rand -hex 8)"
            echo "usage_json<<${delim}"
            echo "${usage_json}"
            echo "${delim}"
        else
            echo "usage_json="
        fi
        echo "finalize_outcome_override=${FINALIZE_OUTCOME_OVERRIDE}"
    } >> "${GITHUB_OUTPUT}"
    echo "Final: verdict=${VERDICT} attempts=${ATTEMPT} has_changes=${HAS_CHANGES}"
    if [[ ${VERDICT} == "REJECT" && "$(jq 'length' <<< "${OPEN_REJECTIONS_JSON}")" -gt 0 ]]; then
        echo "::group::Open rejection history"
        rejections_format_open_for_prompt
        echo "::endgroup::"
    fi
}

#######################################
# main: Entry point for bounded loop execution
#
# Globals:
#   AGENT_LOOP_MAX_ATTEMPTS - Maximum maker attempts (read)
#   AGENT_TOKEN - Authentication token for the selected engine (read)
#   AGENT_ENGINE - Agent engine name (read)
#   GITHUB_OUTPUT - GitHub Actions output file path (read)
#   PROMPT_TEXT - Base maker prompt (read)
#   STATUS_DIR - Status directory for attempt artifacts (read)
#   WORKTREE_PATH - Isolated git worktree path (read)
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
function main {
    : "${STATUS_DIR:?}"
    : "${WORKTREE_PATH:?}"
    : "${GITHUB_OUTPUT:?}"
    : "${AGENT_LOOP_MAX_ATTEMPTS:?}"
    : "${PROMPT_TEXT:?}"
    : "${AGENT_ENGINE:?}"
    : "${AGENT_TOKEN:?}"
    initialize_loop_state
    run_bounded_loop
    write_loop_outputs
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
