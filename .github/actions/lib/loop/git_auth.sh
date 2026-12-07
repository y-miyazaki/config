#!/bin/bash
#######################################
# Description:
#   Configure the commit identity and HTTPS push credentials for loop actions.
#
# Usage:
#   loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#   GITHUB_TOKEN=... git_auth_configure
#
# Output:
#   None (library file, sourced by other scripts)
#
# Design Rules:
#   - Credentials are written to the repository-local git config only
#   - Returns non-zero (never exits) so callers keep their own failure handling
#   - An empty GITHUB_TOKEN is rejected before any git config is written
#######################################

#######################################
# git_auth_configure: Set commit identity and the GitHub auth header
#
# Globals:
#   GITHUB_TOKEN - Token used for fetch and push (read)
#
# Arguments:
#   None
#
# Outputs:
#   ::error:: annotation on stderr when GITHUB_TOKEN is empty
#
# Returns:
#   0 on success; 1 when GITHUB_TOKEN is empty or git config fails
#
#######################################
function git_auth_configure {
    if [[ -z ${GITHUB_TOKEN:-} ]]; then
        echo "::error::GITHUB_TOKEN is required" >&2
        return 1
    fi
    git config user.name "github-actions[bot]" \
        && git config user.email "github-actions[bot]@users.noreply.github.com" \
        && git config http.https://github.com/.extraheader "AUTHORIZATION: basic $(printf 'x-access-token:%s' "${GITHUB_TOKEN}" | base64 -w0)"
}
