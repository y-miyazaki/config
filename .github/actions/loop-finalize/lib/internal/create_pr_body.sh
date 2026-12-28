#!/bin/bash
#######################################
# Description:
#   Normalize Create PR inputs and compose hybrid PR body markdown.
#   Mirrors the loop-finalize Create PR step prelude so bats can cover
#   JSON defaulting without embedding action.yml snippets.
#
# Usage:
#   PR_BODY=... DETECT_RESULT_JSON=... NOTIFY_CONTEXT_JSON=... \
#   AGENT_ENGINE=... LEVEL=... OUTCOME=... SKIP_REASON=... TARGET_JSON=... USAGE_JSON=... \
#   bash lib/internal/create_pr_body.sh
#
#   Large payloads: pass file paths as CLI arguments (avoids ARG_MAX / MAX_ARG_STRLEN):
#   bash lib/internal/create_pr_body.sh --detect-json-file /path/a --notify-json-file /path/b
#
# Design Rules:
#   - Default empty JSON with quoted "{}" — never ${VAR:-{}} (bash closes early)
#   - Invalid JSON falls back to {}
#   - Detect JSON is slimmed to failures[] and commit_shas[] before render (commits[] may be 100s of KB)
#   - Delegates composition to render_pr_body.sh
#   - A target for one Issue (target entity.kind issue) always closes it: "Fixes #N" is appended, with the
#     number from detect, when the agent text has no closing keyword for that Issue
#
# Output:
#   Full PR body markdown on stdout
#
# Dependencies:
#   - bash, jq, render_pr_body.sh (same directory)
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
DETECT_RESULT_JSON="${DETECT_RESULT_JSON:-}"
LEVEL="${LEVEL:-}"
NOTIFY_CONTEXT_JSON="${NOTIFY_CONTEXT_JSON:-}"
OUTCOME="${OUTCOME:-}"
PR_BODY="${PR_BODY:-}"
SKIP_REASON="${SKIP_REASON:-}"
TARGET_JSON="${TARGET_JSON:-}"
USAGE_JSON="${USAGE_JSON:-}"

_JSON_FILE_DETECT=""
_JSON_FILE_NOTIFY=""
_JSON_FILE_TARGET=""

#######################################
# create_pr_body_build: Normalize inputs and render PR body
#
# Description:
#   Apply Create PR JSON defaults, extract notify fields, export renderer
#   env, and print composed markdown.
#
# Globals:
#   AGENT_ENGINE - AI engine slug for Created By footer
#   DETECT_RESULT_JSON - Detect JSON (optional; create_pr.sh resolves it from the handoff)
#   LEVEL - Footer level
#   NOTIFY_CONTEXT_JSON - Notify context JSON (optional)
#   OUTCOME - Finalize outcome for Created By footer icon (optional)
#   PR_BODY - Caller static prefix
#   SKIP_REASON - Footer skip reason
#   TARGET_JSON - Target JSON with .key (optional)
#   USAGE_JSON - Measured usage JSON for Created By footer
#
# Arguments:
#   None
#
# Outputs:
#   Composed PR body to stdout
#
# Returns:
#   0 on success
#
#######################################
function create_pr_body_build {
    local notify_json detect_json target_json
    local body issue_number script_dir

    # Quoted "{}" defaults — ${VAR:-{}} appends a literal "}" and corrupts JSON.
    notify_json="$(create_pr_body_normalize_json_object "$(create_pr_body_read_json_payload "${_JSON_FILE_NOTIFY}" "${NOTIFY_CONTEXT_JSON:-"{}"}")")"
    detect_json="$(create_pr_body_slim_detect_json "$(create_pr_body_normalize_json_object "$(create_pr_body_read_json_payload "${_JSON_FILE_DETECT}" "${DETECT_RESULT_JSON:-"{}"}")")")"
    target_json="$(create_pr_body_normalize_json_object "$(create_pr_body_read_json_payload "${_JSON_FILE_TARGET}" "${TARGET_JSON:-"{}"}")")"

    CHANGED_FILES_JSON="$(jq -c '.changed_files // []' <<< "${notify_json}")"
    AGENT_REPORT_OVERVIEW="$(jq -r '.agent_report_overview // empty' <<< "${notify_json}")"
    AGENT_REPORT_SUMMARY="$(jq -r '.agent_report_summary // empty' <<< "${notify_json}")"
    AGENT_REPORT_VERIFICATION="$(jq -r '.agent_report_verification // empty' <<< "${notify_json}")"
    TARGET_KEY="$(jq -r '.key // empty' <<< "${target_json}" 2> /dev/null || true)"

    export GITHUB_SERVER_URL="${GITHUB_SERVER_URL:-https://github.com}"
    export GITHUB_REPOSITORY="${GITHUB_REPOSITORY:-}"
    BLOB_REF="${AGENT_BRANCH:-}"
    if [[ -z ${BLOB_REF} ]]; then
        BLOB_REF="$(jq -r '.from.branch // .to.branch // empty' <<< "${target_json}" 2> /dev/null || true)"
    fi
    if [[ -z ${BLOB_REF} ]]; then
        BLOB_REF="$(jq -r '.failures[0].head_branch // empty' <<< "${detect_json}" 2> /dev/null || true)"
    fi
    export BLOB_REF

    export PR_BODY_PREFIX="${PR_BODY}"
    export DETECT_RESULT_JSON="${detect_json}"
    export CHANGED_FILES_JSON
    export AGENT_REPORT_OVERVIEW
    export AGENT_REPORT_SUMMARY
    export AGENT_REPORT_VERIFICATION
    export AGENT_ENGINE
    export LEVEL
    export OUTCOME
    export TARGET_KEY
    export SKIP_REASON
    export USAGE_JSON

    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    body="$(bash "${script_dir}/render_pr_body.sh")"
    printf '%s\n' "${body}"
    issue_number="$(jq -r '.entity? | select(.kind? == "issue") | .number | select(type == "number")' <<< "${target_json}")"
    if [[ -n ${issue_number} ]] \
        && ! grep -qiE "\b(fix(e[sd])?|close[sd]?|resolve[sd]?)([[:space:]]*:[[:space:]]*|[[:space:]]+)#${issue_number}\b" <<< "${body}"; then
        printf '\nFixes #%s\n' "${issue_number}"
    fi
}

#######################################
# create_pr_body_normalize_json_object: Return valid JSON object or {}
#
# Description:
#   Accept a JSON string. Empty or invalid input becomes {}.
#   Callers must pass defaults as quoted "{}" — not ${VAR:-{}}.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Raw JSON string (may be empty)
#
# Outputs:
#   JSON object text to stdout
#
# Returns:
#   0 on success
#
#######################################
function create_pr_body_normalize_json_object {
    local raw="${1:-}"

    if [[ -z ${raw} ]] || ! jq -e . > /dev/null 2>&1 <<< "${raw}"; then
        printf '%s' '{}'
        return 0
    fi
    printf '%s' "${raw}"
}

#######################################
# create_pr_body_parse_args: Parse optional JSON file path arguments
#
# Globals:
#   _JSON_FILE_DETECT - Path to detect JSON payload (set)
#   _JSON_FILE_NOTIFY - Path to notify JSON payload (set)
#   _JSON_FILE_TARGET - Path to target JSON payload (set)
#
# Arguments:
#   $@ - CLI arguments
#
# Outputs:
#   None
#
# Returns:
#   Exits 2 on unknown arguments
#
#######################################
function create_pr_body_parse_args {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --detect-json-file)
                _JSON_FILE_DETECT="${2:?--detect-json-file requires a path}"
                shift 2
                ;;
            --notify-json-file)
                _JSON_FILE_NOTIFY="${2:?--notify-json-file requires a path}"
                shift 2
                ;;
            --target-json-file)
                _JSON_FILE_TARGET="${2:?--target-json-file requires a path}"
                shift 2
                ;;
            -h | --help)
                printf '%s\n' \
                    "Usage: create_pr_body.sh [--detect-json-file PATH] [--notify-json-file PATH] [--target-json-file PATH]"
                exit 0
                ;;
            *)
                printf 'create_pr_body.sh: unknown argument: %s\n' "$1" >&2
                exit 2
                ;;
        esac
    done
}

#######################################
# create_pr_body_read_json_payload: Load JSON from file or inline string
#
# Globals:
#   None
#
# Arguments:
#   $1 - Optional file path
#   $2 - Inline JSON fallback
#
# Outputs:
#   Raw JSON text to stdout (may be empty)
#
# Returns:
#   0 on success
#
#######################################
function create_pr_body_read_json_payload {
    local file_path="${1:-}"
    local inline="${2:-}"

    if [[ -n ${file_path} && -f ${file_path} ]]; then
        cat "${file_path}"
        return 0
    fi
    printf '%s' "${inline}"
}

#######################################
# create_pr_body_slim_detect_json: Keep failures[] and commit SHAs for PR rendering
#
# Globals:
#   None
#
# Arguments:
#   $1 - Detect result JSON object string
#
# Outputs:
#   Small JSON with failures[] and commit_shas[] to stdout
#
# Returns:
#   0 on success
#
#######################################
function create_pr_body_slim_detect_json {
    local detect_json="${1:-}"

    if [[ -z ${detect_json} ]] || ! jq -e . > /dev/null 2>&1 <<< "${detect_json}"; then
        printf '%s' '{}'
        return 0
    fi
    # commit_shas keeps only full 40-hex SHAs (a few KB) so render_pr_body_linkify_agent_text can link
    # SHAs the agent cites without carrying commits[] bulk into the render.
    jq -c '{
        # Only the fields render_pr_body.sh reads: log excerpts exceed the size limit of one variable.
        failures: [(.failures // [])[] | {workflow_name, workflow_run_id, workflow_path, run_url,
            job_name, job_url, job_id, failure_type, reason, head_branch}
            | with_entries(select(.value != null))],
        commit_shas: ([(.commits // [])[]?.sha, (.releases // [])[]?.tag_sha, (.releases // [])[]?.commit_shas[]?]
            | map(select(type == "string" and test("^[0-9a-f]{40}$"))) | unique)
    }' <<< "${detect_json}"
}

#######################################
# main: Entry point
#
# Globals:
#   None
#
# Arguments:
#   $@ - Optional --detect-json-file / --notify-json-file / --target-json-file
#
# Outputs:
#   Composed PR body markdown to stdout
#
# Returns:
#   0 on success
#
#######################################
function main {
    if [[ $# -gt 0 ]]; then
        create_pr_body_parse_args "$@"
    fi
    create_pr_body_build
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
