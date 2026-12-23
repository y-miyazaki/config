#!/bin/bash
#######################################
# Description:
#   Copy state-branch files (state file, run log) to stable paths before any target checkout.
#
# Usage:
#   loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#   state_snapshot_from_branch "${STATE_BRANCH}" "${STATE_FILE}" "${state_copy}" "${RUN_LOG_FILE}" "${run_log_copy}"
#
# Output:
#   None (library file, sourced by other scripts)
#
# Design Rules:
#   - Per-target state is authoritative on the state branch (write_state and loop-state-promote
#     read origin/<state_branch>); the checked-out tree may be a PR head holding a stale copy
#   - The branch is fetched once per call, however many files are copied
#   - A file missing on the branch leaves its destination absent, so a first run starts from the default
#   - Without an origin remote (a local-only checkout) the local copies are used; with one, a failed fetch fails closed (return 1) unless the branch does not exist on the remote yet; the checked-out tree is never read
#   - Policy configuration (the budget file) is not state: read it from the trusted checkout, never from here
#   - The branch name goes through check_names_branch and every state path through check_names_state_path
#     (lib/loop/check_names.sh, sourced by the caller)
#   - state_snapshot_materialize is the one way a tree gets state data: it writes the state branch copies over
#     whatever the tree holds (a PR head copy is never read) and removes paths the branch does not have
#   - state_snapshot_paths is the one place that parses and validates a list of state paths; state_snapshot_materialize
#     takes its output and does not validate the path syntax again
#######################################

if ! declare -f text_split_csv > /dev/null 2>&1; then
    # shellcheck source=./text.sh disable=SC1091
    source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/text.sh"
fi

#######################################
# state_snapshot_check_state: Check the shape of a state file snapshot
#
# Description:
#   The one definition of a readable state file: absent or empty (no state yet), or a JSON object whose
#   .targets, when present, is an object. Anything else is corrupt: its cursors and failure counters are
#   unknown, so the caller fails closed.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Snapshot file path (may be empty)
#   $2 - State file path (and branch, when known) shown in the error
#
# Outputs:
#   STDERR: ::error:: annotation when the file is corrupt
#
# Returns:
#   0 when readable, 1 when corrupt
#
#######################################
function state_snapshot_check_state {
    [[ -s ${1:-} ]] || return 0
    if ! jq -e -s 'length == 1 and (.[0] | type == "object" and (.targets | . == null or type == "object"))' "$1" > /dev/null 2>&1; then
        echo "::error::State file $2 is not a JSON object with an object .targets; refusing to use or overwrite it" >&2
        return 1
    fi
}

#######################################
# state_snapshot_from_branch: Copy files as they are on origin/<branch> to the given destinations
#
# Globals:
#   None
#
# Arguments:
#   $1 - State branch name
#   $2... - Pairs of <repo-relative file> <destination path>; each destination is removed first
#
# Outputs:
#   STDOUT: error annotation for an invalid branch name; warning when the fetch fails
#
# Returns:
#   0 on success (including missing files or a branch that does not exist yet); 1 when the branch name is invalid,
#   the pairs are odd, the fetch fails while the branch exists, or a destination cannot be written
#
#######################################
function state_snapshot_from_branch {
    local branch="$1"
    shift
    local fetched="false"
    local file dest

    if ! check_names_branch "${branch}"; then
        echo "::error::Invalid state branch: ${branch}"
        return 1
    fi
    if (($# % 2 != 0)); then
        echo "::error::state_snapshot_from_branch needs <file> <destination> pairs"
        return 1
    fi
    if ! git remote get-url origin > /dev/null 2>&1; then
        # No remote at all (a local-only checkout): there is no state branch to read, so use the local copies.
        while (($# > 0)); do
            # The destination may be the local file itself (materialize into the checkout): keep it.
            if [[ ! $1 -ef $2 ]]; then
                rm -f "$2"
                [[ -f $1 ]] && cp "$1" "$2"
            fi
            shift 2
        done
        return 0
    fi
    if git fetch origin "${branch}" > /dev/null 2>&1; then
        fetched="true"
    elif git ls-remote --exit-code --heads origin "${branch}" > /dev/null 2>&1 || [[ $? -ne 2 ]]; then
        # The branch exists (or the remote is unreachable): fail closed, never read the checked-out tree.
        echo "::error::loop-state-snapshot: could not fetch ${branch}; state cannot be read"
        return 1
    fi
    # Otherwise the state branch does not exist yet: every file is absent and the run starts from the default.

    while (($# > 0)); do
        file="$1"
        dest="$2"
        shift 2
        rm -f "${dest}"
        if [[ ${fetched} == "true" ]] && git cat-file -e "origin/${branch}:${file}" 2> /dev/null; then
            if ! git show "origin/${branch}:${file}" > "${dest}"; then
                echo "::error::loop-state-snapshot: could not write ${file} from ${branch} to ${dest}"
                return 1
            fi
        fi
    done
    return 0
}

#######################################
# state_snapshot_materialize: Write state paths as they are on origin/<branch> under a root directory
#
# Description:
#   Used before code reads state from a tree: loop-detect's target tree (a PR head may ship its own
#   copy of a ledger) and loop-finalize's trusted checkout before the finalize hook. A path missing on
#   the branch is removed from the root, so the tree's own copy is never read.
#
# Globals:
#   None
#
# Arguments:
#   $1 - State branch name
#   $2 - Root directory that receives the files
#   $3... - Repo-relative state paths, as state_snapshot_paths prints them (already validated)
#
# Outputs:
#   STDERR: error annotation for a symlinked or non-directory parent, or a parent that cannot be created
#   STDOUT: annotations from state_snapshot_from_branch
#
# Returns:
#   0 on success; 1 when a parent under the root is a symlink or not a directory, cannot be created, or
#   state_snapshot_from_branch fails
#
#######################################
function state_snapshot_materialize {
    local branch="$1"
    local root="$2"
    shift 2
    local path dir
    local -a pairs=()

    for path in "$@"; do
        # A tree may hold a symlinked directory or a file where a parent directory belongs (a PR head can commit
        # either): never write through it, and never leave the tree's copy in place.
        dir="${path}"
        while [[ ${dir} == */* ]]; do
            dir="${dir%/*}"
            if [[ -L ${root}/${dir} || (-e ${root}/${dir} && ! -d ${root}/${dir}) ]]; then
                echo "::error::state_snapshot_materialize: ${dir} is a symlink or not a directory in ${root}" >&2
                return 1
            fi
        done
        # A directory at a state path is a forged tree (a PR head can commit one): remove it so the copy replaces it.
        if [[ -d ${root}/${path} && ! -L ${root}/${path} ]]; then
            rm -rf "${root:?}/${path}"
        fi
        if ! mkdir -p "$(dirname "${root}/${path}")"; then
            echo "::error::state_snapshot_materialize: cannot create the parent directory of ${path} in ${root}" >&2
            return 1
        fi
        pairs+=("${path}" "${root}/${path}")
    done
    ((${#pairs[@]} > 0)) || return 0
    state_snapshot_from_branch "${branch}" "${pairs[@]}"
}

#######################################
# state_snapshot_paths: Print the state paths of a comma-separated list, one per line
#
# Globals:
#   None
#
# Arguments:
#   $1 - Comma-separated repo-relative state paths (state file, run log, finalize_commit_paths); split by text_split_csv
#
# Outputs:
#   STDOUT: one path per line
#   STDERR: error annotation naming an unsafe path
#
# Returns:
#   0 on success; 1 when a path is unsafe
#
#######################################
function state_snapshot_paths {
    local csv="${1:-}"
    local item
    local -a items=()

    text_split_csv "${csv}" items
    for item in "${items[@]}"; do
        if ! check_names_state_path "${item}"; then
            echo "::error::unsafe state path: ${item}" >&2
            return 1
        fi
        printf '%s\n' "${item}"
    done
}
