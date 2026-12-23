#!/bin/bash
#######################################
# Description:
#   Shared git helpers for the release scripts under scripts/self/ci/.
#
# Usage:
#   source "${SCRIPT_DIR}/lib/git_release.sh"
#
# Design Rules:
#   - Sourced only; defines functions and runs nothing
#   - GIT_RETRY_ATTEMPTS and GIT_RETRY_DELAY are optional (defaults 3 and 1)
#
# Dependencies:
#   - git
#######################################

#######################################
# rebase_onto_origin: Replay local commits onto the current branch's origin tip
#
# Description:
#   Pins embed commit SHAs, so a rebase after pinning would invalidate them and a
#   push rejected as non-fast-forward cannot be repaired. Rebase before pinning.
#
# Globals:
#   GIT_RETRY_ATTEMPTS - Rebase attempts (default 3)
#   GIT_RETRY_DELAY - Seconds between attempts (default 1)
#
# Arguments:
#   None
#
# Outputs:
#   Progress to stdout; failure reason to stderr
#
# Returns:
#   0 when rebased or nothing to do; 1 when the rebase failed (it is aborted)
#
#######################################
function rebase_onto_origin {
    local attempt=1
    local branch

    branch="$(git rev-parse --abbrev-ref HEAD 2> /dev/null || true)"
    [[ -n ${branch} && ${branch} != "HEAD" ]] || return 0
    git rev-parse --verify --quiet "refs/remotes/origin/${branch}" > /dev/null || return 0

    echo "=== rebase onto origin/${branch} ==="
    # A failed rebase is aborted before each retry: it covers transient object-read errors
    # right after fetch, while a real conflict fails the same way every time
    while ! git rebase --autostash "origin/${branch}"; do
        git rebase --abort 2> /dev/null || true
        if [[ ${attempt} -ge ${GIT_RETRY_ATTEMPTS:-3} ]]; then
            echo "git rebase origin/${branch} failed; resolve it and re-run" >&2
            return 1
        fi
        echo "git rebase failed (attempt ${attempt}/${GIT_RETRY_ATTEMPTS:-3}); retrying" >&2
        attempt=$((attempt + 1))
        sleep "${GIT_RETRY_DELAY:-1}"
    done
}
