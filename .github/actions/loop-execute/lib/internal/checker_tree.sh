#!/bin/bash
#######################################
# Description: Build the tree a checker session runs in, with instruction files taken from the base branch
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Design Rules:
#   - The maker's branch may carry edits to the files an agent CLI loads as instructions (CLAUDE.md,
#     AGENTS.md, skills, rules). The checker must not read those as instructions, so it runs in a
#     disposable worktree where every path the maker changed under the trusted list is restored to
#     its base version (or removed when the base has none)
#   - CHECKER_TRUSTED_PATHS_DEFAULT is the one definition of the list (git glob pathspecs, comma
#     separated); a caller may replace it with CHECKER_TRUSTED_PATHS. A new instruction location is
#     one more entry here, not new code
#   - The maker's changes to those paths stay in the branch and reach the checker as data in
#     .loop/trusted-paths.diff inside its tree (.loop/ is outside the tamper hash)
#   - Failure is fail closed: the caller refuses to run the checker when the tree cannot be built
#######################################

# Bare directory names are listed too, so a directory replaced by a symlink is caught
CHECKER_TRUSTED_PATHS_DEFAULT='**/AGENTS.md,**/AGENTS.override.md,**/CLAUDE.local.md,**/CLAUDE.md,**/GEMINI.md,.agents,.agents/**,.apm,.apm/**,.claude,.claude/**,.codex,.codex/**,'
CHECKER_TRUSTED_PATHS_DEFAULT+='.cursor,.cursor/**,.cursorrules,.gemini,.gemini/**,.github/agents/**,.github/copilot-instructions.md,.github/instructions/**,'
CHECKER_TRUSTED_PATHS_DEFAULT+='.github/prompts/**,.kiro,.kiro/**,.mcp.json,.vscode,.vscode/**,.windsurf,.windsurf/**,apm_modules,apm_modules/**'

#######################################
# checker_tree_pathspecs: Print the trusted instruction paths as git glob pathspecs
#
# Globals:
#   CHECKER_TRUSTED_PATHS - Comma-separated glob list replacing the default (optional)
#   CHECKER_TRUSTED_PATHS_DEFAULT - Platform default list (read)
#
# Arguments:
#   None
#
# Outputs:
#   One ":(glob)<pattern>" per line to stdout
#
# Returns:
#   0
#######################################
function checker_tree_pathspecs {
    local -a patterns=()
    local pattern

    text_split_csv "${CHECKER_TRUSTED_PATHS:-${CHECKER_TRUSTED_PATHS_DEFAULT}}" patterns
    for pattern in "${patterns[@]}"; do
        printf ':(glob)%s\n' "${pattern}"
    done
    return 0
}

#######################################
# checker_tree_prepare: Create the checker worktree and restore the trusted paths from the base ref
#
# Globals:
#   None
#
# Arguments:
#   $1 - Maker worktree (its HEAD is the branch under review)
#   $2 - Checker worktree path: absent or an empty directory
#   $3 - Base ref (for example origin/main), already fetched
#
# Outputs:
#   None; writes <checker worktree>/.loop/trusted-paths.diff with the maker's changes to the trusted paths
#
# Returns:
#   0 on success; 1 when the worktree or a restore fails; 2 when the branch tracks a symlink where the
#   diff file is written (the caller removes the worktree in both cases)
#######################################
function checker_tree_prepare {
    local maker_dir="$1"
    local checker_dir="$2"
    local base_ref="$3"
    local -a specs=()
    local spec path

    while IFS= read -r spec; do
        specs+=("${spec}")
    done < <(checker_tree_pathspecs)
    [[ ${#specs[@]} -gt 0 ]] || return 1

    git -C "${maker_dir}" worktree add --detach "${checker_dir}" HEAD > /dev/null 2>&1 || return 1
    # Boundary violation: a branch that tracks .loop or the diff file as a symlink would make the
    # redirect below write outside the tree.
    if [[ -L ${checker_dir}/.loop || -L ${checker_dir}/.loop/trusted-paths.diff ]]; then
        echo "::error::The branch tracks .loop as a symlink; refusing to write through it"
        return 2
    fi
    mkdir -p "${checker_dir}/.loop" || return 1
    # Three dots: only the maker's changes, not base-branch changes made after the branch was cut.
    git -C "${checker_dir}" diff "${base_ref}...HEAD" -- "${specs[@]}" > "${checker_dir}/.loop/trusted-paths.diff" || return 1

    while IFS= read -r -d '' path; do
        checker_tree_unlink "${checker_dir}" "${path}" || return 1
        if git -C "${checker_dir}" cat-file -e "${base_ref}:${path}" 2> /dev/null; then
            git -C "${checker_dir}" checkout "${base_ref}" -- ":(literal)${path}" || return 1
        else
            rm -f -- "${checker_dir}/${path}" || return 1
        fi
    done < <(git -C "${checker_dir}" diff --name-only --no-renames -z "${base_ref}..HEAD" -- "${specs[@]}")
    return 0
}

#######################################
# checker_tree_remove: Remove the checker worktree
#
# Globals:
#   None
#
# Arguments:
#   $1 - Maker worktree
#   $2 - Checker worktree path
#
# Outputs:
#   None
#
# Returns:
#   0 always
#######################################
function checker_tree_remove {
    git -C "$1" worktree remove --force "$2" > /dev/null 2>&1 || true
    git -C "$1" worktree prune > /dev/null 2>&1 || true
    return 0
}

#######################################
# checker_tree_unlink: Remove symlinks on a path (itself and its parents) so a restore cannot write through them
#
# Globals:
#   None
#
# Arguments:
#   $1 - Checker worktree path
#   $2 - Path relative to it
#
# Outputs:
#   None
#
# Returns:
#   0 on success; 1 when a symlink cannot be removed
#######################################
function checker_tree_unlink {
    local dir="$1"
    local rel="$2"
    local cur="" part
    local -a parts=()

    IFS='/' read -r -a parts <<< "${rel}"
    for part in "${parts[@]}"; do
        cur="${cur:+${cur}/}${part}"
        if [[ -L ${dir}/${cur} ]]; then
            rm -f -- "${dir}/${cur}" || return 1
        fi
    done
    return 0
}
