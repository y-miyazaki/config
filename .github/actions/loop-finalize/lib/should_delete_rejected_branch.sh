#!/bin/bash
#######################################
# Description: Decide whether loop-finalize should delete the work branch
#
# Usage: source "${GITHUB_ACTION_PATH}/lib/should_delete_rejected_branch.sh"
#
# Output:
# - None (library file, sourced by other scripts)
#
# Design Rules:
# - Delivery none, issue_comment, issue_create, and pr_review always delete: nothing is merged or
#   opened as a PR, and the finalize script has already read the branch
# - pr_create and pr_push delete on REJECT: nothing was delivered, and every run uses a new branch
# - Any other verdict keeps the branch (an open PR or a landed merge refers to it)
#######################################

#######################################
# should_delete_rejected_branch: Whether finalize should delete the work branch
#
# Globals:
#   None
#
# Arguments:
#   $1 - Verdict (APPROVE or REJECT; may be empty)
#   $2 - Delivery (pr_create, pr_push, none, issue_comment, issue_create, pr_review)
#
# Outputs:
#   None
#
# Returns:
#   0 when the branch should be deleted, 1 otherwise
#
#######################################
function should_delete_rejected_branch {
    local verdict="$1"
    local delivery="${2:-}"
    case "${delivery}" in
        none | issue_comment | issue_create | pr_review) return 0 ;;
    esac
    [[ ${verdict} == "REJECT" ]]
}
