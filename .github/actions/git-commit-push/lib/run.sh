#!/bin/bash
#######################################
# Description:
#   Commit the changes under a path and push them to a branch, rebasing and retrying when another push came first.
#
# Usage:
#   COMMIT_MESSAGE=... COMMIT_PATH=mise.lock PUSH_BRANCH=main bash run.sh
#
# Design Rules:
#   - No change under COMMIT_PATH is a success without a commit
#   - Never force-pushes; a rebase conflict fails the run
#
# Output:
#   Progress on stdout; one commit on origin/PUSH_BRANCH when something changed
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# Global variables
#######################################
MAX_ATTEMPTS=3

#######################################
# main: Commit and push
#
# Globals:
#   COMMIT_MESSAGE - Commit message
#   COMMIT_PATH    - Path to commit
#   MAX_ATTEMPTS   - Number of push attempts
#   PUSH_BRANCH    - Branch to push to
#
# Arguments:
#   None
#
# Outputs:
#   Progress to stdout
#
# Returns:
#   0 when pushed or nothing changed; non-zero when the commit, the rebase or every push failed
#
#######################################
function main {
    local attempt

    git config user.name "repo-maintenance-bot[app]"
    git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

    if [[ -z "$(git status --porcelain -- "${COMMIT_PATH}")" ]]; then
        echo "No changes to commit in ${COMMIT_PATH}."
        return 0
    fi

    git add -A -- "${COMMIT_PATH}"
    git commit -m "${COMMIT_MESSAGE}"

    for ((attempt = 1; attempt <= MAX_ATTEMPTS; attempt++)); do
        if git push origin "HEAD:refs/heads/${PUSH_BRANCH}"; then
            echo "Pushed to ${PUSH_BRANCH} on attempt ${attempt}."
            return 0
        fi
        echo "Push attempt ${attempt} failed; retrying after rebase onto ${PUSH_BRANCH}."
        git fetch origin "${PUSH_BRANCH}"
        git rebase FETCH_HEAD
    done

    echo "::error::Failed to push to ${PUSH_BRANCH} after ${MAX_ATTEMPTS} attempts."
    return 1
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
