#!/bin/bash
#######################################
# Description:
#   Resolve the caller-supplied detect script path to one pinned absolute path.
#
# Usage:
#   loaded through the loop-detect internal/_init.sh (entry scripts: source "${SCRIPT_DIR}/internal/_init.sh")
#   resolved="$(detect_script_resolve_path "${DETECT_SCRIPT}")" || exit 1
#
# Output:
#   None (library file, sourced by other scripts)
#
# Design Rules:
#   - The one definition of detect script path resolution, shared by the branch and entity paths of loop-detect
#   - A relative path is taken from the current directory; the result is the real path, so checkout symlinks
#     do not re-bind the script
#   - The caller owns the empty-path decision (the branch path falls back to the built-in range detect,
#     the entity path rejects it) and the assignment of the result
#######################################

#######################################
# detect_script_resolve_path: Print the real absolute path of a detect script
#
# Globals:
#   None
#
# Arguments:
#   $1 - detect script path, absolute or relative to the current directory
#
# Outputs:
#   The resolved path on stdout; an error annotation on stderr when the file is missing
#
# Returns:
#   0 when the resolved path is a file; 1 otherwise
#
#######################################
function detect_script_resolve_path {
    local resolved

    if [[ $1 == /* ]]; then
        resolved="$1"
    else
        resolved="$(pwd)/$1"
    fi
    if [[ ! -f ${resolved} ]]; then
        echo "::error::DETECT_SCRIPT not found: ${resolved}" >&2
        return 1
    fi

    if command -v realpath > /dev/null 2>&1; then
        resolved="$(realpath "${resolved}")"
    else
        resolved="$(cd "$(dirname "${resolved}")" && pwd)/$(basename "${resolved}")"
    fi
    printf '%s' "${resolved}"
}
