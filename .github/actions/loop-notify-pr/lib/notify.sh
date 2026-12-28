#!/bin/bash
#######################################
# Description:
#   Post or update a loop-notify-pr marker comment on a pull request or an Issue.
#   Environment variables mirror loop-notify-pr composite action inputs.
#
# Usage:
#   LOOP_NAME=ci-sweeper OUTCOME=pr_created PR_NUMBER=42 GITHUB_TOKEN=... bash lib/notify.sh
#
# Design Rules:
#   - One marker comment per PR or Issue per loop name (idempotent upsert)
#   - A PR target (to.pr_number) gets a comment for every outcome. An entity target (the Issue or PR that started
#     the run) gets one only when nothing was delivered (outcome_is_delivered); otherwise the delivered comment,
#     review or PR is the signal. An earlier marker comment is always brought up to date
#   - Notification failures must not fail the caller job (warnings only)
#   - No full diff or raw logs in comment body
#
# Output:
#   Writes comment_id and comment_url to GITHUB_OUTPUT
#
# Dependencies:
#   - bash, gh, jq
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# Global variables
#######################################
AGENT_ENGINE="${AGENT_ENGINE:-}"
AGENT_LOOP_MAX_ATTEMPTS="${AGENT_LOOP_MAX_ATTEMPTS:-}"
ATTEMPTS="${ATTEMPTS:-}"
COMMIT_SHA="${COMMIT_SHA:-}"
FIX_PR_NUMBER="${FIX_PR_NUMBER:-}"
FIX_PR_URL="${FIX_PR_URL:-}"
GITHUB_OUTPUT="${GITHUB_OUTPUT:-}"
GITHUB_SERVER_URL="${GITHUB_SERVER_URL:-https://github.com}"
LOOP_NAME="${LOOP_NAME:-}"
LOOP_RUN_ID="${LOOP_RUN_ID:-}"
NOTIFY_CONTEXT_JSON="${NOTIFY_CONTEXT_JSON:-"{}"}"
OUTCOME="${OUTCOME:-}"
PR_AUTO_MERGE="${PR_AUTO_MERGE:-false}"
PR_NUMBER="${PR_NUMBER:-}"
REJECT_REASON="${REJECT_REASON:-}"
REPOSITORY="${REPOSITORY:-}"
TARGET_JSON="${TARGET_JSON:-"{}"}"
USAGE_JSON="${USAGE_JSON:-}"
GITHUB_TOKEN="${GITHUB_TOKEN:-}"
VERDICT="${VERDICT:-}"
TRIGGER_COMMENT_ID="${TRIGGER_COMMENT_ID:-}"
GITHUB_EVENT_NAME="${GITHUB_EVENT_NAME:-}"

#######################################
# Shared loop meta block and footer (lib/loop/loop_meta.sh; usage labels from created_by.sh)
#######################################
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./internal/_init.sh disable=SC1091
source "${SCRIPT_DIR}/internal/_init.sh"

#######################################
# build_comment_body: Render marker comment markdown
#
# Globals:
#   ATTEMPTS - Attempt count for display
#   COMMIT_SHA - Pushed commit SHA when present
#   AGENT_ENGINE - AI engine slug for Created By footer
#   FIX_PR_NUMBER - Bot fix PR number when present
#   FIX_PR_URL - Bot fix PR URL when present
#   GITHUB_SERVER_URL - GitHub server URL prefix
#   LOOP_NAME - Loop name for marker scoping
#   LOOP_RUN_ID - Current workflow run id
#   AGENT_LOOP_MAX_ATTEMPTS - Maximum attempts for display
#   NOTIFY_CONTEXT_JSON - Machine context from loop-execute
#   OUTCOME - Finalize outcome enum
#   PR_AUTO_MERGE - Whether the bot fix PR auto-merges (gates the L3 next-step text)
#   REJECT_REASON - Checker rejection reason
#   REPOSITORY - owner/repo used to build workflow/commit URLs
#   TARGET_JSON - Target descriptor JSON
#   USAGE_JSON - Measured usage JSON for Created By footer
#   VERDICT - Checker verdict when present
#
# Arguments:
#   $1 - Actor login
#
# Outputs:
#   Comment body to stdout
#
# Returns:
#   0 on success
#
#######################################
function build_comment_body {
    local actor="$1"
    local marker branch to_branch workflow_name workflow_run_id workflow_url
    local loop_run_url commit_url short_sha commit_display branch_display fix_context agent_summary
    local agent_report_overview agent_report_summary has_agent_narrative
    local changed_files diff_stat fix_summary reject_display reason_display
    local bot_fix_pr next_step show_fix_context

    marker="<!-- loop-notify-pr:v1:${LOOP_NAME} -->"

    if [[ -n ${TARGET_JSON} ]] && jq -e . <<< "${TARGET_JSON}" > /dev/null 2>&1; then
        branch=$(jq -r '.to.branch // "-"' <<< "${TARGET_JSON}")
        to_branch="${branch}"
        workflow_name=$(jq -r '.workflow_name // "workflow"' <<< "${TARGET_JSON}")
        workflow_run_id=$(jq -r '.workflow_run_id // empty' <<< "${TARGET_JSON}")
    else
        to_branch="-"
        workflow_name="workflow"
        workflow_run_id=""
    fi

    if [[ -n ${workflow_run_id} ]]; then
        workflow_url="${GITHUB_SERVER_URL}/${REPOSITORY}/actions/runs/${workflow_run_id}"
    else
        workflow_url=""
    fi

    loop_run_url="${GITHUB_SERVER_URL}/${REPOSITORY}/actions/runs/${LOOP_RUN_ID}"

    if [[ -n ${COMMIT_SHA} ]]; then
        short_sha="${COMMIT_SHA:0:7}"
        commit_url="${GITHUB_SERVER_URL}/${REPOSITORY}/commit/${COMMIT_SHA}"
    else
        short_sha="-"
        commit_url="#"
    fi
    if [[ ${short_sha} == "-" ]]; then
        commit_display="—"
    else
        commit_display="[\`${short_sha}\`](${commit_url})"
    fi

    if [[ -n ${to_branch} && ${to_branch} != "-" && -n ${GITHUB_SERVER_URL} && -n ${REPOSITORY} ]]; then
        branch_display="[${to_branch}](${GITHUB_SERVER_URL}/${REPOSITORY}/tree/${to_branch})"
    else
        branch_display="\`${to_branch}\`"
    fi

    if [[ -n ${NOTIFY_CONTEXT_JSON} ]] && jq -e . <<< "${NOTIFY_CONTEXT_JSON}" > /dev/null 2>&1; then
        fix_summary=$(jq -r '.fix_summary // ""' <<< "${NOTIFY_CONTEXT_JSON}")
        diff_stat=$(jq -r '.diff_stat // ""' <<< "${NOTIFY_CONTEXT_JSON}")
        agent_report_overview=$(jq -r '.agent_report_overview // ""' <<< "${NOTIFY_CONTEXT_JSON}")
        agent_report_summary=$(jq -r '.agent_report_summary // ""' <<< "${NOTIFY_CONTEXT_JSON}")
        agent_summary=$(jq -r '.agent_summary // ""' <<< "${NOTIFY_CONTEXT_JSON}")
        changed_files=$(jq -r '.changed_files[]? // empty' <<< "${NOTIFY_CONTEXT_JSON}" | paste -sd, - || true)
    else
        agent_report_overview=""
        agent_report_summary=""
        fix_summary=""
        diff_stat=""
        agent_summary=""
        changed_files=""
    fi

    agent_report_overview="$(text_truncate "$(redact_sensitive_text "${agent_report_overview}")" 2000)"
    agent_report_summary="$(text_truncate "$(redact_sensitive_text "${agent_report_summary}")" 4000)"
    fix_summary="$(text_truncate "$(redact_sensitive_text "${fix_summary}")" 2000)"
    agent_summary="$(text_truncate "$(redact_sensitive_text "${agent_summary}")" 2000)"
    reject_display="$(text_truncate "$(redact_sensitive_text "${REJECT_REASON}")" 2000)"
    # Keep Reason on one table row (newlines / pipes break markdown tables).
    reject_display="${reject_display//$'\n'/ }"
    reject_display="${reject_display//|/\\|}"
    if [[ -n ${reject_display} ]]; then
        reason_display="${reject_display}"
    else
        reason_display="—"
    fi

    has_agent_narrative=false
    if [[ -n ${agent_report_overview}${agent_report_summary} ]]; then
        has_agent_narrative=true
    fi

    show_fix_context=false
    fix_context=""
    if [[ ${has_agent_narrative} != true ]]; then
        if [[ -n ${changed_files} || -n ${diff_stat} ]]; then
            fix_context="**${fix_summary}**"
            if [[ -n ${changed_files} ]]; then
                fix_context="${fix_context}"$'\n\n'"Changed files: \`${changed_files}\`"
            fi
            if [[ -n ${diff_stat} ]]; then
                fix_context="${fix_context}"$'\n\n'"\`${diff_stat}\`"
            fi
            show_fix_context=true
        elif [[ ${OUTCOME} == "watch" ]]; then
            fix_context="No file changes; classified as **watch**."
            show_fix_context=true
        fi
    fi

    bot_fix_pr=""
    if [[ -n ${FIX_PR_NUMBER} && -n ${FIX_PR_URL} ]]; then
        bot_fix_pr="[#${FIX_PR_NUMBER}](${FIX_PR_URL})"
    fi

    next_step=""
    if is_entity_target; then
        if ! outcome_is_delivered "${OUTCOME}"; then
            next_step='**Next step:** This run delivered nothing. Open the run in Meta for the details; to retry, repeat the action that started it or start workflow_dispatch.'
        fi
    elif [[ $(outcome_normalize "${OUTCOME}") == "pr_created" && -n ${FIX_PR_URL} ]]; then
        if [[ ${PR_AUTO_MERGE} == "true" ]]; then
            next_step="**Next step (L3):** Bot fix PR will auto-merge when checks pass. Wait for CI on this PR after merge."
        else
            next_step="**Next step (L2):** Merge or close the bot fix PR above, then re-run CI on this PR."
        fi
    fi

    cat << EOF
${marker}
## Loop notification: ${LOOP_NAME}
EOF

    if [[ -n ${agent_report_overview} ]]; then
        cat << EOF

### Overview

${agent_report_overview}
EOF
    fi

    cat << EOF

| Field | Value |
| ----- | ----- |
| Reason | ${reason_display} |
EOF
    if [[ -n ${bot_fix_pr} ]]; then
        printf '| Bot fix PR | %s |\n' "${bot_fix_pr}"
    fi
    if [[ -n ${workflow_run_id} ]]; then
        printf '| Failed run | [%s #%s](%s) |\n' "${workflow_name}" "${workflow_run_id}" "${workflow_url}"
    fi

    if [[ -n ${agent_report_summary} ]]; then
        cat << EOF

### Summary

${agent_report_summary}
EOF
    fi

    if [[ ${has_agent_narrative} == true ]]; then
        if [[ -n ${changed_files} || -n ${diff_stat} ]]; then
            cat << EOF

### Changes
EOF
            if [[ -n ${changed_files} ]]; then
                # shellcheck disable=SC2016
                printf '\nChanged files: `%s`\n' "${changed_files}"
            fi
            if [[ -n ${diff_stat} ]]; then
                # shellcheck disable=SC2016
                printf '\n`%s`\n' "${diff_stat}"
            fi
        elif [[ ${OUTCOME} == "watch" ]]; then
            cat << EOF

### Fix context

No file changes; classified as **watch**.
EOF
        fi
    elif [[ ${show_fix_context} == true ]]; then
        cat << EOF

### Fix context

${fix_context}
EOF
    fi

    if [[ -n ${next_step} ]]; then
        cat << EOF

${next_step}
EOF
    fi

    if [[ -n ${agent_summary} && -z ${agent_report_summary} ]]; then
        cat << EOF

### Agent summary (appendix)

${agent_summary}
EOF
    fi

    # Same Meta block and footer as every other loop surface (footer is part of the block)
    loop_meta_reset
    loop_meta_row "Actor" "\`${actor}\`"
    loop_meta_row "Branch" "${branch_display}"
    loop_meta_row "Commit" "${commit_display}"
    loop_meta_row "Attempt" "${ATTEMPTS:-—}/${AGENT_LOOP_MAX_ATTEMPTS:-—}"
    printf '\n%s\n' "$(loop_meta_build_block "${OUTCOME}" "${VERDICT}" "" "${AGENT_ENGINE}" "${USAGE_JSON}" "${loop_run_url}")"
}

#######################################
# check_required_inputs: Validate required loop-notify-pr environment
#
# Globals:
#   GITHUB_OUTPUT - GitHub Actions output file path
#   LOOP_NAME - Loop name for marker scoping
#   OUTCOME - Finalize outcome enum
#   PR_NUMBER - Target pull request number
#   REPOSITORY - Repository owner/name
#   GITHUB_TOKEN - GitHub token with pull-requests: write
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   Exits 1 when required input is missing
#
#######################################
function check_required_inputs {
    : "${GITHUB_OUTPUT:?}"
    : "${LOOP_NAME:?}"
    : "${OUTCOME:?}"
    : "${PR_NUMBER:?}"
    : "${REPOSITORY:?}"
    : "${GITHUB_TOKEN:?}"
}

#######################################
# find_existing_comment: Find comment id by loop marker
#
# Globals:
#   PR_NUMBER - Target pull request or Issue number
#   REPOSITORY - Repository owner/name
#   TARGET_JSON - Target descriptor JSON (read by target_noun)
#
# Arguments:
#   $1 - Marker substring
#   $2 - Comment field to print (default id)
#
# Outputs:
#   The field of the own marker comment to stdout, or empty
#
# Returns:
#   0 on success
#
#######################################
function find_existing_comment {
    local marker="$1"
    local field="${2:-id}"
    # Only a comment this token wrote and that starts with the marker: a quote of the marker is not ours.
    gh "$(target_noun)" view "${PR_NUMBER}" \
        --repo "${REPOSITORY}" \
        --json comments \
        --jq ".comments[] | select(.viewerDidAuthor and (.body | startswith(\"${marker}\"))) | .${field}" \
        2> /dev/null | head -1 || true
}

#######################################
# is_entity_target: Return whether the target is the Issue or PR that started the run
#
# Globals:
#   TARGET_JSON - Target descriptor JSON
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   0 for an entity target; 1 for a PR target (to.pr_number) or an unreadable descriptor
#
#######################################
function is_entity_target {
    jq -e '(.to.pr_number // null) == null and (.entity.kind // "") != ""' <<< "${TARGET_JSON}" > /dev/null 2>&1
}

#######################################
# post_trigger_done_reply: Reply on the triggering comment thread when present
#
# Globals:
#   COMMIT_SHA - Pushed commit SHA when present
#   AGENT_ENGINE - AI engine slug for Created By footer
#   GITHUB_SERVER_URL - GitHub server URL prefix
#   LOOP_RUN_ID - Current workflow run id
#   NOTIFY_CONTEXT_JSON - Machine context from loop-execute
#   OUTCOME - Finalize outcome enum
#   REJECT_REASON - Checker rejection reason
#   REPOSITORY - Repository owner/name
#   TRIGGER_COMMENT_ID - Triggering comment id
#   USAGE_JSON - Measured usage JSON for Created By footer
#   VERDICT - Checker verdict when present
#
# Arguments:
#   None
#
# Outputs:
#   Warning/notice annotations via trigger_thread_reply_comment
#
# Returns:
#   0 always
#
#######################################
function post_trigger_done_reply {
    local commit_url loop_run_url summary body overview changed_files diff_stat

    if [[ -z ${TRIGGER_COMMENT_ID:-} ]]; then
        return 0
    fi

    if [[ -n ${COMMIT_SHA} ]]; then
        commit_url="${GITHUB_SERVER_URL}/${REPOSITORY}/commit/${COMMIT_SHA}"
    else
        commit_url=""
    fi
    loop_run_url="${GITHUB_SERVER_URL}/${REPOSITORY}/actions/runs/${LOOP_RUN_ID}"

    overview=""
    changed_files=""
    diff_stat=""
    if [[ -n ${NOTIFY_CONTEXT_JSON} ]] && jq -e . <<< "${NOTIFY_CONTEXT_JSON}" > /dev/null 2>&1; then
        overview=$(jq -r '.agent_report_overview // empty' <<< "${NOTIFY_CONTEXT_JSON}")
        changed_files=$(jq -r '.changed_files[]? // empty' <<< "${NOTIFY_CONTEXT_JSON}" | paste -sd, - || true)
        diff_stat=$(jq -r '.diff_stat // ""' <<< "${NOTIFY_CONTEXT_JSON}")
    fi
    # The overview is collapsed behind <details> in the reply, so it can carry
    # more than the old inline budget. Cut on a sentence boundary: the previous
    # hard 500-char slice ended replies mid-word.
    overview="$(truncate_text_at_boundary "$(redact_sensitive_text "${overview}")" 1200)"
    summary="${overview}"

    body="$(trigger_thread_build_done_reply_body "${OUTCOME}" "${VERDICT}" "$(redact_sensitive_text "${REJECT_REASON}")" "${COMMIT_SHA}" "${commit_url}" "${loop_run_url}" "${summary}" "$(redact_sensitive_text "${changed_files}")" "$(redact_sensitive_text "${diff_stat}")" "${AGENT_ENGINE}" "${USAGE_JSON}")"

    trigger_thread_reply_comment "${body}"
}

#######################################
# resolve_actor: Resolve bot login for comment Actor field
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Actor login to stdout (fallback: github-actions)
#
# Returns:
#   0 on success
#
#######################################
function resolve_actor {
    local login
    # Do not use `|| echo` inside the same command substitution: on API failure
    # gh may write error JSON to stdout, and the fallback would concatenate.
    if login="$(gh api user --jq '.login' 2> /dev/null)" \
        && [[ -n ${login} && ${login} != "null" ]]; then
        printf '%s' "${login}"
        return 0
    fi
    printf '%s' "github-actions"
}

#######################################
# target_noun: Print the gh command noun of the target
#
# Globals:
#   TARGET_JSON - Target descriptor JSON
#
# Arguments:
#   None
#
# Outputs:
#   issue or pr on stdout
#
# Returns:
#   0 on success
#
#######################################
function target_noun {
    if is_entity_target && [[ $(jq -r '.entity.kind' <<< "${TARGET_JSON}") == "issue" ]]; then
        printf 'issue'
    else
        printf 'pr'
    fi
}

#######################################
# truncate_text_at_boundary: Truncate prose without cutting mid-word
#
# Globals:
#   None
#
# Arguments:
#   $1 - Input text
#   $2 - Maximum length
#
# Outputs:
#   Text truncated at the last sentence end (falling back to the last word
#   boundary) within the limit, with an ellipsis appended, on stdout
#
# Returns:
#   0 on success
#
# Usage:
#   overview="$(truncate_text_at_boundary "${overview}" 1200)"
#
#######################################
function truncate_text_at_boundary {
    local text="$1"
    local max="$2"
    local head cut

    if [[ ${#text} -le ${max} ]]; then
        printf '%s' "${text}"
        return 0
    fi

    head="${text:0:max}"

    # Prefer the last sentence end so the reader never lands mid-clause. -z: the text may
    # hold several lines, and only the last one is cut.
    cut="$(sed -zE 's/^(.*([.!?。！？]))[^.!?。！？]*$/\1/' <<< "${head}")"
    if [[ ${cut} == "${head}" || -z ${cut} ]]; then
        # No sentence end in range: fall back to the last word boundary.
        cut="${head% *}"
    fi
    if [[ -z ${cut} ]]; then
        cut="${head}"
    fi

    printf '%s …' "${cut}"
}

#######################################
# upsert_comment: Create or update the marker comment
#
# Globals:
#   GITHUB_OUTPUT - GitHub Actions output file path
#   PR_NUMBER - Target pull request number
#   REPOSITORY - Repository owner/name
#
# Arguments:
#   $1 - Comment body file path
#   $2 - Marker substring
#
# Outputs:
#   None
#
# Returns:
#   0 on success, 1 on failure
#
#######################################
function upsert_comment {
    local body_file="$1"
    local marker="$2"
    local comment_id comment_url payload update_err

    comment_id="$(find_existing_comment "${marker}")"

    if [[ -n ${comment_id} ]]; then
        update_err="$(mktemp)"
        # Pass multiline body via JSON stdin (avoid -f body= form encoding issues).
        # shellcheck disable=SC2016
        payload="$(jq -nc \
            --arg commentId "${comment_id}" \
            --rawfile body "${body_file}" \
            --arg query 'mutation UpdateComment($commentId: ID!, $body: String!) {
              updateIssueComment(input: {id: $commentId, body: $body}) {
                issueComment { id url }
              }
            }' \
            '{query: $query, variables: {commentId: $commentId, body: $body}}')"
        if comment_url="$(printf '%s' "${payload}" | gh api graphql --input - \
            --jq '.data.updateIssueComment.issueComment.url' 2> "${update_err}")" \
            && [[ -n ${comment_url} ]]; then
            rm -f "${update_err}"
            echo "comment_id=${comment_id}" >> "${GITHUB_OUTPUT}"
            echo "comment_url=${comment_url}" >> "${GITHUB_OUTPUT}"
            return 0
        fi
        echo "::warning::Failed to update existing loop-notify-pr comment; creating a new comment"
        rm -f "${update_err}"
    fi

    if ! gh "$(target_noun)" comment "${PR_NUMBER}" \
        --repo "${REPOSITORY}" \
        --body-file "${body_file}" > /dev/null; then
        return 1
    fi

    comment_id="$(find_existing_comment "${marker}")"
    comment_url="$(find_existing_comment "${marker}" url)"
    echo "comment_id=${comment_id}" >> "${GITHUB_OUTPUT}"
    echo "comment_url=${comment_url}" >> "${GITHUB_OUTPUT}"
    return 0
}

#######################################
# main: Post or update loop-notify-pr marker comment
#
# Globals:
#   ATTEMPTS - Attempt count for display
#   COMMIT_SHA - Pushed commit SHA when present
#   GITHUB_OUTPUT - GitHub Actions output file path
#   GITHUB_SERVER_URL - GitHub server URL prefix
#   LOOP_NAME - Loop name for marker scoping
#   LOOP_RUN_ID - Current workflow run id
#   AGENT_LOOP_MAX_ATTEMPTS - Maximum attempts for display
#   NOTIFY_CONTEXT_JSON - Machine context from loop-execute
#   OUTCOME - Finalize outcome enum
#   PR_NUMBER - Target pull request number
#   REJECT_REASON - Checker rejection reason
#   REPOSITORY - Repository owner/name
#   TARGET_JSON - Target descriptor JSON
#   GITHUB_TOKEN - GitHub token for gh CLI
#   VERDICT - Checker verdict when present
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   0 on success or when prerequisites are missing
#
#######################################
function main {
    local actor body_file marker

    if ! command -v gh > /dev/null 2>&1; then
        echo "::warning::gh CLI is required for loop-notify-pr"
        return 0
    fi
    if ! command -v jq > /dev/null 2>&1; then
        echo "::warning::jq is required for loop-notify-pr"
        return 0
    fi

    check_required_inputs

    marker="<!-- loop-notify-pr:v1:${LOOP_NAME} -->"
    if is_entity_target && outcome_is_delivered "${OUTCOME}" && [[ -z $(find_existing_comment "${marker}") ]]; then
        echo "::notice title=loop-notify-pr::The run delivered its result; no notification is needed"
        return 0
    fi

    actor="$(resolve_actor)"
    body_file="$(mktemp)"
    # shellcheck disable=SC2064
    trap "rm -f '${body_file}'" EXIT

    build_comment_body "${actor}" > "${body_file}"

    if [[ $(wc -c < "${body_file}") -gt 65536 ]]; then
        echo "::warning::loop-notify-pr comment exceeds GitHub limit; truncating appendix"
        sed -i '/^### Agent summary (appendix)/,$d' "${body_file}" || true
    fi
    if [[ $(wc -c < "${body_file}") -gt 65536 ]]; then
        echo "::warning::loop-notify-pr comment still exceeds limit; truncating Summary"
        sed -i '/^### Summary$/,$d' "${body_file}" || true
    fi

    if ! upsert_comment "${body_file}" "${marker}"; then
        echo "::warning::loop-notify-pr failed to post comment on $(target_noun) #${PR_NUMBER}"
        return 0
    fi

    # The marker comment is the answer on an entity target; a reply would repeat it.
    if ! is_entity_target; then
        post_trigger_done_reply
    fi

    echo "::notice title=loop-notify-pr::Posted notification on $(target_noun) #${PR_NUMBER}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
