#!/bin/bash
#######################################
# Description:
#   Render the one canonical loop meta block shared by every Loop Engineering
#   surface: PR bodies, PR comments, trigger-thread replies, and the Issue
#   comment an entity (L1) agent posts. One renderer keeps the shape identical
#   wherever a loop speaks.
#
# Usage:
#   loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#   loop_meta_reset
#   loop_meta_row "Level" "L2"
#   loop_meta_build_block OUTCOME VERDICT REASON ENGINE USAGE_JSON RUN_URL
#
# Output:
#   None (library file, sourced by other scripts)
#
# Design Rules:
#   - Meta is collapsed (summary text: Meta) and goes last; the change description stays the lead
#   - Meta and LOOP_META_FOOTER are unconditional: every surface carries both, no matter what is known
#   - One `| Key | Value |` table: keys are plain snake_case, values are plain text
#   - Engine, model, and token rows are always carried when the run reports them
#   - Caller-specific rows are added with loop_meta_row before rendering
#   - With nothing known the table still carries `outcome | unknown`
#######################################

_LOOP_META_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./outcome.sh
# shellcheck disable=SC1091
source "${_LOOP_META_DIR}/outcome.sh"

# Marker identifying an already-rendered meta block (idempotency for appenders)
LOOP_META_MARKER="<!-- loop-meta:v1 -->"
# Closing line of every Loop Engineering surface. One fixed sentence: a reader (or a
# PAT-posted comment that shows a human author) can tell the text was written by LE.
LOOP_META_FOOTER="<sub>Written by Loop Engineering (LE), an automation — not by a person. Review before acting.</sub>"
# Accumulated "| key | value |" rows for the next render
LOOP_META_ROWS=()

#######################################
# loop_meta_build_block: Render the collapsed loop meta block
#
# Globals:
#   LOOP_META_MARKER - Idempotency marker emitted as the first line
#   LOOP_META_ROWS - Caller rows rendered above the engine/model/token rows
#
# Arguments:
#   $1 - Outcome enum (optional)
#   $2 - Verdict APPROVE/REJECT (optional)
#   $3 - Verdict reason (optional)
#   $4 - Engine slug (optional)
#   $5 - usage_json string (optional)
#   $6 - Loop run URL (optional)
#
# Outputs:
#   Markdown block on stdout: marker, collapsed Meta details, then LOOP_META_FOOTER
#
# Returns:
#   0 on success
#
# Usage:
#   block="$(loop_meta_build_block "${OUTCOME}" "${VERDICT}" "${REASON}" \
#       "${ENGINE}" "${USAGE_JSON}" "${run_url}")"
#
#######################################
function loop_meta_build_block {
    local outcome="${1:-}"
    local verdict="${2:-}"
    local reason="${3:-}"
    local engine="${4:-}"
    local usage_json="${5:-}"
    local run_url="${6:-}"
    local model tokens cache rounds reason_line
    local -a rows=()

    if [[ ${#LOOP_META_ROWS[@]} -gt 0 ]]; then
        rows=("${LOOP_META_ROWS[@]}")
    fi

    if [[ -n ${verdict} ]]; then
        rows+=("| verdict | ${verdict} |")
    fi

    model=""
    tokens=""
    if declare -F created_by_usage_model_label > /dev/null 2>&1; then
        model="$(created_by_usage_model_label "${usage_json}")"
    fi
    if declare -F created_by_usage_tokens_label > /dev/null 2>&1; then
        tokens="$(created_by_usage_tokens_label "${usage_json}")"
    fi

    [[ -n ${engine} ]] && rows+=("| engine | ${engine} |")
    [[ -n ${model} ]] && rows+=("| model | ${model} |")
    if [[ -n ${tokens} ]]; then
        cache=""
        if declare -F created_by_usage_cache_label > /dev/null 2>&1; then
            cache="$(created_by_usage_cache_label "${usage_json}")"
        fi
        if [[ -n ${cache} ]]; then
            rows+=("| tokens | In/Out ${tokens} (cache ${cache}) |")
        else
            rows+=("| tokens | In/Out ${tokens} |")
        fi
    fi
    if declare -F created_by_usage_rounds_label > /dev/null 2>&1; then
        rounds="$(created_by_usage_rounds_label "${usage_json}" "${verdict}")"
        [[ -n ${rounds} ]] && rows+=("| rounds | ${rounds} |")
    fi
    if [[ -n ${run_url} && ${run_url} != "-" ]]; then
        rows+=("| run | [View run](${run_url}) |")
    fi

    # Meta and the footer are unconditional: a run with nothing to report still says
    # who wrote the text. outcome leads the table; an unknown outcome reads "unknown".
    outcome="${outcome:-unknown}"
    rows=("| outcome | ${outcome} |" "${rows[@]}")

    {
        printf '%s\n' "${LOOP_META_MARKER}"
        printf '<details>\n'
        printf '<summary>Meta</summary>\n\n'
        printf '%s\n' "| Key | Value |"
        printf '%s\n' "| --- | --- |"
        printf '%s\n' "${rows[@]}"
        printf '\n'
        if [[ -n ${reason} ]]; then
            printf '**Why this verdict**\n\n'
            # Quote every line so multi-line checker reasons stay one block
            # instead of collapsing into a run-on paragraph.
            while IFS= read -r reason_line; do
                printf '> %s\n' "${reason_line}"
            done <<< "${reason}"
            printf '\n'
        fi
        printf '</details>\n\n'
        printf '%s\n' "${LOOP_META_FOOTER}"
    }
}

#######################################
# loop_meta_reset: Clear accumulated caller rows
#
# Globals:
#   LOOP_META_ROWS - Reset to empty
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
# Usage:
#   loop_meta_reset
#
#######################################
function loop_meta_reset {
    LOOP_META_ROWS=()
}

#######################################
# loop_meta_row: Queue one caller row for the next meta block
#
# Globals:
#   LOOP_META_ROWS - Appended to
#
# Arguments:
#   $1 - Field label (rendered as a snake_case key: "Skip reason" -> skip_reason)
#   $2 - Plain-text value cell (callers escape pipes; links are allowed for run and commit)
#
# Outputs:
#   None
#
# Returns:
#   0 on success; skips silently when label or value is empty
#
# Usage:
#   loop_meta_row "Level" "L2"
#
#######################################
function loop_meta_row {
    local label="${1:-}"
    local value="${2:-}"
    local key

    if [[ -z ${label} || -z ${value} ]]; then
        return 0
    fi

    key="$(tr '[:upper:] ' '[:lower:]_' <<< "${label}")"
    LOOP_META_ROWS+=("| ${key} | ${value} |")
}
