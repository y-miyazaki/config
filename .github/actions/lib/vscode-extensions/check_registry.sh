#!/bin/bash
#######################################
# Description:
#   Single definition of the extension registries the vscode-extensions-* actions accept.
#   Sourced library; the entry guard lets a caller run it as `bash check_registry.sh VALUE`.
#
# Usage:
#   source check_registry.sh && check_registry "${REGISTRY}"
#
# Design Rules:
#   - Sourced library: no set -euo, no main; the caller owns secure defaults.
#   - A check_* function returns a status and never exits.
#######################################

#######################################
# check_registry: Check an extension registry name
#
# Globals:
#   None
#
# Arguments:
#   $1 - registry name
#
# Outputs:
#   An error message to stderr when the value is not accepted
#
# Returns:
#   0 for marketplace or openvsx; 1 otherwise
#######################################
function check_registry {
    case "${1:-}" in
        marketplace | openvsx) return 0 ;;
        *)
            echo "registry must be marketplace or openvsx: ${1:-}" >&2
            return 1
            ;;
    esac
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    check_registry "$@"
fi
