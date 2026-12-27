#!/bin/bash
#######################################
# Description: Branch pattern resolution for loop-detect
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file)
#
# Design Rules:
# - Supports list, glob, and regex branch matching modes
#######################################

#######################################
# branches_list_remote: List origin remote branch short names
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Branch names on stdout (one per line)
#
# Returns:
#   0 on success
#
#######################################
function branches_list_remote {
    git fetch origin --prune > /dev/null 2>&1 || true
    # lstrip, not short: the short name of refs/remotes/origin/HEAD is "origin"
    git for-each-ref --format='%(refname:lstrip=3)' refs/remotes/origin 2> /dev/null \
        | grep -vE '^(HEAD)$' || true
}

#######################################
# branches_match_pattern: Return 0 when branch matches pattern
#
# Globals:
#   DETECT_BRANCH_MATCH_MODE - Match mode (list|glob|regex)
#
# Arguments:
#   $1 - Branch name
#   $2 - Pattern from DETECT_BRANCH_MATCH
#
# Outputs:
#   None
#
# Returns:
#   0 when matched, 1 otherwise
#
#######################################
function branches_match_pattern {
    local branch="$1"
    local pattern="$2"
    local mode="${DETECT_BRANCH_MATCH_MODE}"

    case "${mode}" in
        list)
            [[ ${branch} == "${pattern}" ]]
            ;;
        glob)
            # shellcheck disable=SC2053,SC2254
            [[ ${branch} == ${pattern} ]]
            ;;
        regex)
            [[ ${branch} =~ ${pattern} ]]
            ;;
        *)
            return 1
            ;;
    esac
}

#######################################
# branches_resolve_integration: Populate INTEGRATION_BRANCHES array
#
# Empty patterns yield no integration branches: the state branch is never
# watched implicitly.
#
# Globals:
#   INTEGRATION_BRANCHES - Output array of branch names
#   DETECT_BRANCH_MATCH_MODE - Match mode (read)
#
# Arguments:
#   $1 - Comma-separated branch patterns (DETECT_BRANCH_MATCH; empty = none)
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function branches_resolve_integration {
    local patterns_csv="$1"
    local -a patterns=()
    local branch pattern existing seen

    INTEGRATION_BRANCHES=()
    text_split_csv "${patterns_csv}" patterns

    if [[ ${#patterns[@]} -eq 0 ]]; then
        return 0
    fi

    if [[ ${DETECT_BRANCH_MATCH_MODE} == "list" ]]; then
        INTEGRATION_BRANCHES=("${patterns[@]}")
        return 0
    fi

    mapfile -t _all_branches < <(branches_list_remote)
    for pattern in "${patterns[@]}"; do
        for branch in "${_all_branches[@]}"; do
            [[ -z ${branch} ]] && continue
            if branches_match_pattern "${branch}" "${pattern}"; then
                seen="false"
                for existing in "${INTEGRATION_BRANCHES[@]}"; do
                    if [[ ${existing} == "${branch}" ]]; then
                        seen="true"
                        break
                    fi
                done
                if [[ ${seen} == "false" ]]; then
                    INTEGRATION_BRANCHES+=("${branch}")
                fi
            fi
        done
    done
}
