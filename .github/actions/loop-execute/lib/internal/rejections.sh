#!/bin/bash
#######################################
# Description: Structured rejection tracking for loop-execute
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by other scripts)
#
# Design Rules:
# - OPEN_REJECTIONS_JSON is a JSON array persisted across attempts
# - REJECT_FEEDBACK is markdown consumed by the maker retry prompt
# - A rejection decided by a deterministic check is closed by that same check passing
#   (rejections_resolve_open); only a checker APPROVE closes the others
#######################################

# Issue texts verifier.sh records and later resolves by their text.
# shellcheck disable=SC2034
REJECTIONS_ISSUE_MAKER_CAPPED="The previous maker session hit its turn or spend cap before it finished"
# shellcheck disable=SC2034
REJECTIONS_ISSUE_REPORT_FORMAT="Agent report output format or Changes/Deferred consistency failed"

#######################################
# rejections_append_open: Append one structured rejection to OPEN_REJECTIONS_JSON
#
# Globals:
#   OPEN_REJECTIONS_JSON - JSON array of open rejections
#
# Arguments:
#   $1 - Attempt number
#   $2 - Comma-separated file paths
#   $3 - Issue description
#   $4 - Required fix description
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function rejections_append_open {
    local attempt="$1"
    local files="$2"
    local issue="$3"
    local fix="$4"
    OPEN_REJECTIONS_JSON=$(jq -c \
        --argjson attempt "${attempt}" \
        --arg files "${files}" \
        --arg issue "${issue}" \
        --arg fix "${fix}" \
        '. + [{"attempt": $attempt, "files": ($files | if length == 0 then [] else split(",") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length > 0)) end), "issue": $issue, "fix": $fix}]' \
        <<< "${OPEN_REJECTIONS_JSON}")
}

#######################################
# rejections_format_open_for_prompt: Format open rejections as markdown
#
# Globals:
#   OPEN_REJECTIONS_JSON - JSON array of open rejections
#
# Arguments:
#   None
#
# Outputs:
#   Markdown block to stdout, or nothing when empty
#
# Returns:
#   0 on success
#
#######################################
function rejections_format_open_for_prompt {
    if [[ "$(jq 'length' <<< "${OPEN_REJECTIONS_JSON}")" -eq 0 ]]; then
        return 0
    fi
    jq -r '.[] | "### Attempt \(.attempt)\n- **Files:** " + (if (.files | length) > 0 then (.files | join(", ")) else "not specified" end) + "\n- **Issue:** \(.issue)\n- **Required fix:** \(.fix)\n"' \
        <<< "${OPEN_REJECTIONS_JSON}"
}

#######################################
# rejections_record_structured: Persist rejection artifacts for one attempt
#
# Globals:
#   OPEN_REJECTIONS_JSON - Updated via rejections_append_open
#   REJECT_FEEDBACK - Updated via rejections_sync_feedback
#
# Arguments:
#   $1 - Attempt directory
#   $2 - Attempt number
#   $3 - Comma-separated file paths
#   $4 - Issue description
#   $5 - Required fix description
#   $6 - One-line summary for logs
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function rejections_record_structured {
    local attempt_dir="$1"
    local attempt="$2"
    local files="$3"
    local issue="$4"
    local fix="$5"
    local summary="$6"
    printf '%s\n' "${files}" > "${attempt_dir}/reject-files"
    printf '%s\n' "${issue}" > "${attempt_dir}/reject-issue"
    printf '%s\n' "${fix}" > "${attempt_dir}/reject-fix"
    rejections_append_open "${attempt}" "${files}" "${issue}" "${fix}"
    rejections_sync_feedback
    printf '%s\n' "REJECT" > "${attempt_dir}/verdict"
    printf '%s\n' "${summary}" > "${attempt_dir}/reason"
}

#######################################
# rejections_resolve_open: Close every open rejection with the given issue text
#
# Globals:
#   OPEN_REJECTIONS_JSON - Entries whose issue equals $1 are removed
#   REJECT_FEEDBACK - Updated via rejections_sync_feedback
#
# Arguments:
#   $1 - Issue description of the rejections to close
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function rejections_resolve_open {
    OPEN_REJECTIONS_JSON=$(jq -c --arg issue "$1" 'map(select(.issue != $issue))' <<< "${OPEN_REJECTIONS_JSON}")
    rejections_sync_feedback
}

#######################################
# rejections_sync_feedback: Refresh REJECT_FEEDBACK from OPEN_REJECTIONS_JSON
#
# Globals:
#   REJECT_FEEDBACK - Markdown feedback for maker retry prompt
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
function rejections_sync_feedback {
    # REJECT_FEEDBACK is module state consumed by lib/loop.sh.
    # shellcheck disable=SC2034
    REJECT_FEEDBACK="$(rejections_format_open_for_prompt)"
}
