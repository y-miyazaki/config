#!/bin/bash
#######################################
# Description:
#   Close open loop PRs that nobody has touched for a set number of days, with a comment that tells why.
#
# Usage:
#   GITHUB_REPOSITORY=<owner/repo> GH_TOKEN=<token> bash scripts/self/loop/close_idle_prs.sh
#
# Design Rules:
#   - Repository-only script; one rule for every loop, so no loop has its own timeout
#   - Candidate: open, label loop-automation, Bot author, head in this repository, no label no-loop. A PR that a
#     person opened is never closed, whatever labels it carries
#   - Idle: the PR's updated_at is older than IDLE_DAYS. A comment, push, review or label by anyone restarts the time
#   - The branch is kept, so no work is lost; the loop does not track a reopened PR again
#   - Fails closed: a list that cannot be read or a date that cannot be parsed closes nothing and exits 1
#   - A close that fails does not stop the others; the script then exits 1
#
# Output:
#   One "::notice" per closed PR, or one when nothing is idle
#
# Dependencies:
#   - bash, gh, jq
#
# Environment:
#   GITHUB_REPOSITORY   owner/repo (required)
#   GH_TOKEN            Token that may close PRs. An App token: a close made with GITHUB_TOKEN starts no
#                       workflow, so the loop state would keep the pending PR
#   GITHUB_SERVER_URL   Server URL for the run link (default https://github.com)
#   GITHUB_RUN_ID       Run id for the run link
#   IDLE_DAYS           Days without activity (default 14; positive integer)
#   IDLE_NOW            Epoch seconds "now" override for tests (default current time)
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# build_close_comment: Print the comment posted when a PR is closed
#
# Globals:
#   GITHUB_REPOSITORY, GITHUB_RUN_ID, GITHUB_SERVER_URL, IDLE_DAYS
#
# Arguments:
#   None
#
# Outputs:
#   Comment body on stdout, in the format of the loop-notify-pr comment
#
# Returns:
#   0 on success
#
#######################################
function build_close_comment {
    cat << EOF
## Loop notification: pr-close-idle

| Field | Value |
| ----- | ----- |
| Reason | No activity for ${IDLE_DAYS} days |

**Next step:** Nothing is lost: the branch is kept. If the change is still wanted, reopen and merge this PR, or start the loop that opened it again with \`workflow_dispatch\`. The loop does not track a reopened PR; add the \`no-loop\` label to stop it from being closed again.

[Run](${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID})

<sub>Written by Loop Engineering (LE), an automation — not by a person. Review before acting.</sub>
EOF
}

#######################################
# list_idle_prs: Print the numbers of the idle loop PRs
#
# Globals:
#   GITHUB_REPOSITORY, IDLE_DAYS, IDLE_NOW
#
# Arguments:
#   None
#
# Outputs:
#   One PR number per line on stdout
#
# Returns:
#   0 on success; non-zero when gh or jq fails
#
#######################################
function list_idle_prs {
    gh pr list --repo "${GITHUB_REPOSITORY}" --state open --label loop-automation --limit 1000 \
        --json author,isCrossRepository,labels,number,updatedAt \
        | jq -r --argjson now "${IDLE_NOW}" --argjson days "${IDLE_DAYS}" '
            .[]
            | select(.author.is_bot == true and .isCrossRepository == false)
            | select(any(.labels[]; .name == "no-loop") | not)
            | select((.updatedAt | fromdateiso8601) < ($now - $days * 86400))
            | .number'
}

#######################################
# main: Close every idle loop PR
#
# Globals:
#   GITHUB_REPOSITORY, GITHUB_RUN_ID, GITHUB_SERVER_URL, IDLE_DAYS, IDLE_NOW
#
# Arguments:
#   None
#
# Outputs:
#   Notices on stdout, errors on stderr
#
# Returns:
#   0 when every idle PR was closed; 1 on invalid input, a failed list or a failed close
#
#######################################
function main {
    local comment number numbers failed=0
    GITHUB_RUN_ID="${GITHUB_RUN_ID:-}"
    GITHUB_SERVER_URL="${GITHUB_SERVER_URL:-https://github.com}"
    IDLE_DAYS="${IDLE_DAYS:-14}"
    IDLE_NOW="${IDLE_NOW:-$(date +%s)}"

    if [[ -z ${GITHUB_REPOSITORY:-} ]]; then
        echo "::error title=close-idle-prs::GITHUB_REPOSITORY is required" >&2
        return 1
    fi
    if [[ ! ${IDLE_DAYS} =~ ^[1-9][0-9]*$ ]]; then
        echo "::error title=close-idle-prs::IDLE_DAYS must be a positive integer" >&2
        return 1
    fi

    # The whole list is read before the first close, so an unreadable entry closes nothing.
    if ! numbers="$(list_idle_prs)"; then
        echo "::error title=close-idle-prs::failed to list the open loop PRs" >&2
        return 1
    fi
    if [[ -z ${numbers} ]]; then
        echo "::notice title=close-idle-prs::No loop PR has been idle for ${IDLE_DAYS} days"
        return 0
    fi

    comment="$(build_close_comment)"
    while IFS= read -r number; do
        if gh pr close "${number}" --repo "${GITHUB_REPOSITORY}" --comment "${comment}" < /dev/null; then
            echo "::notice title=close-idle-prs::Closed PR #${number}"
        else
            echo "::error title=close-idle-prs::failed to close PR #${number}" >&2
            failed=1
        fi
    done <<< "${numbers}"
    return "${failed}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
