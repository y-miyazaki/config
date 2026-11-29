#!/bin/bash
#######################################
# Description:
#   Validate the inputs of the vscode-extensions-audit action (registry, severity, image digest).
#
# Usage:
#   REGISTRY=marketplace SEVERITY=critical VSIX_AUDIT_DIGEST=sha256:<64 hex> bash check_inputs.sh
#
# Design Rules:
#   - The registry rule is not defined here: it comes from the shared lib/vscode-extensions/check_registry.sh.
#   - check_* functions return a status and never exit; the entry point turns a failure into exit 1.
#
# Output:
#   ::error:: lines on stderr for each rejected input
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091 # shared library; resolved at run time from SCRIPT_DIR
source "${SCRIPT_DIR}/../../lib/vscode-extensions/check_registry.sh"

#######################################
# check_digest: Check a container image digest
#
# Globals:
#   None
#
# Arguments:
#   $1 - digest
#
# Outputs:
#   ::error:: line to stderr when rejected
#
# Returns:
#   0 for sha256:<64 lowercase hex>; 1 otherwise
#######################################
function check_digest {
    if [[ ! ${1:-} =~ ^sha256:[0-9a-f]{64}$ ]]; then
        echo "::error::vsix_audit_digest must be sha256:<64 lowercase hex>: ${1:-}" >&2
        return 1
    fi
}

#######################################
# check_severity: Check a minimum severity
#
# Globals:
#   None
#
# Arguments:
#   $1 - severity
#
# Outputs:
#   ::error:: line to stderr when rejected
#
# Returns:
#   0 for low, medium, high or critical; 1 otherwise
#######################################
function check_severity {
    case "${1:-}" in
        low | medium | high | critical) return 0 ;;
        *)
            echo "::error::severity must be low, medium, high or critical: ${1:-}" >&2
            return 1
            ;;
    esac
}

#######################################
# main: Validate every input
#
# Globals:
#   REGISTRY          - registry name
#   SEVERITY          - minimum severity
#   VSIX_AUDIT_DIGEST - image digest
#
# Arguments:
#   None
#
# Outputs:
#   ::error:: lines to stderr
#
# Returns:
#   0 when every input is valid; 1 otherwise
#######################################
function main {
    local failed=0

    check_registry "${REGISTRY:-}" || failed=1
    check_severity "${SEVERITY:-}" || failed=1
    check_digest "${VSIX_AUDIT_DIGEST:-}" || failed=1
    return "${failed}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
