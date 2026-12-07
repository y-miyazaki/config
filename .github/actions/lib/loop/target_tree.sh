#!/bin/bash
#######################################
# Description:
#   Resolve which commit a loop target means and check it out in a separate worktree.
#   The one owner of "where target content comes from": every loop action that checks out a
#   target branch or pull request head goes through these functions.
#
# Usage:
#   loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#   commit="$(target_tree_resolve "${branch}" "${ref}")"
#   target_tree_checkout "${tree_dir}" "${commit}"
#   target_tree_checkout_branch "${agent_tree_dir}" "${agent_branch}" "${commit}"
#
# Output:
#   None (library file, sourced by other scripts)
#
# Design Rules:
#   - A target is the given ref after a fetch, otherwise origin/<branch>: a commit SHA as it is, a branch name as
#     origin/<ref> fetched in the same call (never a local or earlier remote-tracking copy). A given ref that does
#     not resolve fails (never a silent move to another commit), so a commit that a force-push made unreachable fails too
#   - A target is checked out only in its own worktree, never in the trusted checkout: the job's
#     scripts, libraries and policy files keep the trusted content whatever the target ships
#   - The worktree is disposable: a later checkout is forced and cleaned, so nothing of an earlier target stays
#   - State data is not target content: read it through lib/loop/state_snapshot.sh, never from a target tree
#   - The branch name goes through check_names_branch (lib/loop/check_names.sh, sourced by the caller)
#   - Functions print no annotations; the caller reports failures from the return status
#######################################

#######################################
# target_tree_checkout: Check a commit out, detached, in the worktree at the given path
#
# Globals:
#   None
#
# Arguments:
#   $1 - Worktree path: absent or an empty directory on the first call; never the trusted checkout
#   $2 - Commit to check out
#
# Outputs:
#   None
#
# Returns:
#   0 on success; 1 when the worktree cannot be created or reset
#
#######################################
function target_tree_checkout {
    local tree_dir="$1"
    local commit="$2"

    [[ -n ${tree_dir} && -n ${commit} ]] || return 1
    if [[ ! -e ${tree_dir}/.git ]]; then
        git worktree add -q --detach "${tree_dir}" "${commit}" > /dev/null 2>&1 || return 1
        return 0
    fi
    git -C "${tree_dir}" checkout -q -f --detach "${commit}" > /dev/null 2>&1 || return 1
    git -C "${tree_dir}" clean -q -f -f -d -x > /dev/null 2>&1 || return 1
}

#######################################
# target_tree_checkout_branch: Create a worktree at the given path on a new branch that starts at a commit
#
# Description:
#   The agent worktree: unlike target_tree_checkout (detached, reused), it creates a branch the agent
#   commits on. Anything at the path is removed first.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Worktree path; never the trusted checkout
#   $2 - New branch name (already validated with check_names_branch)
#   $3 - Start commit
#
# Outputs:
#   None
#
# Returns:
#   0 on success; 1 when the worktree cannot be created
#
#######################################
function target_tree_checkout_branch {
    local tree_dir="$1"
    local branch="$2"
    local commit="$3"

    [[ -n ${tree_dir} && -n ${branch} && -n ${commit} ]] || return 1
    target_tree_remove "${tree_dir}"
    git worktree add -q -b "${branch}" "${tree_dir}" "${commit}" > /dev/null 2>&1 || return 1
}

#######################################
# target_tree_remove: Remove the worktree at the given path and its registration
#
# Globals:
#   None
#
# Arguments:
#   $1 - Worktree path (empty does nothing)
#
# Outputs:
#   None
#
# Returns:
#   0 always
#
#######################################
function target_tree_remove {
    local tree_dir="${1:-}"

    [[ -n ${tree_dir} ]] || return 0
    git worktree remove --force "${tree_dir}" > /dev/null 2>&1 || rm -rf "${tree_dir}"
    git worktree prune > /dev/null 2>&1 || true
    return 0
}

#######################################
# target_tree_resolve: Fetch a target branch and print the commit the target means
#
# Globals:
#   None
#
# Arguments:
#   $1 - Branch name (already validated with check_names_branch)
#   $2 - Optional ref: a commit SHA (7 to 40 hex digits), or a branch name that is fetched too; empty means origin/<branch>
#
# Outputs:
#   STDOUT: the commit SHA
#
# Returns:
#   0 on success; 1 when the fetch fails after 3 attempts; 2 when the given ref (or origin/<branch>) does not resolve
#
#######################################
function target_tree_resolve {
    local branch="$1"
    local ref="${2:-}"
    local attempt commit=""
    local fetch_ok="false"
    local -a refspecs=("${branch}")

    # A branch-name ref is fetched with the branch, so its remote-tracking ref is never an earlier copy.
    [[ -n ${ref} && ! ${ref} =~ ^[0-9a-f]{7,40}$ && ${ref} != "${branch}" ]] && refspecs+=("${ref}")
    for attempt in 1 2 3; do
        if git fetch origin "${refspecs[@]}" --prune > /dev/null 2>&1; then
            fetch_ok="true"
            break
        fi
        if [[ ${attempt} -lt 3 ]]; then
            sleep 1
        fi
    done
    [[ ${fetch_ok} == "true" ]] || return 1

    if [[ ${ref} =~ ^[0-9a-f]{7,40}$ ]]; then
        commit="$(git rev-parse -q --verify "${ref}^{commit}" 2> /dev/null || true)"
    elif [[ -n ${ref} ]]; then
        commit="$(git rev-parse -q --verify "refs/remotes/origin/${ref}^{commit}" 2> /dev/null || true)"
    else
        commit="$(git rev-parse -q --verify "refs/remotes/origin/${branch}^{commit}" 2> /dev/null || true)"
    fi
    [[ -n ${commit} ]] || return 2
    printf '%s\n' "${commit}"
}
