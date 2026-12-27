#!/bin/bash
#######################################
# Description:
#   Single definition of whether a repository can use GitHub code scanning (CodeQL and SARIF upload).
#   Shared by codeql-detect-support and sarif-upload-detect-support.
#
# Usage:
#   source check_support.sh && check_support
#
# Design Rules:
#   - Sourced library: no set -euo, no main; the caller owns secure defaults
#   - A check_* function returns a status and never exits
#   - Public repositories are supported; private ones need GitHub Code Security or Advanced Security
#   - A failed API call is its own status, never reported as "not enabled"
#######################################

#######################################
# check_support: Check whether the repository supports code scanning
#
# Globals:
#   GITHUB_REPOSITORY - Repository under test (owner/name)
#
# Arguments:
#   None
#
# Outputs:
#   public or private to stdout when supported; a warning annotation to stderr when the API call fails
#
# Returns:
#   0 when supported; 1 when Code Security is not enabled; 2 when the repository cannot be read
#
#######################################
function check_support {
    local code_security="" private=""

    if ! private="$(gh api "repos/${GITHUB_REPOSITORY}" --jq '.private')" \
        || [[ ${private} != "true" && ${private} != "false" ]]; then
        echo "::warning title=Code scanning check failed::Cannot read the visibility of ${GITHUB_REPOSITORY}; treating code scanning as unsupported." >&2
        return 2
    fi
    if [[ ${private} == "false" ]]; then
        echo "public"
        return 0
    fi

    if ! code_security="$(gh api "repos/${GITHUB_REPOSITORY}" --jq '
      .security_and_analysis.code_security.status //
      .security_and_analysis.advanced_security.status //
      empty
    ')"; then
        echo "::warning title=Code scanning check failed::Cannot read the security settings of ${GITHUB_REPOSITORY}; treating code scanning as unsupported." >&2
        return 2
    fi
    [[ ${code_security} == "enabled" ]] || return 1
    echo "private"
}
