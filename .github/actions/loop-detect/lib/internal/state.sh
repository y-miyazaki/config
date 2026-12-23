#!/bin/bash
#######################################
# Description: State helpers for loop-detect (targets map + legacy migration)
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file)
#
# Design Rules:
# - Migrates flat last_sha into targets["integration:<default_branch>"] on first read
#######################################

#######################################
# state_migrate_targets: Ensure targets map exists with legacy migration
#
# Globals:
#   None
#
# Arguments:
#   $1 - State file path
#   $2 - Default branch for migration key
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function state_migrate_targets {
    local state_file="$1"
    local default_branch="$2"
    local migration_key="integration:${default_branch}"

    if [[ ! -f ${state_file} ]]; then
        jq -n --arg key "${migration_key}" '{targets: {($key): {}}}' > "${state_file}"
        return 0
    fi

    if jq -e '.targets' "${state_file}" > /dev/null 2>&1; then
        return 0
    fi

    local legacy_sha legacy_outcome legacy_failures legacy_reject legacy_open
    legacy_sha=$(jq -r '.last_sha // empty' "${state_file}" 2> /dev/null || true)
    legacy_outcome=$(jq -r '.outcome // empty' "${state_file}" 2> /dev/null || true)
    legacy_failures=$(jq -r '.consecutive_failures // 0' "${state_file}" 2> /dev/null || echo "0")
    legacy_reject=$(jq -r '.last_reject_reason // empty' "${state_file}" 2> /dev/null || true)
    legacy_open=$(jq -c '.open_rejections // []' "${state_file}" 2> /dev/null || echo '[]')

    jq \
        --arg key "${migration_key}" \
        --arg last_sha "${legacy_sha}" \
        --arg outcome "${legacy_outcome}" \
        --arg last_reject_reason "${legacy_reject}" \
        --argjson consecutive_failures "${legacy_failures}" \
        --argjson open_rejections "${legacy_open}" \
        '
        .targets = (.targets // {}) |
        .targets[$key] = (
            .targets[$key] // {}
            | if $last_sha != "" then .last_sha = $last_sha else . end
            | if $outcome != "" then .outcome = $outcome else . end
            | .consecutive_failures = $consecutive_failures
            | if $last_reject_reason != "" then .last_reject_reason = $last_reject_reason else . end
            | .open_rejections = $open_rejections
        )
        | del(.last_sha, .outcome, .consecutive_failures, .last_reject_reason, .open_rejections)
        ' "${state_file}" > "${state_file}.tmp"
    mv "${state_file}.tmp" "${state_file}"
}

#######################################
# state_read_target: Echo JSON object for one target key
#
# Globals:
#   None
#
# Arguments:
#   $1 - State file path
#   $2 - Target key
#   $3 - Default branch for migration
#
# Outputs:
#   Target state JSON on stdout
#
# Returns:
#   0 on success
#
#######################################
function state_read_target {
    local state_file="$1"
    local target_key="$2"
    local default_branch="$3"

    state_migrate_targets "${state_file}" "${default_branch}"
    jq -c --arg key "${target_key}" '.targets[$key] // {}' "${state_file}" 2> /dev/null || echo '{}'
}

#######################################
# state_target_apply_merged_pending: Treat a merged pending fix PR as promoted
#
# Description:
#   loop-state-promote promotes pending to last_sha only for a PR that carries the loop label. A
#   merged pending PR whose label was removed would leave last_sha behind, so detect would scan the
#   range the PR already covered. This function applies the promotion to the in-memory state only
#   (detect never writes state): last_sha becomes pending.sha and pending is dropped.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Target state JSON
#   $2 - Pending PR state fact from state_target_pending_pr_state
#
# Outputs:
#   Target state JSON on stdout (promoted when the pending PR is MERGED, unchanged otherwise)
#
# Returns:
#   0 always
#
#######################################
function state_target_apply_merged_pending {
    local target_state="$1"
    local pending_pr_state="${2:-none}"
    local pending_pr

    if [[ ${pending_pr_state} == "MERGED" ]] \
        && jq -e '(.pending.pr | type) == "number" and (.pending.sha | type) == "string"' <<< "${target_state}" > /dev/null 2>&1; then
        pending_pr="$(jq -r '.pending.pr' <<< "${target_state}")"
        echo "::notice::Pending PR #${pending_pr} is MERGED; promoting pending.sha to last_sha for this run" >&2
        jq -c '.last_sha = .pending.sha | del(.pending)' <<< "${target_state}"
        return 0
    fi
    printf '%s' "${target_state}"
}

#######################################
# state_target_consecutive_failures: Read consecutive_failures for target
#
# Globals:
#   None
#
# Arguments:
#   $1 - Target state JSON
#
# Outputs:
#   Failure count on stdout
#
# Returns:
#   0 on success
#
#######################################
function state_target_consecutive_failures {
    local target_state="$1"
    jq -r '.consecutive_failures // 0' <<< "${target_state}"
}

#######################################
# state_target_detect_scope: Choose the detect scope of a custom detect script
#
# Globals:
#   None
#
# Arguments:
#   $1 - Target state JSON
#
# Outputs:
#   range when the target has a stored last_sha cursor; all on a first run, because the
#   HEAD~10 fallback window holds only loop bookkeeping commits on a quiet branch
#
# Returns:
#   0 on success
#
#######################################
function state_target_detect_scope {
    local last_sha
    last_sha=$(jq -r '.last_sha // empty' <<< "$1")
    if [[ -n ${last_sha} ]]; then echo "range"; else echo "all"; fi
}

#######################################
# state_target_last_sha: Resolve last_sha for target with fallback
#
# Globals:
#   None
#
# Arguments:
#   $1 - Target state JSON
#   $2 - Head commit of the target (the target tree HEAD) for the HEAD~10 fallback; the trusted
#        checkout is never switched to resolve it
#   $3 - verify_reachable (true | empty): when true, a stored sha that is not a
#        commit in this repository falls back like a missing sha, with a warning
#
# Outputs:
#   Commit SHA on stdout; the unreachable-sha warning on stderr
#
# Returns:
#   0 on success
#
#######################################
function state_target_last_sha {
    local target_state="$1"
    local head_commit="$2"
    local verify_reachable="${3:-}"
    local last_sha

    last_sha=$(jq -r '.last_sha // empty' <<< "${target_state}")
    if [[ -n ${last_sha} ]]; then
        if [[ ${verify_reachable} != "true" ]] || git cat-file -e "${last_sha}^{commit}" 2> /dev/null; then
            printf '%s' "${last_sha}"
            return 0
        fi
        echo "::warning::loop-detect: stored last_sha ${last_sha} is not reachable; falling back to HEAD~10" >&2
    fi

    last_sha=$(git rev-parse --verify "${head_commit}~10" 2> /dev/null || git rev-list --max-parents=0 "${head_commit}" | head -1)
    printf '%s' "${last_sha}"
}

#######################################
# state_target_open_rejections_prompt: Format open rejections for prompt injection
#
# Description:
#   The entries come from an agent job, so one with an unexpected shape is dropped: failing here would
#   stop every later detect of the loop until the state file is repaired by hand.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Target state JSON
#
# Outputs:
#   Markdown prompt section on stdout (empty when none)
#
# Returns:
#   0 on success
#
#######################################
function state_target_open_rejections_prompt {
    local target_state="$1"
    local open_json
    open_json=$(jq -c '.open_rejections | if type == "array" then map(select(type == "object")) else [] end' <<< "${target_state}")
    if [[ "$(jq 'length' <<< "${open_json}")" -eq 0 ]]; then
        return 0
    fi
    jq -r '.[] | "### Attempt \(.attempt // "-")\n- **Files:** " + (if (.files | type) == "array" and (.files | length) > 0 then (.files | map(tostring) | join(", ")) else "not specified" end) + "\n- **Issue:** \(.issue)\n- **Required fix:** \(.fix)\n"' \
        <<< "${open_json}"
}

#######################################
# state_target_pending_pr_state: Fact - the live state of the pending fix PR (one lookup per target)
#
# Description:
#   Detect only gathers this fact. Whether an OPEN or unresolved pending PR blocks the run is decided by
#   admission_evaluate_target (.github/actions/loop-detect/lib/internal/admission.sh).
#
# Globals:
#   GITHUB_TOKEN - Used for the live PR state lookup
#
# Arguments:
#   $1 - Target state JSON
#
# Outputs:
#   STDOUT: none (no pending.pr number) | OPEN | CLOSED | MERGED | unknown (no gh or token, or the lookup failed)
#   STDERR: warning when the state is unknown
#
# Returns:
#   0 always
#
#######################################
function state_target_pending_pr_state {
    local target_state="$1"
    local pending_pr pr_state

    if ! jq -e '(.pending.pr | type) == "number"' <<< "${target_state}" > /dev/null 2>&1; then
        printf 'none'
        return 0
    fi
    pending_pr="$(jq -r '.pending.pr' <<< "${target_state}")"
    if [[ -z ${GITHUB_TOKEN:-} ]] || ! command -v gh > /dev/null 2>&1; then
        echo "::warning::Pending PR #${pending_pr} present but gh/token unavailable" >&2
        printf 'unknown'
        return 0
    fi
    pr_state="$(gh pr view "${pending_pr}" --json state --jq '.state' 2> /dev/null || true)"
    case "${pr_state}" in
        OPEN | CLOSED | MERGED)
            printf '%s' "${pr_state}"
            ;;
        *)
            echo "::warning::Pending PR #${pending_pr} state unresolved (${pr_state:-empty})" >&2
            printf 'unknown'
            ;;
    esac
}
