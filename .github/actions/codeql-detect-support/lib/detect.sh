#!/bin/bash
#######################################
# Description:
#   Detect whether workflow CodeQL should run for the current repository.
#
# Usage:
#   GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=... bash lib/detect.sh
#
# Design Rules:
#   - Skip when CodeQL default setup is enabled (workflow SARIF would be rejected)
#   - Detect default setup via Actions workflows list (path dynamic/github-code-scanning/codeql);
#     the code-scanning/default-setup API requires Administration:read, which GITHUB_TOKEN cannot grant
#   - Skip when check_support (lib/code-scanning/check_support.sh, shared with sarif-upload-detect-support) says
#     code scanning is not supported; an unreadable repository skips with its own message, never as "not enabled"
#
# Output:
#   skip=true|false on GITHUB_OUTPUT
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./internal/_init.sh disable=SC1091
source "${SCRIPT_DIR}/internal/_init.sh"

#######################################
# detect_codeql_support: Detect whether workflow CodeQL should run
#
# Globals:
#   GITHUB_OUTPUT - GitHub Actions output file
#   GITHUB_REPOSITORY - Repository under test (owner/name)
#
# Arguments:
#   None
#
# Outputs:
#   Writes skip=true|false to GITHUB_OUTPUT
#
# Returns:
#   None
#
#######################################
function detect_codeql_support {
    local api_err=""
    local default_setup=""
    local rc=0

    # Prefer Actions workflows listing: GITHUB_TOKEN with actions:read can see the
    # managed default-setup workflow. GET code-scanning/default-setup needs
    # Administration:read, which GITHUB_TOKEN cannot grant.
    api_err="$(mktemp)"
    if ! default_setup="$(gh api "repos/${GITHUB_REPOSITORY}/actions/workflows?per_page=100" --paginate --jq '
      [.workflows[]
        | select(.path == "dynamic/github-code-scanning/codeql" and .state == "active")
        | .path
      ] | if length > 0 then "configured" else empty end
    ' 2> "${api_err}")"; then
        echo "::warning title=CodeQL default-setup check failed::$(tr '\n' ' ' < "${api_err}"). Grant actions: read on the job running codeql-detect-support."
        default_setup=""
    fi
    rm -f "${api_err}"
    if [[ ${default_setup} == "configured" ]]; then
        echo "skip=true" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
        echo "::notice title=CodeQL skipped::CodeQL default setup is enabled on ${GITHUB_REPOSITORY}. Skipping workflow CodeQL to avoid SARIF upload rejection."
        return 0
    fi

    check_support > /dev/null || rc=$?
    case "${rc}" in
        0)
            echo "skip=false" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
            echo "CodeQL will run in this workflow."
            return 0
            ;;
        1)
            echo "::notice title=CodeQL skipped::GitHub Code Security is not enabled on private repository ${GITHUB_REPOSITORY}. Skipping workflow CodeQL; enable Code Security under Settings > Code security and analysis (requires a license for private repositories)."
            ;;
        *)
            echo "::notice title=CodeQL skipped::Code scanning support of ${GITHUB_REPOSITORY} could not be determined. Skipping workflow CodeQL."
            ;;
    esac
    echo "skip=true" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    detect_codeql_support || exit $?
fi
