#!/bin/bash
#######################################
# Description: Maker session helpers for loop-execute (prompt, branch diff synthesis, worktree commit and harvest)
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by _init.sh)
#
# Design Rules:
# - Engine invocation is the shared lib/loop/agent.sh (agent_run, agent_run_capture)
#######################################

#######################################
# maker_build_agent_prompt: Build maker prompt with optional checker feedback
#
# Globals:
#   PROMPT_TEXT - Base maker prompt
#   PROMPT_IMPLEMENTER_FEEDBACK - Retry prompt template
#
# Arguments:
#   $1 - Checker feedback markdown (may be empty)
#
# Outputs:
#   Full maker prompt to stdout
#
# Returns:
#   0 on success
#
#######################################
function maker_build_agent_prompt {
    local feedback="$1"
    local synthesis_block="${2:-}"
    local prompt=""

    if [[ -z ${feedback} ]]; then
        prompt="${PROMPT_TEXT}"
    else
        prompt="$(common_render_template "${PROMPT_IMPLEMENTER_FEEDBACK}" \
            base_prompt "${PROMPT_TEXT}" \
            feedback "${feedback}")"
    fi
    if [[ -n ${synthesis_block} ]]; then
        prompt="${prompt}"$'\n\n'"${synthesis_block}"
    fi
    printf '%s\n' "${prompt}"
}

#######################################
# maker_build_branch_diff_synthesis_block: Prompt block listing full branch diff paths
#
# Globals:
#   BASE_BRANCH - Branch diff baseline (read)
#
# Arguments:
#   $1 - Changed files (newline-separated, repository-relative)
#
# Outputs:
#   Synthesis checklist markdown to stdout
#
# Returns:
#   0 on success
#
#######################################
function maker_build_branch_diff_synthesis_block {
    local changed_files="$1"
    local path

    printf '%s\n' \
        "## Report synthesis (required before finishing)" \
        "The mechanical checker compares your \`### Changes\` table to the **full branch diff** (\`origin/${BASE_BRANCH}...HEAD\`), including files committed in earlier loop attempts on this branch." \
        "Run \`git diff --name-only origin/${BASE_BRANCH}...HEAD -- . ':!.loop/'\` and ensure **every** listed path has a row under \`### Changes\`." \
        "" \
        "Paths currently in the branch diff:"
    while IFS= read -r path; do
        [[ -z ${path} ]] && continue
        printf -- "- \`%s\`\n" "${path}"
    done <<< "${changed_files}"
}

#######################################
# maker_commit_worktree_if_needed: Commit worktree changes when dirty
#
# Globals:
#   WORKTREE_PATH - Absolute path to the isolated worktree
#
# Arguments:
#   $1 - Commit message
#
# Outputs:
#   None
#
# Returns:
#   0 when a commit was created, 1 when no changes existed, 2 when git failed
#
#######################################
function maker_commit_worktree_if_needed {
    local msg="$1"
    (
        cd "${WORKTREE_PATH}" || exit 2
        if git diff --quiet && git diff --cached --quiet && [[ -z "$(git status --porcelain)" ]]; then
            return 1
        fi
        # Explicit checks: callers test the status, so errexit is off in here.
        git add -A && git commit -m "${msg}" || exit 2
    )
}

#######################################
# maker_harvest_workspace_into_worktree: Copy GITHUB_WORKSPACE dirt into WORKTREE_PATH
#
# Description:
#   Cursor and other engines may write the default checkout instead of the
#   isolated worktree. Copy porcelain paths into WORKTREE_PATH so
#   maker_commit_worktree_if_needed can include them. No-op when paths match.
#   The workspace keeps its dirt, so a path is harvested again only when its workspace
#   copy changed since the last harvest; otherwise a retry would lose its worktree fixes.
#
# Globals:
#   GITHUB_WORKSPACE - Default checkout (optional)
#   MAKER_HARVESTED - Path to workspace copy signature of the last harvest (read/write)
#   WORKTREE_PATH - Isolated git worktree (required)
#
# Arguments:
#   None
#
# Outputs:
#   Warning when harvest copies or deletes at least one path
#
# Returns:
#   0 on success or no-op; 1 when a path cannot be copied
#
#######################################
function maker_harvest_workspace_into_worktree {
    local workspace worktree line xy path dest src old_path signature harvested=0

    declare -gA MAKER_HARVESTED
    : "${WORKTREE_PATH:?}"
    if [[ -z ${GITHUB_WORKSPACE:-} || ! -d ${GITHUB_WORKSPACE} ]]; then
        return 0
    fi
    workspace="$(cd "${GITHUB_WORKSPACE}" && pwd)" || return 0
    worktree="$(cd "${WORKTREE_PATH}" && pwd)" || return 1
    if [[ ${workspace} == "${worktree}" ]]; then
        return 0
    fi
    if ! git -C "${workspace}" rev-parse --is-inside-work-tree > /dev/null 2>&1; then
        return 0
    fi

    # -z gives NUL-separated, unquoted paths, so non-ASCII names and names holding " -> " are exact.
    # A rename or copy is "XY new" followed by a separate "old" entry.
    while IFS= read -r -d '' line; do
        xy="${line:0:2}"
        path="${line:3}"
        old_path=""
        if [[ ${xy:0:1} == [RC] || ${xy:1:1} == [RC] ]]; then
            IFS= read -r -d '' old_path || true
        fi
        [[ -z ${path} || ${path} == .git/* ]] && continue
        src="${workspace}/${path}"
        signature="${xy} $(stat -c '%a %s %y' "${src}" 2> /dev/null || printf 'absent')"
        [[ ${MAKER_HARVESTED["${path}"]:-} == "${signature}" ]] && continue
        if [[ -n ${old_path} ]]; then
            # A copy leaves the source in place, so only renames drop it; the stale old
            # path is removed from the worktree so the rename isn't recreated as a duplicate add.
            if [[ ${xy} == *R* && ${old_path} != .git/* ]]; then
                rm -rf "${worktree:?}/${old_path}"
            fi
        fi
        dest="${worktree}/${path}"
        if [[ ${xy} == *D* && ! -e ${src} ]]; then
            rm -rf "${dest}"
            MAKER_HARVESTED["${path}"]="${signature}"
            harvested=1
            continue
        fi
        if [[ -d ${src} ]]; then
            mkdir -p "${dest}"
            continue
        fi
        if [[ ! -e ${src} ]]; then
            echo "::error::Failed to harvest ${path} from GITHUB_WORKSPACE into worktree"
            return 1
        fi
        mkdir -p "$(dirname "${dest}")"
        if ! cp -a "${src}" "${dest}"; then
            echo "::error::Failed to harvest ${path} from GITHUB_WORKSPACE into worktree"
            return 1
        fi
        MAKER_HARVESTED["${path}"]="${signature}"
        harvested=1
    done < <(git -C "${workspace}" status --porcelain -z --untracked-files=all)

    if [[ ${harvested} -eq 1 ]]; then
        echo "::warning::Harvested maker edits from GITHUB_WORKSPACE into worktree"
    fi
    return 0
}
