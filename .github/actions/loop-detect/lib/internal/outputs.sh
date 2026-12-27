#!/bin/bash
#######################################
# Description: GITHUB_OUTPUT helpers of loop-detect (branch and entity paths)
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file)
#
# Design Rules:
# - Multiline values use heredoc delimiters on GITHUB_OUTPUT
# - outputs_write_detect_outputs is the one writer of the detect outputs; matrix_write_detect_outputs (branch path) calls it
# - A detect-script skip is published as skip_reason domain:<slug> plus a one-line, redacted skip_detail
#######################################

#######################################
# outputs_resolve_skip_detail: Build the one-line, redacted detail of a detect-script skip
#
# Globals:
#   None
#
# Arguments:
#   $1 - Path to the detect JSON file
#
# Outputs:
#   The detect message on one line, redacted and cut to 300 characters (empty when absent)
#
# Returns:
#   0 always
#
#######################################
function outputs_resolve_skip_detail {
    local detect_file="$1"
    local message

    message="$(jq -r '(.message // "") | tostring' "${detect_file}" 2> /dev/null || true)"
    admission_skip_detail "${message}"
}

#######################################
# outputs_resolve_skip_reason: Build the skip_reason of a detect-script skip
#
# Globals:
#   None
#
# Arguments:
#   $1 - Path to the detect JSON file
#
# Outputs:
#   domain:<slug>; slug is the detect JSON skip_reason when it matches ^[a-z0-9_]+$, else detect
#
# Returns:
#   0 always
#
#######################################
function outputs_resolve_skip_reason {
    local detect_file="$1"
    local slug

    slug="$(jq -r '(.skip_reason // .result.skip_reason // "") | tostring' "${detect_file}" 2> /dev/null || true)"
    if [[ ! ${slug} =~ ^[a-z0-9_]+$ ]]; then
        slug="detect"
    fi
    printf 'domain:%s' "${slug}"
}

#######################################
# outputs_shrink_matrix_for_output: Trim matrix payload for job output limits
#
# Globals:
#   None
#
# Arguments:
#   $1 - Full target_matrix JSON array string
#
# Outputs:
#   Compacted matrix JSON on stdout
#
# Returns:
#   0 on success
#
#######################################
function outputs_shrink_matrix_for_output {
    local full_matrix="$1"

    jq -c '[.[] | {
      prompt: .prompt,
      target_json: .target_json,
      verifier_context: ""
    }]' <<< "${full_matrix}"
}

#######################################
# outputs_write_detect_outputs: Write should_run, skip_reason, skip_detail, delivery, pr_auto_merge, target_matrix
#
# Globals:
#   GITHUB_OUTPUT - GitHub Actions output file
#   DELIVERY, LEVEL - Read; pr_auto_merge is derived from them (delivery_derive_pr_auto_merge)
#
# Arguments:
#   $1 - should_run (true|false)
#   $2 - skip_reason
#   $3 - target_matrix JSON array string
#   $4 - skip_detail (optional, one line)
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function outputs_write_detect_outputs {
    local should_run="$1"
    local skip_reason="$2"
    local target_matrix_json="$3"
    local skip_detail="${4:-}"
    local delim

    {
        echo "should_run=${should_run}"
        echo "skip_reason=${skip_reason}"
        echo "skip_detail=${skip_detail}"
        echo "delivery=${DELIVERY:-}"
        echo "pr_auto_merge=$(delivery_derive_pr_auto_merge "${LEVEL:-}" "${DELIVERY:-}")"
        delim="TARGET_MATRIX_$(openssl rand -hex 8)"
        echo "target_matrix<<${delim}"
        echo "${target_matrix_json}"
        echo "${delim}"
    } >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
}
