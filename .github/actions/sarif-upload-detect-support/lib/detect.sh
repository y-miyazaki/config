#!/bin/bash
#######################################
# Description:
#   Detect whether SARIF upload to GitHub Security is supported for the
#   current repository.
#
# Usage:
#   GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=... bash lib/detect.sh
#
# Design Rules:
#   - Support is decided by check_support (lib/code-scanning/check_support.sh), shared with codeql-detect-support
#   - An unreadable repository skips the upload with its own message, never as "not enabled"
#
# Output:
#   supported=true|false on GITHUB_OUTPUT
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
# detect_sarif_upload_support: Detect SARIF upload support for the repository
#
# Globals:
#   GITHUB_OUTPUT - GitHub Actions output file
#   GITHUB_REPOSITORY - Repository under test (owner/name)
#
# Arguments:
#   None
#
# Outputs:
#   Writes supported=true|false to GITHUB_OUTPUT
#
# Returns:
#   None
#
#######################################
function detect_sarif_upload_support {
    local support="" rc=0

    support="$(check_support)" || rc=$?
    case "${rc}" in
        0)
            echo "supported=true" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
            if [[ ${support} == "public" ]]; then
                echo "SARIF upload is supported (public repository)."
            else
                echo "GitHub Code Security is enabled; SARIF upload will run."
            fi
            return 0
            ;;
        1)
            echo "::notice title=SARIF upload skipped::GitHub Code Security is not enabled on private repository ${GITHUB_REPOSITORY}. Results are available in job logs and artifacts only. Enable Code Security under Settings > Code security and analysis (requires a license for private repositories)."
            ;;
        *)
            echo "::notice title=SARIF upload skipped::Code scanning support of ${GITHUB_REPOSITORY} could not be determined. Results are available in job logs and artifacts only."
            ;;
    esac
    echo "supported=false" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    detect_sarif_upload_support || exit $?
fi
