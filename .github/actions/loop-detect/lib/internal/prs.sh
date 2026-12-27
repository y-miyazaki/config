#!/bin/bash
#######################################
# Description: Pull request enumeration and exclusion for loop-detect
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file; populates OPEN_PRS_JSON)
#
# Design Rules:
# - Gathers the PR facts only; admission_evaluate_pr_scope (.github/actions/loop-detect/lib/internal/admission.sh) decides the scope: head origin
#   (a fork is never scanned), DETECT_PR_DENYLIST tokens and the bot-author rule. This runs before any checkout
# - An out-of-scope PR is not a target, so nothing is counted; an explicitly named one (DETECT_PR_NUMBER) logs a notice
# - Passes scoped=true when DETECT_PR_NUMBER names the PR (the gate then ignores author provenance)
#######################################

#######################################
# prs_list_open: Populate OPEN_PRS_JSON array with eligible PR objects
#
# Globals:
#   OPEN_PRS_JSON - Output array
#   DETECT_PR_ENABLED - Enable flag (read)
#   DETECT_PR_NUMBER - When set, fetch that PR only via gh pr view
#
# Arguments:
#   $1 - DETECT_PR_DENYLIST csv
#   $2 - DETECT_PR_BOT_ALLOWLIST csv
#   $3 - GitHub token
#
# Outputs:
#   None
#
# Returns:
#   0 on success, 1 when gh is required but unavailable
#
#######################################
function prs_list_open {
    local exclude_csv="$1"
    local include_bots_csv="$2"
    local github_token="$3"
    local prs_json pr_line pr_state verdict
    local list_limit=200

    OPEN_PRS_JSON=()
    if [[ ${DETECT_PR_ENABLED} != "true" && -z ${DETECT_PR_NUMBER:-} ]]; then
        return 0
    fi

    if ! command -v gh > /dev/null 2>&1; then
        echo "::error::gh CLI is required for DETECT_PR_ENABLED=true"
        return 1
    fi

    export GITHUB_TOKEN="${github_token}"

    if [[ -n ${DETECT_PR_NUMBER:-} ]]; then
        if [[ ! ${DETECT_PR_NUMBER} =~ ^[1-9][0-9]*$ ]]; then
            echo "::error::DETECT_PR_NUMBER must be a positive integer"
            return 1
        fi
        pr_line="$(gh pr view "${DETECT_PR_NUMBER}" --json \
            number,title,headRefName,headRefOid,baseRefName,isCrossRepository,isDraft,author,labels,state \
            2> /dev/null || true)"
        if [[ -z ${pr_line} ]]; then
            echo "::warning::pull_request:${DETECT_PR_NUMBER} could not be read; skipping it"
            return 0
        fi
        pr_state="$(jq -r '.state // empty' <<< "${pr_line}")"
        if [[ ${pr_state} != "OPEN" ]]; then
            return 0
        fi
        verdict="$(admission_evaluate_pr_scope "${pr_line}" "${exclude_csv}" "${include_bots_csv}" "true")"
        if [[ $(jq -r '.admit' <<< "${verdict}") != "true" ]]; then
            echo "::notice::pull_request:${DETECT_PR_NUMBER} is out of scope: $(jq -r '"\(.skip_reason) (\(.detail))"' <<< "${verdict}")"
            return 0
        fi
        OPEN_PRS_JSON+=("${pr_line}")
        return 0
    fi

    if ! prs_json="$(gh pr list --state open --limit "${list_limit}" --json \
        number,title,headRefName,headRefOid,baseRefName,isCrossRepository,isDraft,author,labels 2> /dev/null)"; then
        echo "::warning::loop-detect/prs: gh pr list failed; no pull requests were scanned this run"
        prs_json='[]'
    fi
    if [[ $(jq 'length' <<< "${prs_json}") -ge ${list_limit} ]]; then
        echo "::warning::loop-detect/prs: ${list_limit} open pull requests listed (the cap); older ones are not scanned this run"
    fi

    while IFS= read -r pr_line; do
        [[ -z ${pr_line} ]] && continue
        if prs_out_of_scope "${pr_line}" "${exclude_csv}" "${include_bots_csv}" "false"; then
            continue
        fi
        OPEN_PRS_JSON+=("${pr_line}")
    done < <(jq -c '.[]' <<< "${prs_json}")
}

#######################################
# prs_out_of_scope: Return 0 when the gate puts a listed PR out of scope for the scan
#
# Description:
#   Gathers nothing and decides nothing: the filters are admission_evaluate_pr_scope (.github/actions/loop-detect/lib/internal/admission.sh).
#
# Globals:
#   None
#
# Arguments:
#   $1 - PR JSON object
#   $2 - detect_pr_denylist tokens
#   $3 - Bot allowlist
#   $4 - Scoped intake flag ("true" when an explicit PR number selected the PR)
#
# Outputs:
#   None
#
# Returns:
#   0 when out of scope, 1 when in scope
#
#######################################
function prs_out_of_scope {
    [[ $(admission_evaluate_pr_scope "$@" | jq -r '.admit') != "true" ]]
}
