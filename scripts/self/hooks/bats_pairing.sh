#!/bin/bash
#######################################
# Description:
#   Stop hook: block when a changed shell file has no changed Bats suite.
#   A shell file counts as paired when a suite whose header line is
#   "# Tests for <repo-relative path>" is also changed (or the file's own *.bats change).
#
# Usage:
#   Called by Claude Code as a Stop hook (configured in .claude/settings.local.json);
#   receives the hook event JSON on stdin. Also runnable by hand from the repository.
#
# Design Rules:
#   - Repository-specific: not distributed through apm. The suite layout and the
#     "# Tests for" header are this repository's convention (see bats_changed.sh).
#   - bats_changed.sh runs suites that exist; this hook only reports missing pairing.
#   - Generated copies (apm sync targets, skill copies of scripts/lib, validate.sh and fix_function_doc_order.sh,
#     test/bats, .github/hooks) are never paired; package sources are. A package hook script is
#     matched to suites whose header names it with a glob (for example go-hooks-*).
#   - Blocks once per distinct set of unpaired files (state in .claude/tmp/bats-pairing-seen),
#     so a documented exception (comment-only or behavior-preserving change) does not re-block.
#   - Never re-block while stop_hook_active is true (avoids endless stop loops).
#   - Exit 0 silently when jq is missing, outside a git work tree, or nothing is unpaired.
#
# Output:
#   Claude Code Stop JSON {"decision":"block","reason":...} when unpaired files exist.
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

# Capture stdin (hook event JSON); must be read before any other stdin use.
HOOK_STDIN_DATA=""
if [[ ! -t 0 ]]; then
    HOOK_STDIN_DATA=$(cat)
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/self/hooks/lib/bats_suites.sh
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/lib/bats_suites.sh"

BATS_SUITE_ROOT="${BATS_SUITE_ROOT:-test/bats}"

#######################################
# find_unpaired: Print changed shell files whose suite is missing or unchanged
#
# Globals:
#   BATS_SUITE_ROOT - Directory searched for suites
#
# Arguments:
#   $@ - Changed shell file paths
#
# Outputs:
#   One line per unpaired file: "<path>: <reason>"
#
# Returns:
#   0
#######################################
function find_unpaired {
    local path escaped suite found
    local -a suites
    for path in "$@"; do
        is_generated "${path}" && continue
        escaped=$(printf '%s' "${path}" | sed 's/[][\.*^$+?(){}|]/\\&/g')
        suites=()
        if [[ -d ${BATS_SUITE_ROOT} ]]; then
            mapfile -t suites < <(grep -rlE --include='*.bats' "^# Tests for ${escaped}([[:space:]]|$)" "${BATS_SUITE_ROOT}" 2> /dev/null || true)
        fi
        # Package hook scripts are shared by several targets: their suites name them with a glob (go-hooks-*)
        if [[ ${#suites[@]} -eq 0 ]]; then
            mapfile -t suites < <(find_hook_glob_suites "${path}")
        fi
        if [[ ${#suites[@]} -eq 0 ]]; then
            printf '%s: no suite has a "# Tests for %s" header\n' "${path}" "${path}"
            continue
        fi
        found=0
        for suite in "${suites[@]}"; do
            if [[ -n $(git status --porcelain -- "${suite}" 2> /dev/null) ]]; then
                found=1
                break
            fi
        done
        [[ ${found} -eq 1 ]] || printf '%s: suite not changed (%s)\n' "${path}" "${suites[*]}"
    done
}

#######################################
# is_generated: Whether a path is a generated copy or a test file
#
# Globals:
#   BATS_SUITE_ROOT - Suite root, never paired itself
#
# Arguments:
#   $1 - Repo-relative path
#
# Outputs:
#   None
#
# Returns:
#   0 when the path needs no pairing, 1 otherwise
#######################################
function is_generated {
    case "$1" in
        "${BATS_SUITE_ROOT}"/* | .agents/* | .claude/* | .codex/* | .cursor/* | .kiro/* | .vscode/* | .github/hooks/* | apm_modules/* | .apm/packages/*/.apm/skills/*/scripts/lib/* | .apm/packages/*/.apm/skills/*/scripts/validate.sh | .apm/packages/*/.apm/skills/*/scripts/fix_function_doc_order.sh) return 0 ;;
        *) return 1 ;;
    esac
}

#######################################
# list_changed: Changed existing files from git (working tree, index, untracked)
#
# Globals:
#   None
#
# Arguments:
#   $@ - Pathspec globs
#
# Outputs:
#   Unique existing file paths to stdout
#
# Returns:
#   0
#######################################
function list_changed {
    local path
    while IFS= read -r path; do
        [[ -n ${path} && -f ${path} ]] && printf '%s\n' "${path}"
    done < <(
        {
            git diff --name-only --diff-filter=ACMR HEAD -- "$@" 2> /dev/null || true
            git ls-files --others --exclude-standard -- "$@" 2> /dev/null || true
        } | awk 'NF' | sort -u
    )
}

#######################################
# main: Entry point
#
# Globals:
#   HOOK_STDIN_DATA - Hook event JSON
#
# Arguments:
#   None
#
# Outputs:
#   Stop-hook JSON when unpaired files exist
#
# Returns:
#   0
#######################################
function main {
    command -v jq > /dev/null 2>&1 || exit 0
    if [[ -n ${HOOK_STDIN_DATA} ]] && [[ $(printf '%s' "${HOOK_STDIN_DATA}" | jq -r '.stop_hook_active // false' 2> /dev/null) == "true" ]]; then
        exit 0
    fi
    # Subagents still edit the tree: the stop after they finish checks it (same rule as is_blocked_state)
    if printf '%s' "$HOOK_STDIN_DATA" | jq -e 'any(.background_tasks[]?; (.type == "subagent" or .type == "workflow") and .status == "running")' > /dev/null 2>&1; then
        exit 0
    fi
    local root
    root=$(git rev-parse --show-toplevel 2> /dev/null) || exit 0
    cd "${root}" || exit 0

    local -a files=()
    mapfile -t files < <(list_changed '*.sh' '*.bash')

    local seen_file="${root}/.claude/tmp/bats-pairing-seen" hash unpaired=""
    [[ ${#files[@]} -eq 0 ]] || unpaired=$(find_unpaired "${files[@]}")
    if [[ -z ${unpaired} ]]; then
        rm -f "${seen_file}"
        exit 0
    fi
    hash=$(printf '%s\n' "${unpaired}" | sha256sum | cut -d' ' -f1)
    if [[ -f ${seen_file} && $(cat "${seen_file}") == "${hash}" ]]; then
        exit 0
    fi
    mkdir -p "${seen_file%/*}"
    printf '%s' "${hash}" > "${seen_file}"

    printf '%s' "Changed shell files without a changed Bats suite (TEST-00):
${unpaired}
Add or update the suite, or state the Tests exception (comment-only, behavior-preserving refactor already covered) in Completion." | jq -Rs '{decision: "block", reason: .}'
}

# Only call main function if script is executed directly, not sourced
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
